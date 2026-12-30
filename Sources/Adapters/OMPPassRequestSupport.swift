import Foundation

enum OMPPassRequestSupport {
    static let clientHeaderField = "X-Stencil-Client"
    static let sessionHeaderField = "X-Session-ID"
    static let speedHeaderField = "x-stencil-speed"
    static let keyValidationSessionID = "jin-omp-pass-key-validation"

    /// Stencil Cloud client identity (`<name>/<version> (<os>-<arch>)`).
    static var clientIdentity: String {
        let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)?
            .trimmedNonEmpty ?? "0.0.0"
        #if arch(arm64)
        let arch = "arm64"
        #elseif arch(x86_64)
        let arch = "x86_64"
        #else
        let arch = "unknown"
        #endif
        return "Jin/\(version) (darwin-\(arch))"
    }

    static func resolvedSessionID(fallback: String? = nil) -> String? {
        NetworkDebugLogScope.current?.conversationID?.trimmedNonEmpty
            ?? fallback?.trimmedNonEmpty
    }

    static func stripBodySpeed(from body: inout [String: Any]) {
        body.removeValue(forKey: "service_tier")
        body.removeValue(forKey: "speed")
    }

    /// Gemini 4 returns an API error for `temperature`, `top_p` or `top_k`, and Cloud relays
    /// `google/*` to Google. `gemini-4-helium` is Cloud's alias for Google's `gemini-helium`.
    static func supportsSamplingParameters(_ modelID: String) -> Bool {
        let googleID = modelID.trimmedLowercased == "google/gemini-4-helium" ? "gemini-helium" : modelID
        return GeminiModelConstants.supportsCustomSamplingParameters(googleID)
    }
}

extension OMPPassAdapter {
    static func outboundHeaders(fallbackSessionID: String? = nil) -> [String: String] {
        var headers: [String: String] = [
            OMPPassRequestSupport.clientHeaderField: OMPPassRequestSupport.clientIdentity
        ]
        if let sessionID = OMPPassRequestSupport.resolvedSessionID(fallback: fallbackSessionID) {
            headers[OMPPassRequestSupport.sessionHeaderField] = sessionID
        }
        return headers
    }

    /// Resolves `x-stencil-speed` only when the active model row advertises the selected
    /// tier (`priority` → `"fast"`, `ultrafast` → `"ultrafast"`), matching
    /// `applyStencilSpeedHeader` in `@oh-my-pi/pi-ai`.
    static func speedHeaders(
        for modelID: String,
        providerConfig: ProviderConfig,
        controls: GenerationControls
    ) -> [String: String] {
        let configuredModel = providerConfig.models.first {
            $0.id.caseInsensitiveCompare(modelID) == .orderedSame
        }
        guard let tier = OpenAIServiceTier.selected(
            in: controls,
            modelID: modelID,
            providerType: .ompPass,
            catalogMetadata: configuredModel?.catalogMetadata
        ) else {
            return [:]
        }

        switch tier {
        case .priority, .fast:
            return [OMPPassRequestSupport.speedHeaderField: "fast"]
        case .ultrafast:
            return [OMPPassRequestSupport.speedHeaderField: "ultrafast"]
        case .defaultTier, .flex, .scale:
            return [:]
        }
    }

    static func outboundHeaders(
        for modelID: String,
        providerConfig: ProviderConfig,
        controls: GenerationControls,
        fallbackSessionID: String? = nil
    ) -> [String: String] {
        var headers = outboundHeaders(fallbackSessionID: fallbackSessionID)
        for (field, value) in speedHeaders(for: modelID, providerConfig: providerConfig, controls: controls) {
            headers[field] = value
        }
        return headers
    }

    func buildChatCompletionsRequest(
        messages: [Message],
        modelID: String,
        controls: GenerationControls,
        tools: [ToolDefinition],
        streaming: Bool
    ) throws -> URLRequest {
        var body: [String: Any] = [
            "model": modelID,
            "messages": try translateChatCompletionsMessages(messages, modelID: modelID),
            "stream": streaming
        ]

        let supportsSampling = OMPPassRequestSupport.supportsSamplingParameters(modelID)
        if supportsSampling, let temperature = controls.temperature {
            body["temperature"] = temperature
        }
        if let maxTokens = controls.maxTokens {
            body["max_tokens"] = maxTokens
        }
        if supportsSampling, let topP = controls.topP,
           ModelCapabilityRegistry.supportsTopP(for: .ompPass, modelID: modelID) {
            body["top_p"] = topP
        }

        applyChatCompletionsReasoningEffort(to: &body, modelID: modelID, controls: controls)

        if !tools.isEmpty, let functionTools = translateTools(tools) as? [[String: Any]], !functionTools.isEmpty {
            body["tools"] = functionTools
        }

        for (key, value) in controls.providerSpecific {
            // Strict `/v1/chat/completions` rejects the Responses-style nested `reasoning` object.
            guard key != "reasoning" else { continue }
            if !supportsSampling, ["temperature", "top_p", "top_k"].contains(key) { continue }
            body[key] = value.value
        }

        OMPPassRequestSupport.stripBodySpeed(from: &body)

        return try makeAuthorizedJSONRequest(
            url: validatedURL("\(v1BaseURL)/chat/completions"),
            apiKey: apiKey,
            body: body,
            additionalHeaders: Self.outboundHeaders(
                for: modelID,
                providerConfig: providerConfig,
                controls: controls
            )
        )
    }

    private func applyChatCompletionsReasoningEffort(
        to body: inout [String: Any],
        modelID: String,
        controls: GenerationControls
    ) {
        let configuredModel = providerConfig.models.first {
            $0.id.caseInsensitiveCompare(modelID) == .orderedSame
        }
        let supportsReasoning: Bool = {
            if let configuredModel {
                return ModelSettingsResolver.resolve(model: configuredModel, providerType: .ompPass)
                    .capabilities.contains(.reasoning)
            }
            if let entry = ModelCatalog.entry(for: modelID, provider: .ompPass) {
                return entry.capabilities.contains(.reasoning)
            }
            return ModelCapabilityRegistry.defaultReasoningConfig(for: .ompPass, modelID: modelID) != nil
        }()
        guard supportsReasoning else { return }

        let declaredEfforts = OpenAICompatibleReasoningSupport.declaredReasoningEfforts(
            providerConfig: providerConfig,
            modelID: modelID
        )
        let supportedEfforts = ModelCapabilityRegistry.supportedReasoningEfforts(
            for: .ompPass,
            modelID: modelID,
            declaredEfforts: declaredEfforts
        )
        let canDisable = ModelSettingsResolver.defaultReasoningCanDisable(
            for: .ompPass,
            modelID: modelID,
            declaredEfforts: declaredEfforts
        )

        guard let reasoning = controls.reasoning else { return }

        if reasoning.enabled, let requested = reasoning.effort, requested != .none {
            let normalized = ModelCapabilityRegistry.normalizedReasoningEffort(
                requested,
                for: .ompPass,
                modelID: modelID,
                declaredEfforts: declaredEfforts
            )
            body["reasoning_effort"] = normalized.rawValue
            return
        }

        if !canDisable {
            let minimumEffort = supportedEfforts.first(where: { $0 != .none }) ?? .low
            body["reasoning_effort"] = minimumEffort.rawValue
        } else if supportedEfforts.contains(.none) {
            body["reasoning_effort"] = ReasoningEffort.none.rawValue
        }
    }

    private func translateChatCompletionsMessages(_ messages: [Message], modelID: String) throws -> [[String: Any]] {
        let includeVideo = modelSupportsVideoInput(providerConfig: providerConfig, modelID: modelID)
        let lowerModelID = modelID.lowercased()
        // DeepSeek vision models accept image parts on user messages only.
        let userImagesOnly = lowerModelID.hasPrefix("deepseek/")

        return try translateMessagesToOpenAIFormat(messages) { message in
            try translateNonToolMessage(
                message,
                includeVideo: includeVideo,
                includeImages: !userImagesOnly || message.role == .user
            )
        }
    }

    private func translateNonToolMessage(
        _ message: Message,
        includeVideo: Bool,
        includeImages: Bool
    ) throws -> [String: Any] {
        let split = splitContentParts(
            message.content,
            includeImages: includeImages,
            includeAudio: true,
            includeVideo: includeVideo
        )

        var dict: [String: Any] = ["role": message.role.rawValue]

        switch message.role {
        case .system:
            dict["content"] = split.visible

        case .user:
            if split.hasRichUserContent {
                dict["content"] = try translateUserContentPartsToOpenAIFormat(
                    message.content,
                    videoPartBuilder: includeVideo ? openAIInputVideoPart : nil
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
                dict["reasoning_content"] = split.thinking
            }

            if let toolCalls = message.toolCalls, !toolCalls.isEmpty {
                dict["tool_calls"] = translateToolCallsToOpenAIFormat(toolCalls)
            }

        case .tool:
            dict["content"] = split.visible
        }

        return dict
    }
}
