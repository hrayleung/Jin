import Foundation

extension BasetenAdapter {
    func buildRequest(
        messages: [Message],
        modelID: String,
        controls: GenerationControls,
        tools: [ToolDefinition],
        streaming: Bool
    ) throws -> URLRequest {
        var body: [String: Any] = [
            "model": modelID,
            "messages": try translateMessages(messages),
            "stream": streaming
        ]

        if streaming {
            body["stream_options"] = ["include_usage": true]
        }

        if let temperature = controls.temperature {
            body["temperature"] = temperature
        }
        if let maxTokens = controls.maxTokens {
            body["max_tokens"] = maxTokens
        }
        if ModelCapabilityRegistry.supportsTopP(for: .baseten, modelID: modelID),
           let topP = controls.topP {
            body["top_p"] = topP
        }

        applyReasoning(to: &body, controls: controls, modelID: modelID)

        if !tools.isEmpty, let functionTools = translateTools(tools) as? [[String: Any]] {
            body["tools"] = functionTools
        }

        for (key, value) in controls.providerSpecific {
            body[key] = value.value
        }

        if !ModelCapabilityRegistry.supportsTopP(for: .baseten, modelID: modelID) {
            body.removeValue(forKey: "top_p")
        }

        return try makeAuthorizedJSONRequest(
            url: validatedURL("\(baseURL)/chat/completions"),
            apiKey: apiKey,
            body: body,
            accept: nil,
            includeUserAgent: false
        )
    }

    /// Applies Baseten Model APIs reasoning controls.
    ///
    /// Official docs (2026-07-29):
    /// - Opt-in families use `chat_template_args: { enable_thinking: true/false }`.
    /// - Effort families use top-level `reasoning_effort` string.
    /// - Inkling only honors `reasoning_effort` (including `"none"` to disable).
    /// - Kimi K3 accepts either control; we send `reasoning_effort` (default max).
    private func applyReasoning(to body: inout [String: Any], controls: GenerationControls, modelID: String) {
        guard modelSupportsReasoning(providerConfig: providerConfig, modelID: modelID) else { return }
        guard let reasoning = controls.reasoning else { return }

        let lower = modelID.lowercased()

        if Self.glm53AlwaysOnEffortModelIDs.contains(lower) {
            // GLM-5.3-Flash: always-on low/high/max. Off / none maps to `low`
            // (docs.z.ai/guides/vlm/glm-5.3-flash rejects disabled thinking).
            let requested = reasoning.enabled == false || reasoning.effort == .some(.none)
                ? .low
                : (reasoning.effort ?? .max)
            let effort = ModelCapabilityRegistry.normalizedReasoningEffort(
                requested,
                for: .baseten,
                modelID: modelID
            )
            body["reasoning_effort"] = mapEffortWireValue(effort == .none ? .low : effort)
            return
        }

        if Self.beamAlwaysOnEffortModelIDs.contains(lower) {
            // reflection/Beam-1.0 (docs.baseten.co/inference/model-apis/reasoning):
            // always-on reasoning with `minimal|low|medium|high|xhigh|max` (default `high`).
            // Off / none maps to `minimal` since reasoning cannot be disabled.
            let requested = reasoning.enabled == false || reasoning.effort == .some(.none)
                ? .minimal
                : (reasoning.effort ?? .high)
            let effort = ModelCapabilityRegistry.normalizedReasoningEffort(
                requested,
                for: .baseten,
                modelID: modelID
            )
            body["reasoning_effort"] = mapEffortWireValue(effort == .none ? .minimal : effort)
            return
        }

        if Self.museSparkOpenAlwaysOnEffortModelIDs.contains(lower) {
            // meta-models/muse-spark-open (docs.baseten.co/inference/model-apis/reasoning):
            // always-on reasoning with `low|medium|high|xhigh` (default `xhigh`).
            // Off / none maps to `low` since reasoning cannot be disabled.
            let requested = reasoning.enabled == false || reasoning.effort == .some(.none)
                ? .low
                : (reasoning.effort ?? .xhigh)
            let effort = ModelCapabilityRegistry.normalizedReasoningEffort(
                requested,
                for: .baseten,
                modelID: modelID
            )
            body["reasoning_effort"] = mapEffortWireValue(effort == .none ? .low : effort)
            return
        }

        if Self.chatTemplateToggleModelIDs.contains(lower) {
            // Toggle models: only `enabled` controls thinking. A nil effort must not
            // be treated as disable (effort defaults to nil on ReasoningControls).
            let thinkingOn = reasoning.enabled != false
            mergeChatTemplateArgs(into: &body, enableThinking: thinkingOn)
            // GLM 5.2 family also supports reasoning_effort none/high/max when thinking is on.
            if Self.glm52EffortModelIDs.contains(lower), thinkingOn {
                let effort = ModelCapabilityRegistry.normalizedReasoningEffort(
                    reasoning.effort ?? .high,
                    for: .baseten,
                    modelID: modelID
                )
                body["reasoning_effort"] = mapEffortWireValue(effort)
            }
            return
        }

        // Effort-controlled families (DeepSeek V4 Pro, Inkling, Kimi K3, GPT-OSS 120B, …)
        let isDisabled = reasoning.enabled == false
            || reasoning.effort == .some(.none)
        if isDisabled {
            body["reasoning_effort"] = "none"
            return
        }

        let defaultEffort = ModelCatalog.entry(for: modelID, provider: .baseten)?
            .reasoningConfig?
            .defaultEffort ?? .medium
        let effort = ModelCapabilityRegistry.normalizedReasoningEffort(
            reasoning.effort ?? defaultEffort,
            for: .baseten,
            modelID: modelID
        )
        body["reasoning_effort"] = mapEffortWireValue(effort)
    }

    private func mapEffortWireValue(_ effort: ReasoningEffort) -> String {
        // ReasoningEffort raw values are the lowercase API labels (none…max).
        effort.rawValue
    }

    private func mergeChatTemplateArgs(into body: inout [String: Any], enableThinking: Bool) {
        var args = (body["chat_template_args"] as? [String: Any]) ?? [:]
        args["enable_thinking"] = enableThinking
        body["chat_template_args"] = args
    }

    private func translateMessages(_ messages: [Message]) throws -> [[String: Any]] {
        try translateMessagesToOpenAIFormat(messages, translateNonToolMessage: translateNonToolMessage)
    }

    private func translateNonToolMessage(_ message: Message) throws -> [String: Any] {
        let split = splitContentParts(message.content, includeImages: true, includeAudio: true)

        var dict: [String: Any] = [
            "role": message.role.rawValue
        ]

        switch message.role {
        case .system:
            dict["content"] = split.visible

        case .user:
            if split.hasRichUserContent {
                dict["content"] = try translateUserContentPartsToOpenAIFormat(message.content)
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

    /// Models that enable thinking only via `chat_template_args.enable_thinking`.
    /// Note: `nvidia/NVIDIA-Nemotron-3.5-Super-VL-120B-A12B` must NOT be added here —
    /// docs.baseten.co/inference/model-apis/reasoning documents that setting only
    /// `chat_template_args.enable_thinking: true` returns HTTP 400; use `reasoning_effort`.
    private static let chatTemplateToggleModelIDs: Set<String> = [
        "moonshotai/kimi-k2.6",
        "moonshotai/kimi-k2.7-code",
        "zai-org/glm-4.7",
        "zai-org/glm-5.2",
        "zai-org/glm-5.2-fast",
        "nvidia/nvidia-nemotron-3-ultra-550b-a55b",
    ]

    /// GLM 5.2 family also accepts top-level `reasoning_effort` (none/high/max).
    private static let glm52EffortModelIDs: Set<String> = [
        "zai-org/glm-5.2",
        "zai-org/glm-5.2-fast",
    ]

    /// GLM-5.3-Flash / GLM-5.4: always-on `reasoning_effort` low/high/max.
    private static let glm53AlwaysOnEffortModelIDs: Set<String> = [
        "zai-org/glm-5.3-flash",
        "zai-org/glm-5.4",
    ]

    /// reflection/Beam-1.0: always-on `reasoning_effort` minimal/low/medium/high/xhigh/max (default high).
    private static let beamAlwaysOnEffortModelIDs: Set<String> = [
        "reflection/beam-1.0",
    ]

    /// meta-models/muse-spark-open: always-on `reasoning_effort` low/medium/high/xhigh (default xhigh).
    private static let museSparkOpenAlwaysOnEffortModelIDs: Set<String> = [
        "meta-models/muse-spark-open",
    ]
}
