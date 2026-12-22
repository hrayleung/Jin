import Foundation

extension CerebrasAdapter {
    func buildRequest(
        messages: [Message],
        modelID: String,
        controls: GenerationControls,
        tools: [ToolDefinition],
        streaming: Bool
    ) throws -> URLRequest {
        let isInkling = modelID.lowercased() == "inkling-2-small"
        let thinkingHistory: ThinkingHistory
        if isInkling {
            thinkingHistory = .reasoningField
        } else {
            // Cerebras `clear_thinking` defaults to true. Only replay prior thinking
            // in assistant content when the user explicitly preserves it.
            let preservesThinking = (controls.providerSpecific["clear_thinking"]?.value as? Bool) == false
            thinkingHistory = preservesThinking ? .thinkTags : .omitted
        }

        var body: [String: Any] = [
            "model": modelID,
            "messages": try translateMessages(messages, modelID: modelID, thinkingHistory: thinkingHistory),
            "stream": streaming
        ]

        if let temperature = controls.temperature {
            body["temperature"] = min(max(temperature, 0), 1.5)
        }
        if let maxTokens = controls.maxTokens {
            body["max_completion_tokens"] = maxTokens
        }
        if let topP = controls.topP {
            body["top_p"] = topP
        }

        if let reasoning = controls.reasoning {
            let isThinkingDisabled = (reasoning.enabled == false) || (reasoning.effort == ReasoningEffort.none)
            if isThinkingDisabled {
                body["reasoning_effort"] = "none"
            } else {
                body["reasoning_format"] = "parsed"
                if let effort = reasoning.effort {
                    body["reasoning_effort"] = effort.rawValue
                }
            }
        }

        if !tools.isEmpty, let functionTools = translateTools(tools) as? [[String: Any]] {
            body["tools"] = functionTools
        }

        for (key, value) in controls.providerSpecific {
            // GLM's "Preserve thinking" setting outlives a model switch; Inkling rejects it.
            if isInkling, key == "clear_thinking" { continue }
            body[key] = value.value
        }

        return try makeAuthorizedJSONRequest(
            url: validatedURL("\(baseURLRoot)/v1/chat/completions"),
            apiKey: apiKey,
            body: body
        )
    }

    /// How earlier thinking goes back to the model.
    private enum ThinkingHistory {
        case omitted
        case thinkTags
        case reasoningField
    }

    private func translateMessages(
        _ messages: [Message],
        modelID: String,
        thinkingHistory: ThinkingHistory
    ) throws -> [[String: Any]] {
        let supportsVision = modelSupportsVision(modelID)
        return try translateMessagesToOpenAIFormat(messages) { message in
            try translateNonToolMessage(message, supportsVision: supportsVision, thinkingHistory: thinkingHistory)
        }
    }

    /// Cerebras accepts images only as base64 PNG or JPEG data.
    private func replacingUnsupportedImages(in parts: [ContentPart]) -> [ContentPart] {
        parts.map { part in
            guard case .image(let image) = part else { return part }
            let isInline = image.data != nil || image.url?.isFileURL == true
            if isInline, ["image/png", "image/jpeg"].contains(image.mimeType.lowercased()) {
                return part
            }
            return .text("[Image attachment omitted: Cerebras accepts only PNG and JPEG images]")
        }
    }

    private func translateNonToolMessage(
        _ message: Message,
        supportsVision: Bool,
        thinkingHistory: ThinkingHistory
    ) throws -> [String: Any] {
        let parts = supportsVision ? replacingUnsupportedImages(in: message.content) : message.content
        let split = splitContentParts(
            parts,
            includeImages: supportsVision,
            imageUnsupportedMessage: supportsVision
                ? nil
                : "[Image attachment omitted: this model does not support vision]"
        )

        var dict: [String: Any] = [
            "role": message.role.rawValue
        ]

        switch message.role {
        case .system:
            dict["content"] = split.visible

        case .user:
            if split.hasRichUserContent {
                dict["content"] = try translateUserContentPartsToOpenAIFormat(parts, audioPartBuilder: nil)
            } else {
                dict["content"] = split.visible
            }

        case .assistant:
            let hasToolCalls = (message.toolCalls?.isEmpty == false)
            let thinking = thinkingHistory == .thinkTags ? split.thinking : ""
            let content = assistantContent(visible: split.visible, thinking: thinking)
            if content.isEmpty, hasToolCalls {
                dict["content"] = NSNull()
            } else {
                dict["content"] = content
            }
            if thinkingHistory == .reasoningField, let thinking = split.thinkingOrNil {
                dict["reasoning"] = thinking
            }

            if let toolCalls = message.toolCalls, !toolCalls.isEmpty {
                dict["tool_calls"] = translateToolCallsToOpenAIFormat(toolCalls)
            }

        case .tool:
            dict["content"] = ""
        }

        return dict
    }

    private func assistantContent(visible: String, thinking: String) -> String {
        guard !thinking.isEmpty else {
            return visible
        }

        if visible.isEmpty {
            return "<think>\(thinking)</think>"
        }

        return "<think>\(thinking)</think>\n\(visible)"
    }
}
