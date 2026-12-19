import Foundation

enum OpenAIResponsesInputSupport {
    static func mediaCapabilities(providerConfig: ProviderConfig, modelID: String) -> ModelCapability {
        if providerConfig.type == .ompPass {
            guard modelID.lowercased() == "openai/gpt-6.3-astra" else { return [] }
            if let model = findConfiguredModel(in: providerConfig, for: modelID) {
                return ModelSettingsResolver.resolve(model: model, providerType: .ompPass)
                    .capabilities
                    .intersection([.audio])
            }
            return [.audio]
        }
        guard providerConfig.type == .openai || providerConfig.type == .openaiWebSocket,
              OpenAIModelSupport.isGPT63Astra(modelID) else { return [] }
        if let model = findConfiguredModel(in: providerConfig, for: modelID) {
            return ModelSettingsResolver.resolve(model: model, providerType: providerConfig.type).capabilities
        }
        return [.audio]
    }

    static func containsUserVideo(_ messages: [Message]) -> Bool {
        messages.contains { message in
            message.role == .user && message.content.contains { part in
                if case .video = part { return true }
                return false
            }
        }
    }

    // Responses uses audio_url, unlike Chat Completions' input_audio.data/format.
    static func audioContentPart(
        _ audio: AudioContent,
        baseURL: String,
        apiKey: String,
        networkManager: NetworkManager,
        allowHostedFileUpload: Bool = true
    ) async throws -> [String: Any] {
        let mimeType: String
        switch normalizedMIMEType(audio.mimeType) {
        case "audio/x-wav", "audio/wav": mimeType = "audio/wav"
        case "audio/mp3", "audio/mpeg": mimeType = "audio/mpeg"
        case "audio/x-m4a", "audio/m4a", "audio/mp4": mimeType = "audio/mp4"
        case "audio/ogg", "audio/webm": mimeType = normalizedMIMEType(audio.mimeType)
        default:
            throw LLMError.invalidRequest(message: "Attach a WAV, MP3, M4A, WebM, or Ogg recording for GPT-6.3 Astra.")
        }
        guard let data = try resolveAudioData(audio) else {
            throw LLMError.invalidRequest(message: "GPT-6.3 Astra requires a local audio recording.")
        }
        guard data.count <= 100 * 1024 * 1024 else {
            throw LLMError.invalidRequest(message: "The recording exceeds OpenAI's 100 MiB audio file limit.")
        }
        let prefix = "data:\(mimeType);base64,"
        let encodedSize = prefix.utf8.count + 4 * ((data.count + 2) / 3)
        if encodedSize <= 50 * 1024 * 1024 {
            return ["type": "input_audio", "audio_url": prefix + data.base64EncodedString()]
        }
        guard allowHostedFileUpload else {
            throw LLMError.invalidRequest(message: "The recording exceeds the 50 MiB inline audio limit.")
        }

        let suffix = ["audio/mpeg": "mp3", "audio/mp4": "m4a"][mimeType] ?? String(mimeType.dropFirst(6))
        let file = FileContent(mimeType: mimeType, filename: audio.url?.lastPathComponent ?? "audio.\(suffix)", data: data)
        guard let hosted = try await ProviderHostedFileStore.shared.uploadOpenAIFile(
            file: file, baseURL: baseURL, apiKey: apiKey, networkManager: networkManager
        ) else {
            throw LLMError.invalidRequest(message: "Unable to upload the recording to OpenAI.")
        }
        return ["type": "input_audio", "file_id": hosted.id]
    }

    static func videoContentPart(
        _ video: VideoContent,
        baseURL: String,
        apiKey: String,
        networkManager: NetworkManager
    ) async throws -> [String: Any] {
        let file = FileContent(
            mimeType: video.mimeType,
            filename: video.url?.lastPathComponent ?? (video.mimeType == "video/webm" ? "video.webm" : "video.mp4"),
            data: video.data,
            url: video.url
        )
        guard let hosted = try await ProviderHostedFileStore.shared.uploadOpenAIFile(
            file: file, baseURL: baseURL, apiKey: apiKey, networkManager: networkManager
        ) else {
            throw LLMError.invalidRequest(message: "Attach a local video for OpenAI video understanding.")
        }
        return ["type": "input_video_reference", "execution": "server", "file_id": hosted.id]
    }

    static func textContentPart(_ text: String, role: MessageRole) -> [String: Any] {
        [
            "type": textContentType(for: role),
            "text": text
        ]
    }

    static func textContentType(for role: MessageRole) -> String {
        role == .assistant ? "output_text" : "input_text"
    }

    static func imageContentPart(imageURL: String) -> [String: Any] {
        [
            "type": "input_image",
            "image_url": imageURL
        ]
    }

    static func remoteFileContentPart(url: URL) -> [String: Any] {
        [
            "type": "input_file",
            "file_url": url.absoluteString
        ]
    }

    static func hostedFileContentPart(fileID: String) -> [String: Any] {
        [
            "type": "input_file",
            "file_id": fileID
        ]
    }

    static func inlineFileContentPart(file: FileContent, mimeType: String, data: Data) -> [String: Any] {
        [
            "type": "input_file",
            "filename": file.filename,
            "file_data": mediaDataURI(mimeType: mimeType, data: data)
        ]
    }

    static func fallbackFileContentPart(file: FileContent, role: MessageRole) -> [String: Any] {
        textContentPart(AttachmentPromptRenderer.fallbackText(for: file), role: role)
    }

    /// `providerName` is not always "OpenAI": `OpenAIAdapter` is also the `/responses`
    /// delegate for OpenCode Go (gpt-5.6-luna) and Ramp Router, and naming the wrong
    /// vendor in a notice the model reads back is needlessly confusing.
    static func unsupportedVideoContentPart(
        video: VideoContent,
        role: MessageRole,
        providerName: String = "OpenAI"
    ) -> [String: Any] {
        textContentPart(
            unsupportedVideoInputNotice(video, providerName: providerName, apiName: "Responses API"),
            role: role
        )
    }

    static func functionCallItem(_ call: ToolCall) -> [String: Any] {
        [
            "type": "function_call",
            "call_id": call.id,
            "name": call.name,
            "arguments": encodeJSONObject(call.arguments)
        ]
    }

    static func functionCallOutputItem(_ result: ToolResult) -> [String: Any] {
        [
            "type": "function_call_output",
            "call_id": result.toolCallID,
            "output": sanitizedToolOutput(result.content, toolName: result.toolName)
        ]
    }

    static func responsesToolDefinition(_ tool: ToolDefinition) -> [String: Any] {
        [
            "type": "function",
            "name": tool.name,
            "description": tool.description,
            "parameters": toolParametersSchema(tool.parameters)
        ]
    }

    static func sanitizedToolOutput(_ raw: String, toolName: String?) -> String {
        if let trimmed = raw.trimmedNonEmpty { return trimmed }

        if let toolName, !toolName.isEmpty {
            return "Tool \(toolName) returned no output"
        }
        return "Tool returned no output"
    }

    static func shouldAllowNativeFileInput(
        mimeType: String,
        supportsNativeFileInput: Bool,
        allowNativePDF: Bool
    ) -> Bool {
        supportsNativeFileInput
            && openAISupportedFileMIMETypes.contains(mimeType)
            && (mimeType != "application/pdf" || allowNativePDF)
    }
}
