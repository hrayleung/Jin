import Foundation

/// How a speech plugin reaches Stencil Cloud.
struct OMPPassSpeechConfig: Sendable {
    let apiKey: String
    let baseURL: URL
    let model: String
    /// From the model's own form. A voice is one of them.
    let options: [String: JSONValue]
    var networkManager = NetworkManager()

    var client: OMPPassMediaClient {
        OMPPassMediaClient(baseURL: baseURL.absoluteString, apiKey: apiKey, networkManager: networkManager)
    }
}

/// Reading aloud and transcribing. Both run as media jobs, as omp does with fal's speech models.
extension OMPPassMediaClient {
    /// Throws what a wrong key or an account without media gets.
    func validateAccess(to kind: OMPPassMediaKind) async throws {
        let listing = await listModels(kind)
        if listing.models.isEmpty, let failure = listing.failure { throw failure }
    }

    func speechModelChoices(_ kind: OMPPassMediaKind) async throws -> [SpeechProviderModelChoice] {
        let listing = await listModels(kind)
        if listing.models.isEmpty, let failure = listing.failure { throw failure }
        return OMPPassAdapter.mediaModelInfos(listing.models).map { SpeechProviderModelChoice(id: $0.id, name: $0.name) }
    }

    /// The most text a speech model takes at once, where its form says so.
    func speechCharacterLimit(of model: String) async throws -> Int? {
        guard case .text(let limit) = try await modelDetail(model).schema.promptField?.format else { return nil }
        return limit
    }

    func speech(_ text: String, model: String, options: [String: JSONValue]) async throws -> Data {
        let detail = try await modelDetail(model)
        if detail.schema.fields.contains(where: { $0.isRequired && $0.isFile }) {
            throw LLMError.invalidRequest(message: "\(detail.name) needs a file to work from, such as a voice sample, so it only runs in a chat.")
        }
        let job = try await job(model: model, options: options, message: Message(role: .user, content: [.text(text)]))
        let recordings = OMPPassMediaResult.items(of: job).map(\.output)
        guard let output = recordings.first(where: { ($0.mimeType ?? "audio/").hasPrefix("audio/") }) ?? recordings.first else {
            throw OMPPassMediaError(message: "The model finished without a recording. (job \(job.id))", jobID: job.id)
        }
        return try await data(of: output)
    }

    func transcription(of recording: Data, mimeType: String, model: String, options: [String: JSONValue]) async throws -> String {
        let audio = AudioContent(mimeType: mimeType, data: recording)
        let job = try await job(model: model, options: options, message: Message(role: .user, content: [.audio(audio)]))
        // Silence is an empty text, not a missing one.
        guard let text = ["text", "transcript", "output"].lazy.compactMap({ job.result?.objectValue?[$0]?.stringValue }).first else {
            throw OMPPassMediaError(message: "The model finished without a transcript. (job \(job.id))", jobID: job.id)
        }
        return text
    }

    private func job(model: String, options: [String: JSONValue], message: Message) async throws -> OMPPassMediaJob {
        let detail = try await modelDetail(model)
        let request = try OMPPassMediaInputBuilder(modelName: detail.name, schema: detail.schema, options: options).request(from: [message])
        return try await run(model: model, input: try await input(for: request))
    }
}
