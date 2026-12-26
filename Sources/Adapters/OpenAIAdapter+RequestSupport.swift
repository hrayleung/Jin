import Foundation

extension OpenAIAdapter {
    func buildRequest(
        messages: [Message],
        modelID: String,
        controls: GenerationControls,
        tools: [ToolDefinition],
        streaming: Bool
    ) async throws -> URLRequest {
        let supportsNativeFileInput = supportsNativePDF(modelID)
        let mediaCapabilities = OpenAIResponsesInputSupport.mediaCapabilities(providerConfig: providerConfig, modelID: modelID)
        let allowNativePDF = (controls.pdfProcessingMode ?? .native) == .native
        let codeExecutionEnabled = controls.codeExecution?.enabled == true && supportsCodeExecution(modelID)
        let reasoningEffort = (controls.reasoning?.enabled == true) ? controls.reasoning?.effort : nil
        let reasoningEnabled = (reasoningEffort ?? .none) != .none
        let supportsSamplingParameters = supportsOpenAIResponsesSamplingParameters(
            modelID: modelID,
            reasoningEnabled: reasoningEnabled,
            providerType: providerConfig.type
        )
        let webSearchEnabled = controls.webSearch?.enabled == true && supportsWebSearch(modelID)

        var body: [String: Any] = [
            "model": modelID,
            "input": try await translateInput(
                messages,
                supportsNativeFileInput: supportsNativeFileInput,
                allowNativePDF: allowNativePDF,
                usesDeveloperRole: usesNativeOpenAIPlatform && OpenAIModelSupport.usesModernResponsesFormat(modelID),
                mediaCapabilities: mediaCapabilities
            ),
            "stream": streaming
        ]

        if usesNativeOpenAIPlatform {
            OpenAIResponsesRequestSupport.applyContextCacheControls(to: &body, controls: controls, modelID: modelID)
        }
        OpenAIResponsesRequestSupport.applySamplingControls(
            to: &body,
            controls: controls,
            supportsSamplingParameters: supportsSamplingParameters
        )
        // Muse Spark documents temperature XOR top_p (dev.meta.ai). When both knobs are
        // set, keep temperature — the same rule MetaAdapter applies on the native host.
        if ModelCapabilityRegistry.isMetaMuseSparkModelID(modelID.lowercased()),
           body["temperature"] != nil {
            body.removeValue(forKey: "top_p")
        }
        if let maxTokens = controls.maxTokens {
            // Router's Anthropic-routed models reject a ceiling that leaves no room for
            // the thinking budget, so raise it to the documented minimum rather than
            // letting the send 400. No-op for every other provider and model.
            if RouterRequestSupport.requiresAnthropicThinkingHeadroom(
                providerType: providerConfig.type,
                modelID: modelID,
                reasoningEnabled: reasoningEnabled
            ) {
                body["max_output_tokens"] = max(
                    maxTokens,
                    RouterRequestSupport.minimumMaxOutputTokensWithReasoning
                )
            } else {
                body["max_output_tokens"] = maxTokens
            }
        }
        if providerConfig.type != .ompPass,
           let serviceTier = resolvedOpenAIServiceTier(from: controls, modelID: modelID, providerType: providerConfig.type) {
            body["service_tier"] = serviceTier
        }
        OpenAIResponsesRequestSupport.applyReasoningConfig(
            to: &body,
            controls: controls,
            providerType: providerConfig.type,
            modelID: modelID,
            reasoningEnabled: reasoningEnabled,
            reasoningEffort: reasoningEffort,
            // Gateways that publish a per-model effort band and enforce it (Router)
            // record it on the model at fetch time. Prefer it over the static
            // allowlists, which cannot know a model newer than this build.
            declaredEfforts: declaredReasoningEfforts(for: modelID)
        )

        let functionTools = tools.isEmpty ? [] : (translateTools(tools) as? [[String: Any]] ?? [])
        let toolObjects = OpenAIResponsesRequestSupport.toolObjects(
            controls: controls,
            functionTools: functionTools,
            supportsWebSearch: supportsWebSearch(modelID),
            codeExecutionEnabled: codeExecutionEnabled,
            videoReadEnabled: mediaCapabilities.contains(.videoInput) && OpenAIResponsesInputSupport.containsUserVideo(messages)
        )
        if !toolObjects.isEmpty {
            body["tools"] = toolObjects
        }

        OpenAIResponsesRequestSupport.applyProviderSpecificOverrides(
            to: &body,
            controls: controls,
            providerType: providerConfig.type,
            supportsSamplingParameters: supportsSamplingParameters
        )
        if providerConfig.type == .ompPass {
            OMPPassRequestSupport.stripBodySpeed(from: &body)
        }
        OpenAIResponsesRequestSupport.applyRequiredIncludeFields(
            to: &body,
            webSearchEnabled: webSearchEnabled,
            codeExecutionEnabled: codeExecutionEnabled
        )

        var endpointBaseURL = baseURL
        let additionalHeaders: [String: String]
        switch providerConfig.type {
        case .opencodeGo:
            endpointBaseURL = OpenCodeGoAdapter.inferenceBaseURL(for: modelID, defaultBaseURL: baseURL)
            additionalHeaders = OpenCodeGoAdapter.outboundHeaders()
        case .ompPass:
            additionalHeaders = OMPPassAdapter.outboundHeaders(
                for: modelID,
                providerConfig: providerConfig,
                controls: controls
            )
        default:
            additionalHeaders = [:]
        }

        return try makeAuthorizedJSONRequest(
            url: validatedURL("\(endpointBaseURL)/responses"),
            apiKey: apiKey,
            body: body,
            accept: nil,
            additionalHeaders: additionalHeaders,
            includeUserAgent: false
        )
    }

    /// True only when this adapter is driving the real OpenAI platform. `OpenAIAdapter` is
    /// also used as a delegate for gateways that expose the Responses API on their own host
    /// (OpenCode Go's `/zen/go/v1/responses`), where OpenAI-platform-only wire fields are
    /// rejected as unknown input.
    /// The effort band recorded for this model — from a live catalog fetch or
    /// the bundled catalog record. Nil when the band is only known statically.
    func declaredReasoningEfforts(for modelID: String) -> [ReasoningEffort]? {
        OpenAICompatibleReasoningSupport.declaredReasoningEfforts(
            providerConfig: providerConfig,
            modelID: modelID
        )
    }

    var usesNativeOpenAIPlatform: Bool {
        providerConfig.type == .openai || providerConfig.type == .openaiWebSocket
    }

    func supportsNativePDF(_ modelID: String) -> Bool {
        JinModelSupport.supportsNativePDF(providerType: providerConfig.type, modelID: modelID)
    }

    func supportsCodeExecution(_ modelID: String) -> Bool {
        ModelCapabilityRegistry.supportsCodeExecution(for: providerConfig.type, modelID: modelID)
    }

    func supportsWebSearch(_ modelID: String) -> Bool {
        modelSupportsWebSearch(providerConfig: providerConfig, modelID: modelID)
    }

    func shouldRouteToChatCompletionsForAudio(messages: [Message], modelID: String) -> Bool {
        guard isOpenAIAudioInputModelID(modelID.lowercased()) else {
            return false
        }

        for message in messages where message.role != .tool {
            if message.content.contains(where: { part in
                if case .audio = part { return true }
                return false
            }) {
                return true
            }
        }

        return false
    }
}
