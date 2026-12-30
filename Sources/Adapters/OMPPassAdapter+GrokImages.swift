import Foundation

/// Grok Imagine images. Stencil Cloud serves them through xAI's image API, as `packages/ai/src/images/openai-images.ts`
/// in can1357/oh-my-pi calls it. Each image is billed, so a request is never repeated once Cloud may have run it.
extension OMPPassAdapter {
    private static let maximumReferenceImages = 5
    private static let imageTimeout: TimeInterval = 300

    /// - Parameter grokModelID: xAI's own ID for the model, without Cloud's `xai/` prefix.
    func makeGrokImageStream(
        messages: [Message],
        modelID: String,
        grokModelID: String,
        controls: GenerationControls
    ) throws -> AsyncThrowingStream<StreamEvent, Error> {
        let attached = Self.images(in: messages.last { $0.role == .user })
        guard attached.count <= Self.maximumReferenceImages else {
            throw LLMError.invalidRequest(message: "Grok Imagine takes at most \(Self.maximumReferenceImages) images.")
        }
        // "Now make it night" edits the latest image in the chat.
        let latest = attached.isEmpty ? messages.reversed().lazy.compactMap { Self.images(in: $0).first }.first : nil
        let references = attached.isEmpty ? [latest].compactMap { $0 } : attached
        // Only such a follow-up needs the earlier prompts for context.
        let prompt = try XAIMediaPromptSupport.prompt(from: messages, mode: latest == nil ? .none : .image)

        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let body = try Self.grokImageBody(
                        modelID: modelID,
                        grokModelID: grokModelID,
                        prompt: prompt,
                        references: references,
                        controls: controls.xaiImageGeneration
                    )
                    let data = try await sendGrokImageRequest(body, isEdit: !references.isEmpty)
                    let response = try JSONDecoder.snakeCaseConverting().decode(XAIImageGenerationResponse.self, from: data)
                    let images = XAIMediaImageSupport.resolveImageOutputs(from: response.mediaItems)
                    guard !images.isEmpty else {
                        throw OMPPassMediaError(message: "Grok Imagine returned no image.")
                    }
                    continuation.yield(.messageStart(id: response.resolvedID ?? "img_\(UUID().uuidString)"))
                    for image in images {
                        continuation.yield(.contentDelta(.image(image)))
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

    private static func images(in message: Message?) -> [ImageContent] {
        (message?.content ?? []).compactMap { part in
            guard case .image(let image) = part else { return nil }
            return image
        }
    }

    static func grokImageBody(
        modelID: String,
        grokModelID: String,
        prompt: String,
        references: [ImageContent],
        controls: XAIImageGenerationControls?
    ) throws -> [String: Any] {
        let chosenRatio = controls?.aspectRatio ?? controls?.size?.mappedAspectRatio
        // Cloud's own client always asks for a square, which would crop the photo being edited.
        let ratio = chosenRatio
            ?? references.first.flatMap(ImagePixelDimensionsCache.dimensions).flatMap(XAIAspectRatio.closest)
            ?? .ratio1x1
        var body: [String: Any] = [
            "model": modelID,
            "prompt": prompt,
            "n": min(max(controls?.count ?? 1, 1), 10),
            "aspect_ratio": ratio.rawValue,
            "resolution": XAIImageResolution.res1k.rawValue,
            "response_format": "b64_json",
        ]
        if XAIModelSupport.supportsImageResolutionControl(grokModelID), let resolution = controls?.resolution {
            body["resolution"] = resolution.rawValue
        }
        if let quality = controls?.quality, XAIModelSupport.supportedImageQualities(for: grokModelID).contains(quality) {
            body["quality"] = quality.rawValue
        }
        if !references.isEmpty {
            body["images"] = try references.map { image in
                guard let link = try XAIMediaImageSupport.imageURLString(image) else {
                    throw LLMError.invalidRequest(message: "An attached image couldn't be read. Attach it again.")
                }
                return ["image_url": link]
            }
        }
        return body
    }

    private func sendGrokImageRequest(_ body: [String: Any], isEdit: Bool) async throws -> Data {
        // Older Cloud deployments take edits on the generation route, and answer 404 on the other.
        for path in isEdit ? ["images/edits", "images/generations"] : ["images/generations"] {
            let request = try makeAuthorizedJSONRequest(
                url: validatedURL("\(v1BaseURL)/\(path)"),
                apiKey: apiKey,
                body: body,
                additionalHeaders: Self.outboundHeaders(),
                timeoutSeconds: Self.imageTimeout
            )
            let (data, response) = try await networkManager.sendRawRequest(request)
            if (200..<300).contains(response.statusCode) { return data }
            guard response.statusCode == 404, path == "images/edits" else {
                throw OMPPassMediaClient.refusal(status: response.statusCode, data: data)
            }
        }
        throw OMPPassMediaError(message: "Stencil Cloud doesn't take image edits.", status: 404)
    }
}

extension XAIAspectRatio {
    /// The supported ratio nearest to an image's own.
    static func closest(to size: CGSize) -> XAIAspectRatio? {
        guard size.width > 0, size.height > 0 else { return nil }
        let target = log(size.width / size.height)
        return allCases.compactMap { ratio -> (ratio: XAIAspectRatio, distance: Double)? in
            let sides = ratio.rawValue.split(separator: ":").compactMap { Double($0) }
            guard sides.count == 2 else { return nil }
            return (ratio, abs(log(sides[0] / sides[1]) - target))
        }
        .min { $0.distance < $1.distance }?.ratio
    }
}
