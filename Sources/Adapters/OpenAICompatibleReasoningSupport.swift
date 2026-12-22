import Foundation

/// Shared reasoning logic for OpenAI-compatible adapters (OpenAICompatible, OpenRouter).
///
/// These adapters support multiple request shapes (OpenAI Responses, OpenAI Compatible,
/// Anthropic, Gemini) and need identical reasoning application logic.
enum OpenAICompatibleReasoningSupport {

    /// Applies reasoning controls to the request body.
    /// Returns true when temperature/top_p should be omitted for compatibility.
    static func applyReasoning(
        to body: inout [String: Any],
        controls: GenerationControls,
        providerConfig: ProviderConfig,
        modelID: String,
        requestShape: ModelRequestShape
    ) -> Bool {
        guard modelSupportsReasoning(providerConfig: providerConfig, modelID: modelID) else {
            return false
        }
        guard let reasoning = controls.reasoning else { return false }

        switch requestShape {
        case .openAIResponses, .openAICompatible:
            return applyOpenAIReasoning(
                to: &body,
                reasoning: reasoning,
                providerConfig: providerConfig,
                modelID: modelID,
                requestShape: requestShape
            )

        case .anthropic:
            return applyAnthropicReasoning(to: &body, reasoning: reasoning, modelID: modelID)

        case .gemini:
            applyGeminiReasoning(
                to: &body,
                reasoning: reasoning,
                providerConfig: providerConfig,
                modelID: modelID
            )
            return false
        }
    }

    // MARK: - OpenAI-Style Reasoning

    private static func applyOpenAIReasoning(
        to body: inout [String: Any],
        reasoning: ReasoningControls,
        providerConfig: ProviderConfig,
        modelID: String,
        requestShape: ModelRequestShape
    ) -> Bool {
        if isMistralReasoningEffortModel(providerConfig: providerConfig, modelID: modelID) {
            applyMistralReasoningEffort(
                to: &body,
                reasoning: reasoning,
                providerConfig: providerConfig,
                modelID: modelID
            )
            return false
        }

        if isGroqGPTOSSReasoningModel(providerConfig: providerConfig, modelID: modelID) {
            applyGroqGPTOSSReasoning(
                to: &body,
                reasoning: reasoning,
                providerConfig: providerConfig,
                modelID: modelID
            )
            return false
        }

        if isGroqQwenReasoningModel(providerConfig: providerConfig, modelID: modelID) {
            applyGroqQwenReasoning(
                to: &body,
                reasoning: reasoning,
                providerConfig: providerConfig,
                modelID: modelID
            )
            return false
        }

        if isGroqMuseSparkOpenReasoningModel(providerConfig: providerConfig, modelID: modelID) {
            applyGroqMuseSparkOpenReasoning(to: &body, reasoning: reasoning)
            return false
        }

        // Vercel and DeepInfra document `reasoning.enabled` for models that only have an on/off control.
        if [.vercelAIGateway, .deepinfra].contains(providerConfig.type),
           modelUsesToggleOnlyReasoning(providerConfig: providerConfig, modelID: modelID) {
            body["reasoning"] = ["enabled": reasoning.enabled && reasoning.effort != .some(.none)]
            return false
        }

        if providerConfig.type == .deepinfra, modelID.lowercased() == "thinkingmachines/inkling-2-small" {
            // Omission preserves the provider's default depth when thinking is enabled.
            if !reasoning.enabled {
                body["reasoning_effort"] = "none"
            } else if let effort = reasoning.effort {
                body["reasoning_effort"] = mapReasoningEffort(effort, providerConfig: providerConfig, modelID: modelID)
            }
            return false
        }

        if isCloudflareKimiK26Model(providerConfig: providerConfig, modelID: modelID) {
            let isDisabled = reasoning.enabled == false || (reasoning.effort ?? ReasoningEffort.none) == .none
            mergeChatTemplateKwargs(
                into: &body,
                additional: ["thinking": !isDisabled]
            )

            if isDisabled {
                body.removeValue(forKey: "reasoning")
                body.removeValue(forKey: "reasoning_effort")
                return false
            }

            let effort = reasoning.effort ?? .medium
            body.removeValue(forKey: "reasoning")
            body["reasoning_effort"] = mapReasoningEffort(
                effort,
                providerConfig: providerConfig,
                modelID: modelID
            )
            return false
        }

        if usesCloudflareFlatReasoningEffort(providerConfig: providerConfig, modelID: modelID) {
            applyCloudflareFlatReasoningEffort(
                to: &body,
                reasoning: reasoning,
                providerConfig: providerConfig,
                modelID: modelID
            )
            return false
        }

        if providerConfig.type == .zhipuCodingPlan
            || providerConfig.type == .minimax
            || providerConfig.type == .minimaxCodingPlan
            || providerConfig.type == .mimoTokenPlanOpenAI {
            applyZhipuFamilyThinking(
                to: &body,
                reasoning: reasoning,
                providerConfig: providerConfig,
                modelID: modelID
            )
            return false
        }

        if reasoning.enabled == false || (reasoning.effort ?? ReasoningEffort.none) == ReasoningEffort.none {
            let declaredEfforts = declaredReasoningEfforts(providerConfig: providerConfig, modelID: modelID)
            // Always-on models reject effort "none"; fall back to the lowest
            // supported effort instead of disabling, same as the OpenRouter path.
            if !ModelSettingsResolver.defaultReasoningCanDisable(
                for: providerConfig.type,
                modelID: modelID,
                declaredEfforts: declaredEfforts
            ) {
                let fallback = ModelCapabilityRegistry.supportedReasoningEfforts(
                    for: providerConfig.type,
                    modelID: modelID,
                    declaredEfforts: declaredEfforts
                ).first ?? .low
                body["reasoning"] = [
                    "effort": mapReasoningEffort(fallback, providerConfig: providerConfig, modelID: modelID)
                ]
                return false
            }
            body["reasoning"] = ["effort": "none"]
            return false
        }

        let effort = reasoning.effort ?? .medium
        body["reasoning"] = [
            "effort": mapReasoningEffort(effort, providerConfig: providerConfig, modelID: modelID)
        ]
        return requestShape == .openAIResponses
    }

    static func finalizeOpenAICompatibleReasoningBody(
        _ body: inout [String: Any],
        controls: GenerationControls,
        providerConfig: ProviderConfig,
        modelID: String
    ) {
        if providerConfig.type == .cloudflareAIGateway,
           cloudflareOpenAIChatModelIDs.contains(modelID.lowercased()) {
            // /compat forwards OpenAI Chat Completions fields, including a flat effort.
            for key in ["temperature", "top_p", "reasoning", "reasoning_effort"] {
                body.removeValue(forKey: key)
            }
            if let limit = body.removeValue(forKey: "max_tokens") {
                body["max_completion_tokens"] = limit
            }
            if let reasoning = controls.reasoning {
                applyCloudflareFlatReasoningEffort(
                    to: &body,
                    reasoning: reasoning,
                    providerConfig: providerConfig,
                    modelID: modelID
                )
            }
            return
        }

        if isMistralReasoningEffortModel(providerConfig: providerConfig, modelID: modelID) {
            body.removeValue(forKey: "reasoning")
            guard let reasoning = controls.reasoning else {
                body.removeValue(forKey: "reasoning_effort")
                return
            }

            applyMistralReasoningEffort(
                to: &body,
                reasoning: reasoning,
                providerConfig: providerConfig,
                modelID: modelID
            )
            return
        }

        if isGroqGPTOSSReasoningModel(providerConfig: providerConfig, modelID: modelID) {
            body.removeValue(forKey: "reasoning")
            guard let reasoning = controls.reasoning else { return }
            applyGroqGPTOSSReasoning(
                to: &body,
                reasoning: reasoning,
                providerConfig: providerConfig,
                modelID: modelID
            )
            return
        }

        if isGroqQwenReasoningModel(providerConfig: providerConfig, modelID: modelID) {
            body.removeValue(forKey: "reasoning")
            guard let reasoning = controls.reasoning else {
                body.removeValue(forKey: "reasoning_effort")
                return
            }
            applyGroqQwenReasoning(
                to: &body,
                reasoning: reasoning,
                providerConfig: providerConfig,
                modelID: modelID
            )
            return
        }

        if isGroqMuseSparkOpenReasoningModel(providerConfig: providerConfig, modelID: modelID) {
            body.removeValue(forKey: "reasoning")
            guard let reasoning = controls.reasoning else {
                body.removeValue(forKey: "reasoning_effort")
                return
            }
            applyGroqMuseSparkOpenReasoning(to: &body, reasoning: reasoning)
            return
        }

        if usesCloudflareFlatReasoningEffort(providerConfig: providerConfig, modelID: modelID) {
            body.removeValue(forKey: "reasoning")
            guard let reasoning = controls.reasoning else {
                body.removeValue(forKey: "reasoning_effort")
                return
            }
            applyCloudflareFlatReasoningEffort(
                to: &body,
                reasoning: reasoning,
                providerConfig: providerConfig,
                modelID: modelID
            )
        }
    }

    static func isMistralReasoningEffortModel(providerConfig: ProviderConfig, modelID: String) -> Bool {
        guard providerConfig.type == .mistral else { return false }
        return mistralReasoningEffortModelIDs.contains(modelID.lowercased())
    }

    private static let mistralReasoningEffortModelIDs: Set<String> = [
        "mistral-medium-3.5",
        "mistral-small-4-0-26-03",
        "magistral-medium-1-2-25-09",
        // mistral-large-4/-4-0 (Oct 2026 preview): always-on low/medium/high (default high).
        "mistral-large-4",
        "mistral-large-4-0",
        // mistral-5-flash / mistral-5-nano (Dec 2026 preview): always-on low/high/max (default high).
        "mistral-5-flash",
        "mistral-5-0-flash",
        "mistral-5-nano",
        "mistral-5-0-nano",
    ]

    private static let groqGPTOSSReasoningModelIDs: Set<String> = [
        "openai/gpt-oss-120b",
        "openai/gpt-oss-20b",
    ]

    private static let groqQwen38ReasoningModelIDs: Set<String> = [
        "qwen/qwen3.8-27b",
    ]

    private static let groqQwen36ReasoningModelIDs: Set<String> = [
        "qwen/qwen3.6-27b",
    ]

    private static let groqMuseSparkOpenReasoningModelIDs: Set<String> = [
        "meta-models/muse-spark-open",
    ]

    private static func applyMistralReasoningEffort(
        to body: inout [String: Any],
        reasoning: ReasoningControls,
        providerConfig: ProviderConfig,
        modelID: String
    ) {
        body.removeValue(forKey: "reasoning")
        let lower = modelID.lowercased()
        if lower == "mistral-5-flash"
            || lower == "mistral-5-0-flash"
            || lower == "mistral-5-nano"
            || lower == "mistral-5-0-nano"
            || lower == "mistral-large-4"
            || lower == "mistral-large-4-0" {
            let requested: ReasoningEffort = (reasoning.enabled && reasoning.effort != .some(.none))
                ? (reasoning.effort ?? .high)
                : .low
            body["reasoning_effort"] = mapReasoningEffort(
                requested,
                providerConfig: providerConfig,
                modelID: modelID
            )
            return
        }
        let isDisabled = reasoning.enabled == false || (reasoning.effort ?? ReasoningEffort.none) == .none
        body["reasoning_effort"] = isDisabled ? "none" : "high"
    }

    private static func isGroqGPTOSSReasoningModel(providerConfig: ProviderConfig, modelID: String) -> Bool {
        providerConfig.type == .groq
            && groqGPTOSSReasoningModelIDs.contains(modelID.lowercased())
    }

    private static func applyGroqGPTOSSReasoning(
        to body: inout [String: Any],
        reasoning: ReasoningControls,
        providerConfig: ProviderConfig,
        modelID: String
    ) {
        body.removeValue(forKey: "reasoning")
        let isDisabled = reasoning.enabled == false || (reasoning.effort ?? ReasoningEffort.none) == .none
        body["include_reasoning"] = !isDisabled
        guard !isDisabled else {
            body.removeValue(forKey: "reasoning_effort")
            return
        }

        body["reasoning_effort"] = mapReasoningEffort(
            reasoning.effort ?? .medium,
            providerConfig: providerConfig,
            modelID: modelID
        )
    }

    private static func isGroqQwenReasoningModel(providerConfig: ProviderConfig, modelID: String) -> Bool {
        guard providerConfig.type == .groq else { return false }
        let lower = modelID.lowercased()
        return groqQwen38ReasoningModelIDs.contains(lower)
            || groqQwen36ReasoningModelIDs.contains(lower)
    }

    private static func isGroqMuseSparkOpenReasoningModel(providerConfig: ProviderConfig, modelID: String) -> Bool {
        guard providerConfig.type == .groq else { return false }
        return groqMuseSparkOpenReasoningModelIDs.contains(modelID.lowercased())
    }

    /// Groq Chat Completions `reasoning_effort` for `meta-models/muse-spark-open`
    /// (`console.groq.com/docs/reasoning`): `low|medium|high|xhigh` (default `xhigh`);
    /// always reasons, so `none` / disabled degrades to `"low"`.
    private static func applyGroqMuseSparkOpenReasoning(
        to body: inout [String: Any],
        reasoning: ReasoningControls
    ) {
        body.removeValue(forKey: "reasoning")
        body.removeValue(forKey: "include_reasoning")
        if reasoning.enabled == false || reasoning.effort == ReasoningEffort.none {
            body["reasoning_effort"] = "low"
            return
        }
        switch reasoning.effort ?? .xhigh {
        case .none, .minimal, .low:
            body["reasoning_effort"] = "low"
        case .medium:
            body["reasoning_effort"] = "medium"
        case .high:
            body["reasoning_effort"] = "high"
        case .xhigh, .max:
            body["reasoning_effort"] = "xhigh"
        }
    }

    /// Groq Chat Completions `reasoning_effort` for Qwen3 (console.groq.com/docs/models).
    /// 3.6: `none` off, omit/`default` on. 3.8: none/low/medium/high (high = native xhigh).
    private static func applyGroqQwenReasoning(
        to body: inout [String: Any],
        reasoning: ReasoningControls,
        providerConfig: ProviderConfig,
        modelID: String
    ) {
        body.removeValue(forKey: "reasoning")
        body.removeValue(forKey: "include_reasoning")
        let lower = modelID.lowercased()
        let isExplicitlyOff = reasoning.enabled == false || reasoning.effort == ReasoningEffort.none

        if groqQwen36ReasoningModelIDs.contains(lower) {
            if isExplicitlyOff {
                body["reasoning_effort"] = "none"
            } else {
                body.removeValue(forKey: "reasoning_effort")
            }
            return
        }

        if isExplicitlyOff {
            body["reasoning_effort"] = "none"
            return
        }

        let effort = reasoning.effort ?? .none
        switch effort {
        case .low, .medium, .high:
            body["reasoning_effort"] = effort.rawValue
        case .xhigh, .max:
            body["reasoning_effort"] = "high"
        case .none, .minimal:
            body["reasoning_effort"] = "none"
        }
    }

    // MARK: - Anthropic-Style Reasoning

    private static func applyAnthropicReasoning(
        to body: inout [String: Any],
        reasoning: ReasoningControls,
        modelID: String
    ) -> Bool {
        guard reasoning.enabled else { return false }

        // Sonnet 5 / Fable / Opus 5 adaptive thinking rejects `budget_tokens`.
        // Mid-conversation switches leave the previous model's budget on `reasoning`.
        if AnthropicModelLimits.supportsAdaptiveThinking(for: modelID) {
            body["thinking"] = AnthropicThinkingConfigSupport.normalizedThinkingConfiguration(
                ["type": "adaptive"],
                reasoning: reasoning,
                modelID: modelID
            )
            if let effort = reasoning.effort, effort != .none {
                mergeOutputConfig(
                    into: &body,
                    additional: ["effort": mapAnthropicEffort(effort)]
                )
            }
            return true
        }

        if let budget = reasoning.budgetTokens {
            body["thinking"] = [
                "type": "enabled",
                "budget_tokens": budget
            ]
        } else {
            body["thinking"] = ["type": "adaptive"]
            if let effort = reasoning.effort {
                mergeOutputConfig(
                    into: &body,
                    additional: ["effort": mapAnthropicEffort(effort)]
                )
            }
        }

        return true
    }

    // MARK: - Gemini-Style Reasoning

    private static func applyGeminiReasoning(
        to body: inout [String: Any],
        reasoning: ReasoningControls,
        providerConfig: ProviderConfig,
        modelID: String
    ) {
        var thinkingConfig: [String: Any] = [:]
        if reasoning.enabled {
            thinkingConfig["includeThoughts"] = true
            if let effort = reasoning.effort {
                thinkingConfig["thinkingLevel"] = GeminiModelConstants.mapEffortToThinkingLevel(
                    effort,
                    for: providerConfig.type,
                    modelID: modelID
                )
            } else if let budget = reasoning.budgetTokens {
                thinkingConfig["thinkingBudget"] = budget
            }
        } else {
            thinkingConfig["thinkingLevel"] = GeminiModelConstants.defaultThinkingLevelWhenOff(
                for: providerConfig.type,
                modelID: modelID
            )
        }

        if !thinkingConfig.isEmpty {
            var generationConfig = body["generationConfig"] as? [String: Any] ?? [:]
            generationConfig["thinkingConfig"] = thinkingConfig
            body["generationConfig"] = generationConfig
        }
    }

    // MARK: - Zhipu / MiniMax / MiMo thinking

    /// Zhipu Coding Plan, MiniMax, and MiMo Token Plan share the `thinking.type`
    /// enabled/disabled envelope. GLM-5.3 additionally requires `reasoning_effort`
    /// and rejects `thinking.type: disabled` (z.ai/blog/glm-5.3). GLM-5.2 takes
    /// `reasoning_effort` high/max when thinking is on (docs.z.ai/devpack/latest-model).
    private static func applyZhipuFamilyThinking(
        to body: inout [String: Any],
        reasoning: ReasoningControls,
        providerConfig: ProviderConfig,
        modelID: String
    ) {
        let lowerModelID = modelID.lowercased()

        if ModelCapabilityRegistry.isMiniMaxAlwaysThinkingEffortModel(for: providerConfig.type, modelID: modelID) {
            // MiniMax-M3.1-Flash-Preview always thinks: `thinking: {type: "disabled"}` and
            // `reasoning_effort: "none"` both return HTTP 400, and `adaptive` is the only
            // `thinking.type` it accepts. Depth is tuned with `reasoning_effort` instead
            // (platform.minimax.io text-chat-openai OpenAPI, 2026-09-29).
            body["thinking"] = ["type": "adaptive"]
            body["reasoning_effort"] = miniMaxAlwaysThinkingEffortWireValue(from: reasoning)
            return
        }

        let isGLM53 = isZhipuGLM53ModelID(lowerModelID)
        let isDisabled = !isGLM53 && (!reasoning.enabled || reasoning.effort == ReasoningEffort.none)

        body["thinking"] = [
            "type": isDisabled ? "disabled" : "enabled"
        ]

        guard providerConfig.type == .zhipuCodingPlan, !isDisabled else { return }

        if isGLM53 {
            let effort = glm53ReasoningEffortWireValue(from: reasoning)
            body["reasoning_effort"] = effort
            return
        }

        if isZhipuGLM52ModelID(lowerModelID) {
            let effort = reasoning.effort ?? .high
            body["reasoning_effort"] = (effort == .max || effort == .xhigh) ? "max" : "high"
        }
    }

    /// Raw `providerSpecific` keys that would break MiniMax-M3.1-Flash-Preview's documented
    /// always-thinking constraints: `thinking.type` other than `adaptive` and effort `none`
    /// both return HTTP 400, and `reasoning_split: false` is unsupported. `applyReasoning`
    /// already emits the valid values, and raw overrides are copied over the body afterwards,
    /// so a stale one — e.g. left over from MiniMax-M3's toggle after a model switch inside the
    /// same conversation — must not overwrite them. Reserved for this exact model only (M3 and
    /// the M2.x line keep honoring raw overrides), the same way Mistral reserves its reasoning keys.
    static func isReservedMiniMaxAlwaysThinkingOverride(
        key: String,
        value: Any,
        providerConfig: ProviderConfig,
        modelID: String
    ) -> Bool {
        guard ModelCapabilityRegistry.isMiniMaxAlwaysThinkingEffortModel(for: providerConfig.type, modelID: modelID) else {
            return false
        }

        switch key {
        case "thinking", "reasoning_effort":
            return true
        case "reasoning_split":
            return (value as? Bool) == false
        default:
            return false
        }
    }

    /// Published band is low/medium/high/xhigh/max (default max). An Off control cannot be
    /// honored, so it degrades to the lowest rung rather than emitting a rejected `none`.
    private static func miniMaxAlwaysThinkingEffortWireValue(from reasoning: ReasoningControls) -> String {
        if !reasoning.enabled {
            return "low"
        }
        switch reasoning.effort ?? .max {
        case .none, .minimal, .low:
            return "low"
        case .medium:
            return "medium"
        case .high:
            return "high"
        case .xhigh:
            return "xhigh"
        case .max:
            return "max"
        }
    }

    private static func isZhipuGLM53ModelID(_ lowerModelID: String) -> Bool {
        switch lowerModelID {
        case "glm-5.4", "glm-5.3", "glm-5.3[1m]", "glm-5.3-flash":
            return true
        default:
            return false
        }
    }

    private static func isZhipuGLM52ModelID(_ lowerModelID: String) -> Bool {
        switch lowerModelID {
        case "glm-5.2", "glm-5.2[1m]":
            return true
        default:
            return false
        }
    }

    /// Official GLM-5.3 band is low/high/max. Disabled thinking is no longer
    /// accepted and must be sent as `low` (z.ai/blog/glm-5.3).
    private static func glm53ReasoningEffortWireValue(from reasoning: ReasoningControls) -> String {
        if !reasoning.enabled || reasoning.effort == ReasoningEffort.none {
            return "low"
        }
        switch reasoning.effort ?? .max {
        case .none, .minimal, .low:
            return "low"
        case .medium, .high:
            return "high"
        case .xhigh, .max:
            return "max"
        }
    }

    // MARK: - Effort Mapping

    /// The effort band the provider itself published for this model
    /// (`ModelReasoningConfig.supportedEfforts` on the configured model or the
    /// bundled catalog record), if any. Declared bands are live truth — they win
    /// over the static registry sets, which cannot know a model newer than this
    /// build. Nil for models whose band is only known statically.
    static func declaredReasoningEfforts(providerConfig: ProviderConfig, modelID: String) -> [ReasoningEffort]? {
        if let model = findConfiguredModel(in: providerConfig, for: modelID),
           let efforts = ModelSettingsResolver.resolve(
               model: model,
               providerType: providerConfig.type
           ).reasoningConfig?.supportedEfforts,
           !efforts.isEmpty {
            return efforts
        }

        let catalogEfforts = ModelCatalog.entry(for: modelID, provider: providerConfig.type)?
            .reasoningConfig?.supportedEfforts
        return catalogEfforts?.isEmpty == false ? catalogEfforts : nil
    }

    static func mapReasoningEffort(
        _ effort: ReasoningEffort,
        providerConfig: ProviderConfig,
        modelID: String
    ) -> String {
        let declaredEfforts = declaredReasoningEfforts(providerConfig: providerConfig, modelID: modelID)
        let normalized = ModelCapabilityRegistry.normalizedReasoningEffort(
            effort,
            for: providerConfig.type,
            modelID: modelID,
            declaredEfforts: declaredEfforts
        )

        switch normalized {
        case .none:
            return "none"
        case .minimal:
            // "minimal" is a real wire value for models whose band pins it (e.g.
            // google/gemini-3.1-flash-lite-image on OpenRouter, band minimal/high).
            // Normalization already clamps .minimal away for every other model on
            // this path, so the fold to "low" only remains as a defensive tail.
            return ModelCapabilityRegistry.supportedReasoningEfforts(
                for: providerConfig.type,
                modelID: modelID,
                declaredEfforts: declaredEfforts
            ).contains(.minimal) ? "minimal" : "low"
        case .low:
            return "low"
        case .medium:
            return "medium"
        case .high:
            return "high"
        case .xhigh:
            return "xhigh"
        case .max:
            // `max` is a real API value starting with GPT-5.6 (and for OpenRouter
            // models whose band includes it, e.g. sakana/fugu-ultra); older models
            // reject it and stay clamped to xhigh. A provider-declared band that
            // contains `max` is the published wire value, so it passes through.
            return declaredEfforts?.contains(.max) == true
                || ModelCapabilityRegistry.supportsOpenAIStyleMaxEffort(
                    for: providerConfig.type,
                    modelID: modelID
                )
                ? "max"
                : "xhigh"
        }
    }

    private static func mapAnthropicEffort(_ effort: ReasoningEffort) -> String {
        switch effort {
        case .none, .minimal, .low:
            return "low"
        case .medium:
            return "medium"
        case .high:
            return "high"
        case .xhigh:
            return "xhigh"
        case .max:
            return "max"
        }
    }

    private static func mergeOutputConfig(into body: inout [String: Any], additional: [String: Any]) {
        let existing = (body["output_config"] as? [String: Any]) ?? [:]
        body["output_config"] = existing.merging(additional) { _, new in new }
    }

    static func isCloudflareKimiK26Model(providerConfig: ProviderConfig, modelID: String) -> Bool {
        providerConfig.type == .cloudflareAIGateway
            && modelID.lowercased() == "@cf/moonshotai/kimi-k2.6"
    }

    /// Cloudflare models whose Chat Completions schema takes a top-level `reasoning_effort`
    /// rather than `reasoning: {effort: ...}` (developers.cloudflare.com/ai/models and
    /// /workers-ai/models, 2026-12-22). Google's own compatible endpoint, which serves the
    /// `google-ai-studio/` and `google-vertex-ai/` paths, documents the same field.
    private static let cloudflareFlatReasoningEffortModelIDs: Set<String> = [
        "@cf/deepseek-ai/deepseek-v4.1-flash-1017",
        "@cf/deepseek-ai/deepseek-v4.1-flash-1214",
        "deepseek-ai/deepseek-v4.1-flash-1017",
        "fireworks/ember-1",
        "particle/particle-1",
        "google/gemini-helium",
        "google-ai-studio/gemini-helium",
        "google-vertex-ai/google/gemini-helium",
        "google/gemini-4-neon",
        "google-ai-studio/gemini-4-neon",
        "google-vertex-ai/google/gemini-4-neon",
        "google/gemini-4-hydrogen",
        "google-ai-studio/gemini-4-hydrogen",
        "google-vertex-ai/google/gemini-4-hydrogen",
        "google/gemini-4-argon",
        "google-ai-studio/gemini-4-argon",
        "google-vertex-ai/google/gemini-4-argon",
        "google/gemini-4-carbon",
        "google-ai-studio/gemini-4-carbon",
        "google-vertex-ai/google/gemini-4-carbon",
        "moonshotai/kimi-k3.1-pro",
        "moonshotai/kimi-k3.1-pro-highspeed",
        "z-ai/glm-5.3-flash",
    ]

    /// Cloudflare forwards these to OpenAI's Chat Completions endpoint, which also rejects
    /// sampling parameters and expects `max_completion_tokens`.
    private static let cloudflareOpenAIChatModelIDs: Set<String> = [
        "openai/gpt-6.3-astra",
        "openai/gpt-6.2-astra",
        "openai/gpt-6.2-sol",
        "openai/gpt-6.1-terra",
        "openai/gpt-6-astra",
    ]

    private static func usesCloudflareFlatReasoningEffort(providerConfig: ProviderConfig, modelID: String) -> Bool {
        providerConfig.type == .cloudflareAIGateway
            && cloudflareFlatReasoningEffortModelIDs.contains(modelID.lowercased())
    }

    /// Off sends the lowest level in the model's band, which is `none` where the model has it.
    private static func applyCloudflareFlatReasoningEffort(
        to body: inout [String: Any],
        reasoning: ReasoningControls,
        providerConfig: ProviderConfig,
        modelID: String
    ) {
        body.removeValue(forKey: "reasoning")
        let effort: ReasoningEffort
        if reasoning.enabled, reasoning.effort != .some(.none) {
            let defaultEffort = ModelCatalog.entry(for: modelID, provider: providerConfig.type)?
                .reasoningConfig?.defaultEffort
            effort = reasoning.effort ?? defaultEffort ?? .medium
        } else {
            effort = ModelCapabilityRegistry.supportedReasoningEfforts(
                for: providerConfig.type,
                modelID: modelID,
                declaredEfforts: declaredReasoningEfforts(providerConfig: providerConfig, modelID: modelID)
            ).first ?? .low
        }
        body["reasoning_effort"] = mapReasoningEffort(
            effort,
            providerConfig: providerConfig,
            modelID: modelID
        )
    }

    static func mergeChatTemplateKwargs(into body: inout [String: Any], additional: [String: Any]) {
        let existing = (body["chat_template_kwargs"] as? [String: Any]) ?? [:]
        body["chat_template_kwargs"] = existing.merging(additional) { _, new in new }
    }
}
