import Foundation

/// Stencil Cloud's media models in a chat. The message fills in the model's form, the form runs as a job, and what the
/// job makes becomes the reply.
extension OMPPassAdapter {
    var mediaClient: OMPPassMediaClient {
        OMPPassMediaClient(baseURL: providerConfig.baseURL, apiKey: apiKey, networkManager: networkManager)
    }

    func makeMediaJobStream(
        messages: [Message],
        modelID: String,
        controls: GenerationControls
    ) -> AsyncThrowingStream<StreamEvent, Error> {
        let client = mediaClient
        let options = controls.ompPassMedia?.values(for: modelID) ?? [:]
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let detail = try await client.modelDetail(modelID)
                    let request = try OMPPassMediaInputBuilder(modelName: detail.name, schema: detail.schema, options: options)
                        .request(from: messages)

                    var input = request.values
                    for file in request.files {
                        let links = try await Self.inOrder(file.sources) { try await client.link(for: $0) }
                        input[file.field] = file.isList ? .array(links.map(JSONValue.string)) : links.first.map(JSONValue.string)
                    }

                    let job = try await client.run(model: modelID, input: input) { jobID in
                        continuation.yield(.messageStart(id: jobID))
                    }
                    for part in try await Self.reply(to: job, client: client) {
                        continuation.yield(.contentDelta(part))
                    }
                    continuation.yield(.messageEnd(usage: nil))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { @Sendable _ in
                task.cancel()
            }
        }
    }

    private static func reply(to job: OMPPassMediaJob, client: OMPPassMediaClient) async throws -> [ContentPart] {
        let items = OMPPassMediaResult.items(of: job)
        guard !items.isEmpty else {
            guard let text = OMPPassMediaResult.text(of: job) else {
                throw OMPPassMediaError(message: "The model finished without a result. (job \(job.id))", jobID: job.id)
            }
            return [.text(text)]
        }

        let downloads = try await inOrder(items) { item in
            do {
                let saved = try await client.download(item.output)
                return (part: OMPPassMediaResult.part(for: item, at: saved.fileURL, mimeType: saved.mimeType), isSaved: true)
            } catch {
                try Task.checkCancellation()
                // It is paid for, so a file that can't be saved is still shown, from Cloud's own link.
                let output = item.output
                let mimeType = OMPPassMediaFileType.outputMIMEType(
                    reported: output.mimeType,
                    fileExtension: OMPPassMediaFileType.outputExtension(fileName: output.fileName, mimeType: output.mimeType, url: output.url)
                )
                return (part: OMPPassMediaResult.part(for: item, at: output.url, mimeType: mimeType), isSaved: false)
            }
        }

        var parts: [ContentPart] = []
        for (item, download) in zip(items, downloads) {
            if let caption = item.caption { parts.append(.text("**\(caption)**")) }
            parts.append(download.part)
        }
        if downloads.contains(where: { !$0.isSaved }) {
            parts.append(.text("Jin couldn't save every file, so some are shown from a link that will expire. Save them soon."))
        }
        return parts
    }

    /// Runs `work` on all items at once and returns the results in the items' order.
    private static func inOrder<Item: Sendable, Output: Sendable>(
        _ items: [Item],
        _ work: @escaping @Sendable (Item) async throws -> Output
    ) async throws -> [Output] {
        try await withThrowingTaskGroup(of: (Int, Output).self) { group in
            for (index, item) in items.enumerated() {
                group.addTask { (index, try await work(item)) }
            }
            var outputs = [Int: Output]()
            for try await (index, output) in group { outputs[index] = output }
            return items.indices.compactMap { outputs[$0] }
        }
    }
}
