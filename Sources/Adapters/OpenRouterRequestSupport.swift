import Foundation

extension OpenRouterAdapter {
    func buildRequest(
        messages: [Message],
        modelID: String,
        controls: GenerationControls,
        tools: [ToolDefinition],
        streaming: Bool
    ) throws -> URLRequest {
        let imageGenerationModel = isImageGenerationModel(modelID)
        let lowerModelID = modelID.lowercased()
        // Gemini models that ignore/deprecate sampling keep doing so behind OpenRouter, so
        // honour the same exact-ID list the native Gemini/Vertex builders use. The
        // openai/gpt-6 family and OpenRouter's other no-sampling IDs are gated by the
        // verified supported_parameters deny list (`openRouterOmitsSamplingParameters`).
        let omitsSamplingParameters = openRouterOmitsSamplingParameters(modelID: lowerModelID)
            || !GeminiModelConstants.supportsCustomSamplingParameters(lowerModelID)
        let unsupportedSamplingParameterKeys: Set<String> = [
            "temperature",
            "top_p",
            "top_k",
            "min_p",
            "repetition_penalty"
        ]

        var body: [String: Any] = [
            "model": modelID,
            "messages": try translateMessages(
                messages,
                modelID: modelID,
                includePDF: (controls.pdfProcessingMode ?? .native) == .native
                    && JinModelSupport.supportsNativePDF(providerType: .openrouter, modelID: modelID)
            ),
            "stream": streaming
        ]

        if streaming {
            // Request a trailing usage chunk so input/output token counts populate.
            body["stream_options"] = ["include_usage": true]
        }

        let requestShape = ModelCapabilityRegistry.requestShape(for: providerConfig.type, modelID: modelID)
        let shouldOmitSamplingControls = applyReasoning(
            to: &body,
            controls: controls,
            modelID: modelID,
            requestShape: requestShape
        )

        if !shouldOmitSamplingControls && !omitsSamplingParameters {
            if let temperature = controls.temperature {
                body["temperature"] = temperature
            }
            if ModelCapabilityRegistry.supportsTopP(for: .openrouter, modelID: modelID),
               let topP = controls.topP {
                body["top_p"] = topP
            }
        }

        let supportsMaxTokens = GeminiModelConstants.supportsMaxOutputTokens(lowerModelID)
        if supportsMaxTokens, let maxTokens = controls.maxTokens {
            body["max_tokens"] = maxTokens
        }

        if imageGenerationModel {
            applyImageGeneration(to: &body, controls: controls, modelID: modelID)
        }

        if controls.webSearch?.enabled == true, modelSupportsWebSearch(for: modelID) {
            var plugins = body["plugins"] as? [[String: Any]] ?? []
            plugins.append(["id": "web"])
            body["plugins"] = plugins
        }

        if !imageGenerationModel,
           supportsClientFunctionTools(modelID: modelID),
           !tools.isEmpty,
           let functionTools = translateTools(tools) as? [[String: Any]] {
            body["tools"] = functionTools
        }

        for (key, value) in controls.providerSpecific {
            let lowerKey = key.lowercased()
            if omitsSamplingParameters,
               unsupportedSamplingParameterKeys.contains(lowerKey) {
                continue
            }
            if !supportsMaxTokens,
               (lowerKey == "max_tokens" || lowerKey == "max_output_tokens") {
                continue
            }
            body[key] = value.value
        }

        if !ModelCapabilityRegistry.supportsTopP(for: .openrouter, modelID: modelID) {
            body.removeValue(forKey: "top_p")
        }

        return try makeAuthorizedJSONRequest(
            url: validatedURL("\(baseURL)/chat/completions"),
            apiKey: apiKey,
            body: body,
            additionalHeaders: openRouterHeaders,
            includeUserAgent: false
        )
    }

    func isVideoGenerationModel(_ modelID: String) -> Bool {
        if let model = findConfiguredModel(in: providerConfig, for: modelID) {
            let resolved = ModelSettingsResolver.resolve(model: model, providerType: providerConfig.type)
            if resolved.capabilities.contains(.videoGeneration) {
                return true
            }
        }

        return ModelCatalog.entry(for: modelID, provider: .openrouter)?.capabilities.contains(.videoGeneration) == true
    }

    private func translateMessages(
        _ messages: [Message], modelID: String, includePDF: Bool
    ) throws -> [[String: Any]] {
        let includeVideo = modelSupportsVideoInput(providerConfig: providerConfig, modelID: modelID)
        return try translateMessagesToOpenAIFormat(messages) { message in
            try translateNonToolMessage(message, includeVideo: includeVideo, includePDF: includePDF)
        }
    }

    private func translateNonToolMessage(
        _ message: Message, includeVideo: Bool, includePDF: Bool
    ) throws -> [String: Any] {
        let split = splitContentParts(
            message.content,
            includeImages: true,
            includeAudio: true,
            includeVideo: includeVideo,
            includePDF: includePDF
        )

        var dict: [String: Any] = [
            "role": message.role.rawValue
        ]

        switch message.role {
        case .system:
            dict["content"] = split.visible

        case .user:
            if split.hasRichUserContent {
                dict["content"] = try translateUserContentPartsToOpenAIFormat(
                    message.content,
                    videoPartBuilder: includeVideo ? openAIInputVideoPart : nil,
                    filePartBuilder: includePDF ? pdfFilePart : nil
                )
            } else {
                dict["content"] = split.visible
            }

        case .assistant:
            let hasToolCalls = (message.toolCalls?.isEmpty == false)
            if split.visible.isEmpty {
                dict["content"] = hasToolCalls ? NSNull() : ""
            } else {
                dict["content"] = split.visible
            }

            if !split.thinking.isEmpty {
                dict["reasoning"] = split.thinking
            }

            if let toolCalls = message.toolCalls, !toolCalls.isEmpty {
                dict["tool_calls"] = translateToolCallsToOpenAIFormat(toolCalls)
            }

        case .tool:
            dict["content"] = ""
        }

        return dict
    }

    private func pdfFilePart(_ file: FileContent) throws -> [String: Any]? {
        guard normalizedMIMEType(file.mimeType) == "application/pdf" else { return nil }
        let fileData: String
        if let data = file.data {
            fileData = mediaDataURI(mimeType: "application/pdf", data: data)
        } else if let url = file.url {
            fileData = url.isFileURL
                ? mediaDataURI(mimeType: "application/pdf", data: try resolveFileData(from: url))
                : url.absoluteString
        } else {
            return nil
        }
        return ["type": "file", "file": ["filename": file.filename, "file_data": fileData]]
    }

    private func applyImageGeneration(
        to body: inout [String: Any],
        controls: GenerationControls,
        modelID: String
    ) {
        let responseMode = controls.imageGeneration?.responseMode ?? .textAndImage
        body["modalities"] = openRouterModalities(for: responseMode)

        if let seed = controls.imageGeneration?.seed,
           GeminiModelConstants.supportsImageSeed(modelID) {
            body["seed"] = seed
        }
    }

    private func openRouterModalities(for responseMode: ImageResponseMode) -> [String] {
        switch responseMode {
        case .textAndImage:
            return ["text", "image"]
        case .imageOnly:
            return ["image"]
        }
    }

    /// OpenRouter-specific reasoning application. Adds `include_reasoning` field
    /// on top of the standard OpenAI-compatible reasoning logic.
    private func applyReasoning(
        to body: inout [String: Any],
        controls: GenerationControls,
        modelID: String,
        requestShape: ModelRequestShape
    ) -> Bool {
        guard modelSupportsReasoning(providerConfig: providerConfig, modelID: modelID) else {
            return false
        }
        guard let reasoning = controls.reasoning else { return false }

        switch requestShape {
        case .openAIResponses, .openAICompatible:
            // Toggle-only models (no effort values in supported_parameters, e.g.
            // poolside/laguna-xs-2.1, nex-agi/nex-n2-mini) carry a nil effort by
            // normalization; that must not be misread as "none". They use
            // OpenRouter's documented boolean form instead.
            if usesToggleOnlyReasoning(modelID: modelID) {
                let enabled = reasoning.enabled || !ModelSettingsResolver.defaultReasoningCanDisable(
                    for: .openrouter, modelID: modelID
                )
                body["include_reasoning"] = enabled
                body["reasoning"] = ["enabled": enabled]
                return enabled && requestShape == .openAIResponses
            }

            if reasoning.enabled == false || (reasoning.effort ?? ReasoningEffort.none) == ReasoningEffort.none {
                // Always-on models (e.g. stealth/ox-alpha) reject effort "none".
                // Fall back to the lowest supported effort instead of disabling.
                if !ModelSettingsResolver.defaultReasoningCanDisable(
                    for: .openrouter,
                    modelID: modelID
                ) {
                    let fallback = ModelCapabilityRegistry.supportedReasoningEfforts(
                        for: .openrouter,
                        modelID: modelID,
                        declaredEfforts: OpenAICompatibleReasoningSupport.declaredReasoningEfforts(
                            providerConfig: providerConfig,
                            modelID: modelID
                        )
                    ).first ?? .low
                    body["include_reasoning"] = true
                    body["reasoning"] = [
                        "effort": OpenAICompatibleReasoningSupport.mapReasoningEffort(
                            fallback,
                            providerConfig: providerConfig,
                            modelID: modelID
                        )
                    ]
                    return false
                }
                body["include_reasoning"] = false
                body["reasoning"] = ["effort": "none"]
                return false
            }

            let effort = reasoning.effort ?? .medium
            body["include_reasoning"] = true
            body["reasoning"] = [
                "effort": OpenAICompatibleReasoningSupport.mapReasoningEffort(
                    effort,
                    providerConfig: providerConfig,
                    modelID: modelID
                )
            ]
            return requestShape == .openAIResponses

        case .anthropic, .gemini:
            return OpenAICompatibleReasoningSupport.applyReasoning(
                to: &body,
                controls: controls,
                providerConfig: providerConfig,
                modelID: modelID,
                requestShape: requestShape
            )
        }
    }

    private func usesToggleOnlyReasoning(modelID: String) -> Bool {
        if let model = findConfiguredModel(in: providerConfig, for: modelID) {
            let resolved = ModelSettingsResolver.resolve(model: model, providerType: providerConfig.type)
            return resolved.reasoningConfig?.type == .toggle
        }

        return ModelCatalog.entry(for: modelID, provider: .openrouter)?.reasoningConfig?.type == .toggle
    }

    private func modelSupportsWebSearch(for modelID: String) -> Bool {
        guard let model = findConfiguredModel(in: providerConfig, for: modelID) else {
            return ModelCapabilityRegistry.supportsWebSearch(
                for: providerConfig.type,
                modelID: modelID
            )
        }

        let resolved = ModelSettingsResolver.resolve(model: model, providerType: providerConfig.type)
        return resolved.supportsWebSearch
    }

    private func supportsClientFunctionTools(modelID: String) -> Bool {
        guard let model = findConfiguredModel(in: providerConfig, for: modelID) else {
            return ModelCatalog.entry(for: modelID, provider: .openrouter)?.capabilities.contains(.toolCalling) == true
        }

        let resolved = ModelSettingsResolver.resolve(model: model, providerType: providerConfig.type)
        return resolved.capabilities.contains(.toolCalling)
    }

    private func isImageGenerationModel(_ modelID: String) -> Bool {
        if let model = findConfiguredModel(in: providerConfig, for: modelID) {
            let resolved = ModelSettingsResolver.resolve(model: model, providerType: providerConfig.type)
            if resolved.capabilities.contains(.imageGeneration) {
                return true
            }
        }

        return ModelCatalog.entry(for: modelID, provider: .openrouter)?.capabilities.contains(.imageGeneration) == true
    }
}
