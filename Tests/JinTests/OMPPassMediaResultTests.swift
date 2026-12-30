import XCTest
@testable import Jin

/// The result shapes here are those of the fal models named beside them.
final class OMPPassMediaResultTests: XCTestCase {
    private func job(_ outputs: [(field: String, file: String)], result: String = "null") throws -> OMPPassMediaJob {
        OMPPassMediaJob(
            id: "job_1",
            status: .succeeded,
            outputs: outputs.map {
                .init(url: URL(string: "https://files.test/\($0.file)?sig=\(UUID().uuidString)")!, mimeType: nil, fileName: nil, field: $0.field)
            },
            result: try JSONDecoder().decode(JSONValue.self, from: Data(result.utf8)),
            errorMessage: nil
        )
    }

    /// `caption: file (file)`, with `(file)` for what is only offered as a download.
    private func shown(_ outputs: [(field: String, file: String)], result: String = "null") throws -> [String] {
        OMPPassMediaResult.items(of: try job(outputs, result: result)).map { item in
            [item.caption.map { "\($0):" }, item.output.url.lastPathComponent, item.presentation == .file ? "(file)" : nil]
                .compactMap { $0 }.joined(separator: " ")
        }
    }

    func testImagesComeInOrderWithoutCaptions() throws {
        // nano-banana-pro
        XCTAssertEqual(try shown([("images[0]", "a.png"), ("images[1]", "b.png")]), ["a.png", "b.png"])
        // bria/fibo-edit repeats its first image.
        XCTAssertEqual(try shown([("image", "a.png"), ("images[0]", "a.png"), ("images[1]", "b.png")]), ["a.png", "b.png"])
        // seedance returns a frame to continue from.
        XCTAssertEqual(try shown([("video", "a.mp4"), ("last_frame", "a.png")]), ["a.mp4", "a.png"])
    }

    func testPartsOfOneRecordingAreNamed() throws {
        // demucs
        XCTAssertEqual(try shown([("vocals", "v.mp3"), ("drums", "d.mp3")]), ["Vocals: v.mp3", "Drums: d.mp3"])
        // seed-audio-1.5/stem-separation names its stems inside the result.
        XCTAssertEqual(
            try shown(
                [("stems[0].audio", "1.wav"), ("stems[1].audio", "2.wav")],
                result: #"{"stems": [{"type": "lead_vocal", "audio": {}}, {"type": "bass", "audio": {}}]}"#
            ),
            ["Lead Vocal: 1.wav", "Bass: 2.wav"]
        )
        // moge-2
        XCTAssertEqual(
            try shown([("depth_map", "d.png"), ("normal_map", "n.png"), ("model_mesh", "m.glb")]),
            ["m.glb", "Depth Map: d.png", "Normal Map: n.png"]
        )
    }

    func testOneRecordingPlaysOnce() throws {
        // mureka/v9.5/generate/song: two songs, each in three formats, the first of them listed twice.
        XCTAssertEqual(
            try shown([
                ("audio", "1.mp3"), ("flac_audio", "1.flac"), ("wav_audio", "1.wav"), ("songs[0].audio", "1.mp3"),
                ("songs[0].flac_audio", "1.flac"), ("songs[1].audio", "2.mp3"), ("songs[1].flac_audio", "2.flac"),
            ]),
            ["1.mp3", "1.flac (file)", "1.wav (file)", "2.mp3", "2.flac (file)"]
        )
    }

    func testAModelComesFirstWithItsFormatsAndWithoutItsParts() throws {
        // meshy/v6/text-to-3d
        XCTAssertEqual(
            try shown([
                ("thumbnail", "t.png"), ("model_urls.fbx", "m.fbx"), ("model_glb", "m.glb"), ("model_urls.glb", "m.glb"),
                ("texture_urls[0].base_color", "c.png"), ("model_urls.usdz", "m.usdz"),
            ]),
            ["m.glb", "m.fbx", "m.usdz"]
        )
        // A model that makes textures still shows them.
        XCTAssertEqual(try shown([("texture", "t.png")]), ["t.png"])
        XCTAssertEqual(try shown([("thumbnail", "t.png")]), ["t.png"])
    }

    func testEachFileBecomesWhatTheChatCanShow() throws {
        let item = { (field: String, file: String) in try XCTUnwrap(OMPPassMediaResult.items(of: self.job([(field, file)])).first) }
        let saved = { (fileExtension: String) in URL(fileURLWithPath: "/a/1.\(fileExtension)") }
        guard case .image = OMPPassMediaResult.part(for: try item("image", "a.png"), at: saved("png"), mimeType: "image/png"),
              case .video = OMPPassMediaResult.part(for: try item("video", "a.mp4"), at: saved("mp4"), mimeType: "video/mp4"),
              case .audio = OMPPassMediaResult.part(for: try item("audio", "a.mp3"), at: saved("mp3"), mimeType: "audio/mpeg"),
              case .file(let depth) = OMPPassMediaResult.part(for: try item("raw_depth", "a.exr"), at: saved("bin"), mimeType: "image/x-exr"),
              case .file(let model) = OMPPassMediaResult.part(for: try item("model_urls.glb", "x"), at: saved("glb"), mimeType: "model/gltf-binary")
        else { return XCTFail("Wrong part") }
        XCTAssertEqual(depth.filename, "raw_depth.bin")
        XCTAssertEqual(model.filename, "model.glb")

        // Another format of a song that already plays is a download.
        let formats = OMPPassMediaResult.items(of: try job([("audio", "1.mp3"), ("wav_audio", "1.wav")]))
        guard case .file(let wav) = OMPPassMediaResult.part(for: formats[1], at: saved("wav"), mimeType: "audio/wav") else { return XCTFail("Two players") }
        XCTAssertEqual(wav.filename, "wav_audio.wav")
    }

    func testAnswersWithoutFilesAreShownAsText() throws {
        XCTAssertEqual(OMPPassMediaResult.text(of: try job([], result: #"{"text": " Hello there. ", "language_code": "en"}"#)), "Hello there.")
        // kling-video/create-voice: the ID is the whole point.
        XCTAssertEqual(OMPPassMediaResult.text(of: try job([], result: #"{"voice_id": "v_1"}"#)), "```json\n{\n  \"voice_id\" : \"v_1\"\n}\n```")
        XCTAssertNil(OMPPassMediaResult.text(of: try job([])))
        XCTAssertNil(OMPPassMediaResult.text(of: try job([], result: "{}")))
    }
}
