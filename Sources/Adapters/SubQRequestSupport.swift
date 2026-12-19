import Foundation

extension SubQAdapter {
    func buildRequest(
        messages: [Message],
        modelID: String,
        controls: GenerationControls,
        tools: [ToolDefinition],
        streaming: Bool
    ) throws -> URLRequest {
        let includePDF = (controls.pdfProcessingMode ?? .native) == .native

        var body: [String: Any] = [
            "model": modelID,
            "messages": try translateMessages(messages, includePDF: includePDF),
            "stream": streaming
        ]

        // SubQ Savant fixes temperature at 1 and returns HTTP 400 unsupported_value
        // for any other value, so omit temperature on Chat Completions requests.
        if let topP = controls.topP {
            body["top_p"] = topP
        }
        if let maxTokens = controls.maxTokens {
            body["max_tokens"] = maxTokens
        }

        applyReasoning(to: &body, controls: controls, modelID: modelID)

        if !tools.isEmpty, let functionTools = translateTools(tools) as? [[String: Any]] {
            body["tools"] = functionTools
        }

        for (key, value) in controls.providerSpecific {
            body[key] = value.value
        }

        return try makeAuthorizedJSONRequest(
            url: validatedURL("\(baseURL)/chat/completions"),
            apiKey: apiKey,
            body: body,
            includeUserAgent: false
        )
    }

    private func applyReasoning(to body: inout [String: Any], controls: GenerationControls, modelID: String) {
        guard modelSupportsReasoning(providerConfig: providerConfig, modelID: modelID) else { return }
        guard let reasoning = controls.reasoning, reasoning.enabled else { return }

        // SubQ Savant always reasons and accepts `low`, `high` (default), or `max`.
        // `none` returns HTTP 400 unsupported_value.
        let effort = ModelCapabilityRegistry.normalizedReasoningEffort(
            reasoning.effort ?? .high,
            for: providerConfig.type,
            modelID: modelID
        )
        switch effort {
        case .none, .minimal, .low:
            body["reasoning_effort"] = "low"
        case .medium, .high:
            body["reasoning_effort"] = "high"
        case .xhigh, .max:
            body["reasoning_effort"] = "max"
        }
    }

    private func translateMessages(_ messages: [Message], includePDF: Bool) throws -> [[String: Any]] {
        try translateMessagesToOpenAIFormat(messages) { message in
            try translateNonToolMessage(message, includePDF: includePDF)
        }
    }

    private func translateNonToolMessage(_ message: Message, includePDF: Bool) throws -> [String: Any] {
        let split = splitContentParts(
            message.content,
            separator: "\n",
            includeImages: true,
            includeAudio: false,
            includePDF: includePDF
        )

        var dict: [String: Any] = [
            "role": message.role.rawValue
        ]

        switch message.role {
        case .system:
            dict["content"] = split.visible

        case .assistant:
            let hasToolCalls = (message.toolCalls?.isEmpty == false)
            if split.visible.isEmpty {
                dict["content"] = hasToolCalls ? NSNull() : ""
            } else {
                dict["content"] = split.visible
            }
            if let thinking = split.thinkingOrNil {
                dict["reasoning"] = thinking
            }
            if let toolCalls = message.toolCalls, !toolCalls.isEmpty {
                dict["tool_calls"] = translateToolCallsToOpenAIFormat(toolCalls)
            }

        case .user:
            if split.hasRichUserContent {
                dict["content"] = try translateUserContentPartsToOpenAIFormat(
                    message.content,
                    filePartBuilder: includePDF ? pdfFilePart : nil
                )
            } else {
                dict["content"] = split.visible
            }

        case .tool:
            dict["content"] = split.visible
        }

        return dict
    }

    private func pdfFilePart(_ file: FileContent) throws -> [String: Any]? {
        guard normalizedMIMEType(file.mimeType) == "application/pdf" else { return nil }
        let fileData: String
        if let data = file.data {
            fileData = mediaDataURI(mimeType: "application/pdf", data: data)
        } else if let url = file.url, url.isFileURL {
            fileData = mediaDataURI(mimeType: "application/pdf", data: try resolveFileData(from: url))
        } else {
            return nil
        }
        return ["type": "file", "file": ["filename": file.filename, "file_data": fileData]]
    }
}
