import XCTest
@testable import Jin

/// Reading aloud and transcribing with omp pass, against a stand-in for Stencil Cloud.
final class OMPPassSpeechTests: XCTestCase {
    private typealias Answer = FakeStencilCloud.Answer

    private let jobs = "POST /v1/media/jobs"
    private let voice = "fal/minimax/speech-2.8-hd"
    private let scribe = "fal/elevenlabs/speech-to-text/scribe-v2"
    private let recording = #""outputs": [{"url": "FILES/out.mp3", "content_type": "audio/mpeg", "field": "audio"}]"#

    /// A Cloud with one model. Its jobs end in `outcome`, where `FILES` is the file host.
    private func cloud(_ modelID: String, form: String? = nil, outcome: String, file: Data = Data()) throws -> FakeStencilCloud {
        let form = try form ?? String(decoding: JSONEncoder().encode(OMPPassMediaFixtures.jsonSchema(modelID)), as: UTF8.self)
        return FakeStencilCloud { request in
            let host = request.url.host!
            if host.hasPrefix("files.") { return request.method == "PUT" ? Answer() : .file(file, "audio/mpeg") }
            switch request.route {
            case "GET /v1/media/models/\(modelID)":
                return .json(#"{"id": "\#(modelID)", "name": "The Model", "input_schema": \#(form)}"#)
            case "POST /v1/media/uploads":
                return .json(#"{"upload_url": "https://files.\#(host)/put", "url": "https://files.\#(host)/in"}"#)
            default:
                let outcome = outcome.replacingOccurrences(of: "FILES", with: "https://files.\(host)")
                return .json(#"{"id": "job_1", "status": "succeeded", \#(outcome)}"#)
            }
        }
    }

    private func input(_ cloud: FakeStencilCloud) -> [String: JSONValue]? {
        cloud.requests(jobs).first?.json?["input"]?.objectValue
    }

    private func message(_ work: () async throws -> some Any) async -> String? {
        do {
            _ = try await work()
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    // MARK: - Reading aloud

    func testTextIsReadInTheChosenVoice() async throws {
        let mp3 = Data("ID3 hello".utf8)
        let cloud = try cloud(voice, outcome: recording, file: mp3)
        let spoken = try await cloud.mediaClient().speech(
            "Hello.", model: voice, options: ["voice_setting.voice_id": .string("Calm_Woman")]
        )
        XCTAssertEqual(spoken, mp3)
        XCTAssertEqual(input(cloud)?["prompt"], .string("Hello."))
        XCTAssertEqual(input(cloud)?["voice_setting"]?.objectValue?["voice_id"], .string("Calm_Woman"))
    }

    @MainActor
    func testLongTextIsReadInPiecesTheModelTakes() async throws {
        let form = #"{"required": ["text"], "properties": {"text": {"type": "string", "maxLength": 20}, "output_format": {"enum": ["mp3", "pcm_16000"]}}}"#
        let cloud = try cloud("fal/x", form: form, outcome: recording, file: Data(repeating: 1, count: 3200))
        let config = OMPPassSpeechConfig(
            apiKey: "sk-omp-test", baseURL: URL(string: cloud.origin)!, model: "fal/x",
            options: ["output_format": .string("pcm_16000")], networkManager: cloud.networkManager
        )
        var clips: [TextToSpeechQueuedClip] = []
        try await TextToSpeechSynthesisExecutor.synthesize(
            text: "One short sentence. Another short one. And a third.", config: .ompPass(config)
        ) { event in
            if case .clip(let clip) = event { clips.append(clip) }
        }
        let sent = cloud.requests(jobs).compactMap { $0.json?["input"]?.objectValue?["text"]?.stringValue }
        XCTAssertEqual(sent, ["One short sentence.", "Another short one.", "And a third."])
        // 3,200 bytes of raw 16 kHz PCM last a tenth of a second once they have a header.
        XCTAssertEqual(clips.map { ($0.duration * 10).rounded() }, [1, 1, 1])
    }

    func testAModelThatNeedsAVoiceSampleIsRefusedBeforeItIsBilled() async throws {
        let cloud = try cloud("fal/f5-tts", outcome: recording)
        let refusal = await message { try await cloud.mediaClient().speech("Hello.", model: "fal/f5-tts", options: [:]) }
        XCTAssertEqual(refusal, "Invalid request: The Model needs a file to work from, such as a voice sample, so it only runs in a chat.")
        XCTAssertEqual(cloud.requests(jobs).count, 0)
    }

    func testAJobWithoutARecordingIsNamed() async throws {
        let cloud = try cloud(voice, outcome: #""outputs": []"#)
        let failure = await message { try await cloud.mediaClient().speech("Hello.", model: self.voice, options: [:]) }
        XCTAssertEqual(failure, "The model finished without a recording. (job job_1)")
    }

    // MARK: - Transcribing

    func testARecordingIsTranscribed() async throws {
        let wav = Data("RIFF\u{1}\u{0}\u{0}\u{0}WAVEfmt ".utf8)
        let cloud = try cloud(scribe, outcome: #""result": {"text": "Hello there.", "language_code": "eng"}"#)
        let text = try await cloud.mediaClient().transcription(
            of: wav, mimeType: "audio/wav", model: scribe, options: ["language_code": .string("eng")]
        )
        XCTAssertEqual(text, "Hello there.")
        XCTAssertEqual(cloud.requests("POST /v1/media/uploads").first?.json?["content_type"], .string("audio/wav"))
        XCTAssertEqual(cloud.requests("PUT /put").map(\.body), [wav])
        XCTAssertEqual(input(cloud), ["audio_url": .string("\(cloud.fileHost)/in"), "language_code": .string("eng")])
    }

    func testSilenceIsAnEmptyTranscriptAndAMissingOneIsAnError() async throws {
        let wav = Data("RIFF\u{1}\u{0}\u{0}\u{0}WAVEfmt ".utf8)
        let silent = try cloud(scribe, outcome: #""result": {"text": ""}"#)
        let text = try await silent.mediaClient().transcription(of: wav, mimeType: "audio/wav", model: scribe, options: [:])
        XCTAssertEqual(text, "")

        let broken = try cloud(scribe, outcome: #""result": {"words": []}"#)
        let failure = await message {
            try await broken.mediaClient().transcription(of: wav, mimeType: "audio/wav", model: self.scribe, options: [:])
        }
        XCTAssertEqual(failure, "The model finished without a transcript. (job job_1)")
    }

    // MARK: - Settings

    func testTestConnectionChecksMediaAccessAndListsTheModels() async throws {
        let cloud = FakeStencilCloud { request in
            .json(#"{"data": [{"id": "fal/a", "name": "Voice A", "kind": "\#(request.query("kind")!)"}]}"#)
        }
        let client = cloud.mediaClient()
        try await client.validateAccess(to: .speech)
        let voices = try await TextToSpeechSettingsRemoteClient.ompPass(client).listModels(timeoutSeconds: 5)
        let transcribers = try await SpeechToTextSettingsRemoteClient.ompPass(client).listModels(timeoutSeconds: 5)
        XCTAssertEqual(voices, [SpeechProviderModelChoice(id: "fal/a", name: "Voice A")])
        XCTAssertEqual(transcribers, voices)
        XCTAssertEqual(cloud.requests.map { $0.query("kind") }, ["tts", "tts", "stt"])

        let refusals = [(401, "unauthorized", "Bad key"), (503, "product_unavailable", "Media generation is switched off")]
        for (status, code, expected) in refusals {
            let cloud = FakeStencilCloud { _ in .json(#"{"error": {"type": "\#(code)", "message": "Bad key"}}"#, status: status) }
            let refusal = await message { try await cloud.mediaClient().validateAccess(to: .transcription) }
            XCTAssertTrue(refusal?.contains(expected) == true, refusal ?? "Accepted")
        }
    }
}
