import Foundation

struct ResolvedModelSettings {
    let modelType: ModelType
    let capabilities: ModelCapability
    let contextWindow: Int
    let maxOutputTokens: Int?
    let reasoningConfig: ModelReasoningConfig?
    let reasoningCanDisable: Bool
    let supportsWebSearch: Bool
    let requestShape: ModelRequestShape
    let supportsOpenAIStyleReasoningEffort: Bool
    let supportsOpenAIStyleExtremeEffort: Bool
}

enum ModelSettingsResolver {

    static func resolve(model: ModelInfo, providerType: ProviderType?) -> ResolvedModelSettings {
        let overrides = model.overrides
        let lookupID = ModalEndpointSupport.catalogModelID(for: model)
        let catalogEntry = catalogEntry(for: model, providerType: providerType)

        let capabilities = resolvedCapabilities(
            overrides: overrides,
            catalogEntry: catalogEntry,
            fallback: model.capabilities
        )
        let imageDimensionLimits = usesImageDimensionLimits(providerType: providerType, modelID: lookupID)
        let contextWindow = imageDimensionLimits ? 0 : max(
            1,
            resolvedContextWindow(
                overrides: overrides,
                catalogEntry: catalogEntry,
                fallback: model.contextWindow
            )
        )
        let reasoningConfig = resolvedReasoningConfig(
            overrides: overrides,
            catalogEntry: catalogEntry,
            fallback: model.reasoningConfig,
            capabilities: capabilities
        )
        let maxOutputTokens = imageDimensionLimits ? nil : resolvedMaxOutputTokens(
            overrides: overrides,
            catalogEntry: catalogEntry,
            fallback: model.maxOutputTokens
        )
        let modelType = overrides?.modelType ?? inferModelType(capabilities: capabilities, modelID: lookupID)
        let reasoningCanDisable = overrides?.reasoningCanDisable
            ?? defaultReasoningCanDisable(
                for: providerType,
                modelID: lookupID,
                declaredEfforts: reasoningConfig?.supportedEfforts
            )
        let supportsWebSearch = overrides?.webSearchSupported
            ?? ModelCapabilityRegistry.supportsWebSearch(for: providerType, modelID: lookupID)
        let requestShape = ModelCapabilityRegistry.requestShape(for: providerType, modelID: lookupID)
        let supportsOpenAIStyleReasoningEffort = ModelCapabilityRegistry.supportsOpenAIStyleReasoningEffort(
            for: providerType,
            modelID: lookupID
        )
        let supportsOpenAIStyleExtremeEffort = ModelCapabilityRegistry.supportsOpenAIStyleExtremeEffort(
            for: providerType,
            modelID: lookupID
        )

        return ResolvedModelSettings(
            modelType: modelType,
            capabilities: capabilities,
            contextWindow: contextWindow,
            maxOutputTokens: maxOutputTokens,
            reasoningConfig: reasoningConfig,
            reasoningCanDisable: reasoningCanDisable,
            supportsWebSearch: supportsWebSearch,
            requestShape: requestShape,
            supportsOpenAIStyleReasoningEffort: supportsOpenAIStyleReasoningEffort,
            supportsOpenAIStyleExtremeEffort: supportsOpenAIStyleExtremeEffort
        )
    }

    static func usesImageDimensionLimits(providerType: ProviderType?, modelID: String) -> Bool {
        (providerType == .openai || providerType == .openaiWebSocket)
            && OpenAIImageModelSupport.profile(for: modelID)?.family == .gptImage26
    }

    static func inferModelType(capabilities: ModelCapability, modelID _: String) -> ModelType {
        if capabilities.contains(.videoGeneration) {
            return .video
        }
        if capabilities.contains(.imageGeneration) {
            return .image
        }
        if capabilities.contains(.model3DGeneration) {
            return .model3D
        }
        if capabilities.contains(.audioGeneration) {
            return .audio
        }
        return .chat
    }

    static func defaultReasoningCanDisable(
        for providerType: ProviderType?,
        modelID: String,
        declaredEfforts: [ReasoningEffort]? = nil
    ) -> Bool {
        guard let providerType else { return true }
        if providerType == .openai || providerType == .openaiWebSocket {
            return !openAIAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .fireworks {
            return !isFireworksAlwaysOnReasoningModel(modelID)
        }
        if providerType == .together {
            return !isTogetherAlwaysOnReasoningModel(modelID)
        }
        if providerType == .deepinfra {
            return !deepInfraAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .sambanova {
            return !isSambaNovaAlwaysOnReasoningModel(modelID)
        }
        if providerType == .xai {
            return !xaiAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .openrouter {
            return !openRouterAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .vercelAIGateway {
            return !ModelCapabilityRegistry.usesVercelResponses(modelID)
                && !vercelAIGatewayAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .cloudflareAIGateway {
            return !cloudflareAIGatewayAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType.isGoogleFamily,
           ["gemini-4-neon", "gemini-helium", "gemini-helium-cyber-permissive"].contains(modelID.lowercased()) {
            return false
        }
        if providerType == .minimax || providerType == .minimaxCodingPlan {
            // MiniMax-M3.1-Flash-Preview always thinks (`disabled` and effort `none` 400);
            // MiniMax-M3 and the M2.x line keep the default toggle.
            return !ModelCapabilityRegistry.isMiniMaxAlwaysThinkingEffortModel(
                for: providerType,
                modelID: modelID
            )
        }
        if providerType == .opencodeGo {
            return !opencodeGoAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .ompPass {
            let lower = modelID.lowercased()
            if ompPassAlwaysOnReasoningModelIDs.contains(lower) {
                return false
            }
            if lower.hasPrefix("anthropic/") {
                let bare = String(lower.dropFirst("anthropic/".count))
                return !anthropicAlwaysOnReasoningModelIDs.contains(bare)
            }
            if let declaredEfforts, !declaredEfforts.isEmpty {
                return declaredEfforts.contains(.none)
            }
            return ModelCapabilityRegistry
                .supportedReasoningEfforts(for: .ompPass, modelID: modelID, declaredEfforts: declaredEfforts)
                .contains(.none)
        }
        if providerType == .zhipuCodingPlan {
            return !zhipuAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .databricks {
            return !DatabricksGateway.usesModelServiceResponses(modelID)
                && !databricksAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .meta {
            // Muse Spark's reasoning cannot be disabled (Meta docs: thinking
            // {type:"disabled"} / reasoning_effort "none" both return HTTP 400).
            return false
        }
        if providerType == .subq {
            // SubQ Savant always reasons before answering (`reasoning_effort: "none"`
            // and `reasoning.enabled: false` return HTTP 400 unsupported_value).
            return false
        }
        if providerType == .kimiForCoding {
            // Turning thinking off gets a 400 (K3.2 Flash, K3.1 Pro) or K2.8 Preview without
            // thinking (the rest), so the adapter always sends it.
            return false
        }
        if providerType == .router {
            // Router publishes an exact effort band per model and rejects anything
            // outside it. A band without `none` means thinking cannot be turned off,
            // so derive the answer instead of maintaining a second always-on list
            // that could drift out of sync with the bands.
            return ModelCapabilityRegistry
                .supportedReasoningEfforts(
                    for: .router,
                    modelID: modelID,
                    declaredEfforts: declaredEfforts
                )
                .contains(ReasoningEffort.none)
        }
        if providerType == .modal {
            // Qwen3.8-2.4T-A95B requires thinking on every turn (HF card + Modal
            // library, 2026-08-12). Kimi K3 / Inkling stay toggleable via `none`.
            return !modalAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .zyphra {
            return !zyphraAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .makora {
            // GPT-OSS 120B on Makora: reasoning always on (omp-makora-provider).
            return !MakoraModelSupport.isAlwaysOnReasoningModel(modelID)
        }
        if providerType == .runinfra {
            return !runinfraAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .baseten {
            return !basetenAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .groq {
            return !groqAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        if providerType == .mistral {
            let lower = modelID.lowercased()
            return !(lower == "mistral-5-flash"
                || lower == "mistral-5-0-flash"
                || lower == "mistral-5-nano"
                || lower == "mistral-5-0-nano"
                || lower == "mistral-large-4"
                || lower == "mistral-large-4-0")
        }
        if providerType == .anthropic || providerType == .claudeManagedAgents {
            return !anthropicAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
        }
        return true
    }

    private static func resolvedCapabilities(
        overrides: ModelOverrides?,
        catalogEntry: ModelCatalogEntry?,
        fallback: ModelCapability
    ) -> ModelCapability {
        overrides?.capabilities ?? catalogEntry?.capabilities ?? fallback
    }

    private static func resolvedContextWindow(
        overrides: ModelOverrides?,
        catalogEntry: ModelCatalogEntry?,
        fallback: Int
    ) -> Int {
        overrides?.contextWindow ?? catalogEntry?.contextWindow ?? fallback
    }

    private static func resolvedMaxOutputTokens(
        overrides: ModelOverrides?,
        catalogEntry: ModelCatalogEntry?,
        fallback: Int?
    ) -> Int? {
        normalizedPositiveInt(overrides?.maxOutputTokens)
            ?? normalizedPositiveInt(catalogEntry?.maxOutputTokens)
            ?? normalizedPositiveInt(fallback)
    }

    private static func resolvedReasoningConfig(
        overrides: ModelOverrides?,
        catalogEntry: ModelCatalogEntry?,
        fallback: ModelReasoningConfig?,
        capabilities: ModelCapability
    ) -> ModelReasoningConfig? {
        guard capabilities.contains(.reasoning) else {
            return nil
        }

        if let override = overrides?.reasoningConfig {
            return override
        }

        if let catalogEntry {
            return catalogEntry.reasoningConfig
        }

        return fallback
    }

    private static func catalogEntry(
        for model: ModelInfo,
        providerType: ProviderType?
    ) -> ModelCatalogEntry? {
        guard let providerType else { return nil }
        return ModelCatalog.entry(
            for: ModalEndpointSupport.catalogModelID(for: model),
            provider: providerType
        )
    }

    private static func normalizedPositiveInt(_ value: Int?) -> Int? {
        guard let value, value > 0 else { return nil }
        return value
    }

    /// OpenAI / OpenAI WebSocket IDs whose reasoning cannot be disabled.
    /// GPT-6 Astra reasoning is always-on (Responses API rejects reasoning.effort: "none"
    /// or disabled reasoning with HTTP 400).
    /// GPT-6.1 Sol (2026-09-29) publishes effort low…max only — no `none`/`minimal`
    /// (developers.openai.com/api/docs/models/gpt-6.1-sol) — so Off is never offered.
    private static let openAIAlwaysOnReasoningModelIDs: Set<String> = [
        "gpt-6.3-astra",
        "gpt-6.3-astra-healthcare",
        "gpt-6.2-astra",
        "gpt-6.2-sol",
        "gpt-6.2-astra-healthcare",
        "gpt-6.2-sol-healthcare",
        "gpt-6-astra",
        "gpt-6-astra-healthcare",
        "gpt-6.1-sol",
        "gpt-6.1-sol-healthcare",
    ]

    /// Exact-ID allowlist for SambaNova models where reasoning cannot be disabled.
    /// Keep this strict to avoid misclassifying unknown models by substring.
    private static let sambaNovaAlwaysOnReasoningModelIDs: Set<String> = [
        "glm-5.3",
        "minimax-m3.1-flash",
        "gpt-oss-120b",
        "deepseek-r1-0528",
        "deepseek-r1-distill-llama-70b",
    ]

    /// Exact-ID allowlist for Together models whose documented controls expose
    /// reasoning effort only, not a true on/off toggle. Inkling behaves the same:
    /// Jin sends `reasoning_effort` but nothing when "off", so thinking would stay
    /// on at the server default anyway (Together docs, verified 2026-07-18).
    private static let togetherAlwaysOnReasoningModelIDs: Set<String> = [
        "openai/gpt-oss-120b",
        "openai/gpt-oss-20b",
        "thinkingmachines/inkling",
        // Inkling 2 Small (Together serverless table, 2026-11-13): same
        // effort-only reasoning surface as Inkling — no off switch.
        "thinkingmachines/inkling-2-small",
        "meta/muse-spark-1.2",
        "qwen/qwen3.8-2.4t-a95b",
        "zai-org/glm-5.3",
        "zai-org/glm-5.3-flash",
        // V4.1-Flash publishes effort-only reasoning options (low/high/max, no
        // toggle) on models.dev `togetherai` — same always-on shape as Inkling.
        "deepseek-ai/deepseek-v4.1-flash",
        "deepseek-ai/deepseek-v4.1-flash-1017",
        "deepseek-ai/deepseek-v4.1-flash-1017-fast",
        "deepseek-ai/deepseek-v4.1-flash-1017-spot",
        "deepseek-ai/deepseek-v4.1-flash-1214",
        "deepseek-ai/deepseek-v4.1-flash-1214-fast",
        "deepseek-ai/deepseek-v4.1-flash-1214-spot",
        // Beam 1.0 501B A23B + Muse Spark Open 816B A42B (2026-10-15):
        // effort-only reasoning options (low..max / low..xhigh, no toggle or `none`).
        "reflection/beam-1.0-501b-a23b",
        "meta-models/muse-spark-open-816b-a42b",
        "minimaxai/minimax-m3.1-flash",
    ]

    /// DeepInfra IDs whose thinking cannot be turned off. Exact-ID only.
    /// Qwen3.8-2.4T-A95B: HF card — thinking is always enabled.
    private static let deepInfraAlwaysOnReasoningModelIDs: Set<String> = [
        "zai-org/glm-5.4",
        "meta-models/muse-glimmer-1.5-30b",
        "qwen/qwen3.8-2.4t-a95b",
        "zai-org/glm-5.3",
        "zai-org/glm-5.3-flash",
        // Opus 5.5 hosted copy (listed 2026-09-23): adaptive thinking is
        // mandatory upstream, and its published band is low…max with no `none`.
        "anthropic/claude-opus-5-5",
        // Sonnet 5.5 hosted copy (listed 2026-09-30): same adaptive-only
        // constraint upstream — `disabled` 400s, no `none` in the band.
        "anthropic/claude-sonnet-5-5",
    ]

    /// Anthropic IDs whose adaptive thinking cannot be turned off. Exact-ID only.
    /// Sonnet 5 model card (platform.claude.com/docs/en/models/sonnet-5/overview):
    /// "Adaptive thinking (always on)" — `{type: "disabled"}` must not be sent.
    /// Fable/Mythos 5 / 5.1 reject disabled the same way.
    private static let anthropicAlwaysOnReasoningModelIDs: Set<String> = [
        "claude-fable-5-2",
        "claude-mythos-5-2",
        // Opus/Sonnet 5.6 (2026-12-21): `disabled`, `between_tools` and `budget_tokens` all 400.
        "claude-opus-5-6",
        "claude-sonnet-5-6",
        // Opus 5.5 (2026-09-22): adaptive thinking cannot be disabled — both
        // `{type:"disabled"}` and `budget_tokens` are rejected, unlike Opus 5.
        "claude-opus-5-5",
        // Sonnet 5.5 (2026-09-28): `{type:"disabled"}` returns 400 (its own what's-new
        // points at `between_tools`), and `budget_tokens` 400s too — same always-on
        // posture as Sonnet 5, so the Off row must not be offered.
        "claude-sonnet-5-5",
        "claude-sonnet-5",
        "claude-fable-5",
        "claude-fable-5-1",
        "claude-mythos-5",
        "claude-mythos-5-1",
    ]

    /// xAI models where reasoning is always-on ("Reasoning cannot be disabled" per
    /// docs.x.ai for grok-4.6 / grok-4.5); only the effort is adjustable.
    private static let xaiAlwaysOnReasoningModelIDs: Set<String> = [
        "grok-4.7",
        "grok-4.6",
        "grok-4.5",
    ]

    /// OpenCode Go models whose upstream reasoning cannot be disabled. Grok 4.6 / 4.5 are
    /// served under their bare upstream slugs there, so they inherit xAI's "Reasoning cannot
    /// be disabled" constraint (docs.x.ai). DeepSeek V4 is the same class of lock for a
    /// different reason: official DeepSeek thinking is on by default and only turns off with
    /// `thinking: {"type": "disabled"}`, but the Go gateway is a strict chat/completions
    /// proxy that rejects that extra field. Omitting `reasoning_effort` therefore leaves
    /// thinking on, so the UI must not offer Off. GLM-5.3 rejects `thinking.type:
    /// disabled` (z.ai/blog/glm-5.3); disable is converted to `low`. Ox Alpha Free
    /// (`ox-alpha-free`) is the same always-on low/high/max band (models.dev
    /// `opencode-go`, 2026-08-22). Muse Spark rejects `reasoning.effort: "none"` with
    /// HTTP 400 (Meta docs); omit the field instead and lock the Off toggle. Other
    /// GLM / Kimi / MiMo stay on the provider-wide omit-to-disable convention.
    private static let opencodeGoAlwaysOnReasoningModelIDs: Set<String> = [
        "omen-alpha",
        "grok-4.7",
        "grok-4.6",
        "grok-4.5",
        "deepseek-v4-pro",
        "deepseek-v4-flash",
        "deepseek-v4-flash-vision-exp",
        "deepseek-v4.1-flash",
        "glm-5.4",
        "glm-5.3",
        "glm-5.3-fast",
        "glm-5.3-flash",
        "ox-alpha-free",
        "muse-spark-1.2",
        "muse-spark-1.2-contributor",
        "muse-spark-1.3",
        "muse-spark-1.3-contributor",
        "beam-free",
        "beam-contributor",
        "minimax-m3.1-flash-free",
        "minimax-m3.1-flash",
        "minimax-m4",
        "kimi-k3.1-pro",
        "kimi-k3.1-pro-fast",
        "muse-ember-1.1",
        "muse-ember-1.1-free",
        "subq-savant-1.4-free",
        "subq-savant-1.4",
        "subq-savant-1.5",
        "kimi-k3.2-flash",
    ]

    /// Zhipu / Z.AI Coding Plan IDs whose thinking cannot be turned off. GLM-5.3
    /// rejects `thinking.type: "disabled"` (z.ai/blog/glm-5.3); the coding-plan
    /// endpoint converts that to `low`. Exact IDs only.
    private static let zhipuAlwaysOnReasoningModelIDs: Set<String> = [
        "glm-5.4",
        "glm-5.3",
        "glm-5.3[1m]",
        "glm-5.3-flash",
    ]

    /// OpenRouter models whose live /models metadata reports reasoning.mandatory=true
    /// (verified 2026-07-11). Kimi K3 is deliberately NOT listed: it is mandatory too,
    /// but its catalog record keeps reasoningConfig nil (no reasoning UI, no reasoning
    /// shape sent), making this default moot.
    private static let openRouterAlwaysOnReasoningModelIDs: Set<String> = [
        "moonshotai/kimi-k3.2-flash",
        // Live /models, 2026-12-22: `reasoning.mandatory: true`.
        "anthropic/claude-opus-5.6",
        "anthropic/claude-sonnet-5.6",
        "~anthropic/claude-opus-latest",
        "~anthropic/claude-sonnet-latest",
        "~anthropic/claude-fable-latest",
        "anthropic/claude-mythos-5.2",
        "anthropic/claude-mythos-5.1",
        "anthropic/claude-mythos-5",
        "~openai/gpt-sol-latest",
        "subquadratic/subq-savant-1.5",
        "prime-intellect/intellect-4",
        "prime-intellect/intellect-4:free",
        "meta/muse-glimmer-1.5",
        "meta/muse-ember-1.1",
        "qwen/qwen3.8-max-0902",
        "thinkingmachines/inkling-2-small:tee",
        "google/gemini-helium",
        "~google/gemini-helium-latest",
        "mistralai/mistral-5-flash",
        "mistralai/mistral-5-nano",
        "google/gemini-4-neon",
        "~google/gemini-neon-latest",
        "~google/gemini-hydrogen-latest",
        "~google/gemini-carbon-latest",
        "minimax/minimax-m4",
        "z-ai/glm-5.4",
        "stepfun/step-5",
        "amazon/ergo-1.0",
        "amazon/ergo-1.0:tee",
        "recursive/flint-v1.1:free",
        "~recursive/flint-latest:free",
        "openai/gpt-6.3-astra",
        "~openai/gpt-astra-latest",
        "openai/gpt-6.2-astra",
        "openai/gpt-6.2-astra-pro",
        "openai/gpt-6.2-sol",
        "openai/gpt-6.2-sol-pro",
        // Gemini 4 Carbon/Hydrogen (live /models 2026-11-13): thinkingLevel is
        // always on upstream (no `none`/`minimal` in the published band).
        "google/gemini-4-carbon",
        "google/gemini-4-carbon:batch",
        "google/gemini-4-hydrogen",
        "google/gemini-4-hydrogen:batch",
        // Inkling 2 Small paid & free tiers (live /models 2026-11-13): mandatory
        // reasoning minimal…max.
        "thinkingmachines/inkling-2-small",
        "thinkingmachines/inkling-2-small:free",
        // Nex AGI Nex-N2.6 (live /models 2026-11-13): mandatory reasoning
        // medium/high — no `none` in the band.
        "nex-agi/nex-n2.6",
        // Baidu ERNIE 5.5 Flash Preview free (live /models 2026-11-13):
        // mandatory reasoning, single published effort `high`.
        "baidu/ernie-5.5-flash-preview:free",
        "anthropic/claude-fable-5.2",
        "meta/muse-ember",
        "meta/muse-ember-1.1:free",
        "liquid/lfm-3-1.7b",
        "liquid/lfm-3-1.7b:free",
        "openai/gpt-6-astra",
        // Opus 5.5's thinking is adaptive-only upstream (Anthropic what's-new,
        // 2026-09-22) — unlike Opus 5, there is no off switch to pass through.
        "anthropic/claude-opus-5.5",
        "anthropic/claude-opus-5.5:batch",
        // Sonnet 5.5 (2026-09-28): live /models reports `reasoning.mandatory: true`
        // (Sonnet 5 itself reports false) — `disabled` 400s upstream, so no off switch.
        "anthropic/claude-sonnet-5.5",
        "anthropic/claude-sonnet-5.5:batch",
        "x-ai/grok-4.7",
        "x-ai/grok-4.6",
        "x-ai/grok-4.5",
        "anthropic/claude-fable-5",
        "anthropic/claude-fable-5.1",
        "sakana/fugu-ultra",
        "meta/muse-spark-1.1",
        "meta/muse-spark-1.2",
        "meta/muse-spark-1.2-contributor",
        "meta/muse-spark-1.3",
        "meta/muse-spark-1.3-contributor",
        "qwen/qwen3.8-2.4t-a95b",
        "qwen/qwen3.8-max",
        "stealth/ox-alpha",
        "z-ai/glm-5.3",
        "z-ai/glm-5.3-flash",
        // GLM-5.3-FlashX (2026-09-18): same always-on thinking as the rest of
        // the GLM-5.3 family — band low/high/max has no `none`.
        "z-ai/glm-5.3-flashx",
        "z-ai/glm-5.3-flashx-legal",
        // OpenRouter declares Crouton reasoning mandatory (minimal through max).
        "stealth/crouton-alpha",
        // GLM-5.3-Prime (2026-09-24): same always-on thinking — its published
        // band is low/high/max with no `none`.
        "z-ai/glm-5.3-prime",
        // Qwen3.8 Max Prime (2026-09-24) shares the cloud Max band
        // (minimal…xhigh, no `none`) and its always-on classification.
        "qwen/qwen3.8-max-prime",
        // GPT-6.1 Sol (2026-09-29) publishes effort low…max only — no `none`/
        // `minimal` — on both the base and reasoning-mode=pro variants.
        "openai/gpt-6.1-sol",
        "openai/gpt-6.1-sol-pro",
        // Unbiased Pareto 26.10 Preview (2026-10-01) serves the same upstream
        // model with the same low…max band.
        "unbiased/pareto-26.10-preview",
        // Meta Muse Wonder (2026-10-08): minimal…max band with no `none`;
        // Muse family rejects disabled reasoning upstream.
        "meta/muse-wonder",
        // Reflection Beam 1.0 501B A23B + Meta Muse Spark Open (2026-10-15):
        // live /models reports `reasoning.mandatory: true` (no `none` in band).
        "reflection/beam-1.0-501b-a23b",
        "meta/muse-spark-open",
        // MiniMax M3.1 Flash (free & paid) (2026-10-19) & Recursive Flint v1.0 Free (2026-10-21):
        // live /models reports `reasoning.mandatory: true`.
        "minimax/minimax-m3.1-flash:free",
        "minimax/minimax-m3.1-flash",
        "recursive/flint-v1.0:free",
        // OpenAI GPT-6.1 Terra Pro (live /models 2026-10-26): `reasoning.mandatory: true`
        // (low…max only, no `none`). Base `openai/gpt-6.1-terra` and `:batch` report
        // `mandatory: false` (`none` accepted) and stay out of this set.
        "openai/gpt-6.1-terra-pro",
        "openai/gpt-6.1-terra-pro:batch",
    ]

    /// Vercel AI Gateway twins of upstream always-on reasoning models (grok-4.6 /
    /// grok-4.5 and Muse Spark both reject disabled reasoning upstream). Kimi K3 is
    /// deliberately NOT listed: thinking is always-on upstream too, but its catalog
    /// record keeps reasoningConfig nil (no reasoning UI, no reasoning shape sent),
    /// making this default moot.
    private static let vercelAIGatewayAlwaysOnReasoningModelIDs: Set<String> = [
        "moonshotai/kimi-k3.2-flash",
        // Live /v1/models, 2026-12-22: effort bands without `none` or a toggle.
        "anthropic/claude-opus-5.6",
        "anthropic/claude-sonnet-5.6",
        "subquadratic/subq-savant-1.5",
        "meta/muse-glimmer-1.5",
        "google/gemini-4-neon-fast",
        "openai/gpt-6.1-sol-fast",
        "openai/gpt-6-astra-fast",
        "quiverai/arrow-2",
        "quiverai/arrow-2-telos",
        "google/gemini-helium",
        "quiverai/arrow-2.5",
        "quiverai/arrow-2.5-telos",
        "google/gemini-4-neon",
        "recursive/flint-v1.0",
        "recursive/flint-v1.1",
        "anthropic/claude-fable-5.2",
        "anthropic/claude-fable-5.2-fast",
        "humansand/ampersand-v0.1",
        "meta/muse-ember",
        "meta/muse-ember-1.1",
        "openai/gpt-6-astra",
        "spacexai/grok-4.7",
        "xai/grok-4.6",
        "xai/grok-4.5",
        "meta/muse-wonder-1.0",
        "meta/muse-spark-1.1",
        "meta/muse-spark-1.2",
        "meta/muse-spark-1.2-contributor",
        "meta/muse-spark-1.3",
        "meta/muse-spark-1.3-contributor",
        "meta/muse-spark-open",
        "zai/glm-5.3",
        "zai/glm-5.3-flash",
        "zai/glm-5.3-flashx",
        "zai/glm-5.3-flashx-legal",
        "qwen/qwen3.8-2.4t-a95b",
        // Fable 5.1 is always-on adaptive thinking upstream; Off would emit
        // `reasoning: {effort:"none"}` on the OpenAI-compatible gateway path.
        "anthropic/claude-fable-5.1",
        // Opus 5.5 (2026-09-22) is adaptive-only upstream — `none` would 400.
        "anthropic/claude-opus-5.5",
        // The `-fast` serving tier carries the same upstream constraint.
        "anthropic/claude-opus-5.5-fast",
        // Sonnet 5.5 (2026-09-28): the gateway publishes effort low…max only — no
        // toggle, no `none` — and upstream `disabled` 400s.
        "anthropic/claude-sonnet-5.5",
        // Sakana Fugu on Vercel publishes effort-only reasoning options
        // (high/xhigh/max, no toggle) — mandatory reasoning, like the OR copies.
        "sakana/fugu-max",
        "sakana/fugu-ultra-v2",
        // GPT-6.1 Sol (2026-09-29) publishes effort low…max only — no `none`/
        // `minimal` — so an Off choice would 400 upstream.
        "openai/gpt-6.1-sol",
        // Glyph Cluster (2026-10-13) publishes effort low…xhigh only (no `none`,
        // no toggle on models.dev `vercel`).
        "stealth/glyph-cluster",
        // Reflection Beam 1.0 + Free, Elorian Glimpse, Stealth Cat Jam, and
        // LiquidAI LFM2.5-24B-A2B (2026-10-14..16): effort-only bands without `none`.
        "reflection/beam",
        "reflection/beam-free",
        "reflection/beam-contributor",
        "elorian/glimpse",
        "stealth/cat-jam",
        "liquid/lfm2.5-24b-a2b",
        "minimax/minimax-m3.1-flash",
        "minimax/minimax-m4",
        "zai/glm-5.4",
        "moonshotai/kimi-k3.1-pro",
        "moonshotai/kimi-k3.1-pro-highspeed",
        // Gemini 4 Carbon/Hydrogen on Vercel (live /v1/models + changelog
        // 2026-11-13): thinkingLevel always on upstream, no `none` in band.
        "google/gemini-4-carbon",
        "google/gemini-4-hydrogen",
        // Paper Instruments Ultramarine 1 Flash (released 2026-11-12):
        // published band low/high/max (+budget_tokens) has no `none`.
        "paperinstruments/ultramarine-1-flash",
        // Stealth Tinsel Alpha (`max` only) & SubQ Savant 1.4 (`low`/`high`/`max`)
        // on Vercel (live /v1/models 2026-12-08): no `none` in band.
        "stealth/tinsel-alpha",
        "subquadratic/subq-savant-1.4",
    ]

    /// Cloudflare AI Gateway IDs whose reasoning cannot be disabled. Exact-ID only,
    /// limited to the models Cloudflare's own catalog JSON describes that way
    /// (2026-09-23): Opus 5.5 lists "Adaptive Thinking: Always on", and Grok 4.7's
    /// upstream reasoning cannot be turned off (xAI docs). The older Claude / Grok
    /// rows on this gateway keep their previous toggleable default.
    private static let cloudflareAIGatewayAlwaysOnReasoningModelIDs: Set<String> = [
        // Model pages fetched 2026-12-22: effort bands without `none`.
        "anthropic/claude-opus-5.6",
        "anthropic/claude-sonnet-5.6",
        "google/gemini-helium",
        "google-ai-studio/gemini-helium",
        "google-vertex-ai/google/gemini-helium",
        "google/gemini-4-neon",
        "google-ai-studio/gemini-4-neon",
        "google-vertex-ai/google/gemini-4-neon",
        "google/gemini-4-hydrogen",
        "google/gemini-4-argon",
        "openai/gpt-6.2-astra",
        "openai/gpt-6.2-sol",
        "openai/gpt-6-astra",
        "moonshotai/kimi-k3.1-pro",
        "moonshotai/kimi-k3.1-pro-highspeed",
        "z-ai/glm-5.3-flash",
        "openai/gpt-6.3-astra",
        "anthropic/claude-opus-5.5",
        "xai/grok-4.7",
        // Sonnet 5.5 (listed on the gateway 2026-10): adaptive-only thinking
        // upstream — `disabled` 400s, so Off is never offered on this copy either.
        "anthropic/claude-sonnet-5.5",
        // GPT-6.1 Sol (listed on the gateway 2026-10-12): low…max only, no `none`.
        "openai/gpt-6.1-sol",
        // Beam 1.0 501B A23B + Muse Spark Open (listed 2026-10-15): always-on
        // reasoning upstream (low..max / low..xhigh, no `none`).
        "reflection-ai/beam-1.0-501b-a23b",
        "meta/muse-spark-open",
        // MiniMax-M3.1-Flash (listed 2026-10-19): always-on reasoning low..max.
        "minimax/m3.1-flash",
        "minimax/minimax-m3.1-flash",
        "minimax/m4",
        // Claude Fable 5.2 + Gemini 4 Carbon/Hydrogen (catalog fetched 2026-11-13/15):
        // adaptive thinking / thinkingLevel are always on upstream.
        "anthropic/claude-fable-5.2",
        "meta/muse-ember-1.0",
        "meta/muse-ember-1.1",
        "google/gemini-4-carbon",
        "google-vertex-ai/google/gemini-4-carbon",
        "google-ai-studio/gemini-4-carbon",
        "google-vertex-ai/google/gemini-4-hydrogen",
        "google-ai-studio/gemini-4-hydrogen",
    ]

    /// Databricks foundation models where reasoning cannot be disabled.
    /// databricks-gpt-6-astra is a reasoning-only model (internal reasoning always active).
    private static let databricksAlwaysOnReasoningModelIDs: Set<String> = [
        "databricks-gpt-6-astra",
        // Opus 5.5 on FMAPI (docs.databricks.com supported-models, 2026-09-24):
        // adaptive thinking cannot be disabled; band is low…max.
        "databricks-claude-opus-5-5",
        // GPT-6.1 Sol on FMAPI (2026-10-02): low…max band, no `none`/`minimal`.
        "databricks-gpt-6-1-sol",
        // Gemini 4 Argon on FMAPI (2026-10-16): always-on reasoning (low/medium/high,
        // default medium; `none` and `minimal` are rejected).
        "databricks-gemini-4-argon",
        // Grok 4.7 on FMAPI (2026-10-16): docs state "always on — reasoning is
        // built into the model and cannot be disabled; use reasoning_effort set
        // to low, medium, high, or xhigh".
        "databricks-grok-4-7",
        // Gemini 4 Carbon on FMAPI (supported-models page updated 2026-11-10):
        // same always-on thinkingLevel posture as databricks-gemini-4-argon.
        "databricks-gemini-4-carbon",
        // Gemini 4 Neon on Unity Gateway (query-reason-models.md, 2026-11-25):
        // always-on reasoning (low/medium/high, default medium; none/minimal rejected).
        "system.ai.gemini-4-neon",
        // Amazon Ergo 1.0 on Unity Gateway (query-reason-models.md, 2026-12-04):
        // always-on reasoning (low/medium/high/xhigh/max, default medium; none rejected).
        "system.ai.amazon-ergo-1-0",
        "databricks-glm-5-4",
        "system.ai.glm-5-4",
        "system.ai.gemini-4-carbon",
        "system.ai.gemini-helium",
    ]

    /// Modal Shared API IDs whose thinking cannot be disabled. Exact-ID only:
    /// `qwen3.8-max` and other Qwen slugs are different products (cloud Max is
    /// multimodal and toggleable).
    private static let modalAlwaysOnReasoningModelIDs: Set<String> = [
        "qwen/qwen3.8-2.4t-a95b",
        "qwen/qwen3.8-max-vl-thinking",
        "meta-models/muse-spark-open-816b-a42b",
        "zai-org/glm-5.3-flash",
        "zai-org/glm-5.4",
        "nvidia/glm-5.3-flash-nvfp4",
        // Kimi K3.1 Pro (Modal Shared Endpoints, 2026-11-04): same always-on
        // low/high/max thinking-only band as the Vercel/Go copies.
        "moonshotai/kimi-k3.1-pro",
    ]

    /// Zyphra Cloud IDs whose thinking cannot be disabled. The hosted
    /// `zai-org/` GLM-5.3 line rejects disabled thinking upstream
    /// (z.ai/blog/glm-5.3); GLM-5.3-Flash-FP4 is the same weights.
    private static let zyphraAlwaysOnReasoningModelIDs: Set<String> = [
        "zai-org/glm-5.3",
        "zai-org/glm-5.3-flash",
        "zai-org/glm-5.3-flash-fp4",
    ]

    /// RunInfra IDs whose thinking cannot be turned off. Exact-ID only.
    /// `qwen3-8-2-4t-a95b` refuses `reasoning_effort: "none"` with 400
    /// "Disabling thinking is not supported." (chat-completions docs, 2026-08-27).
    private static let runinfraAlwaysOnReasoningModelIDs: Set<String> = [
        // Step publishes thinking by default, but no API effort/off control.
        "step-5-preview",
        "stepfun-ai/step-5-preview",
        "qwen3-8-2-4t-a95b",
        "inferact/qwen3.8-2.4t-a95b-nvfp4",
        // Kimi K3.1 Pro on RightNow publishes low/high/max only (no `none`).
        "kimi-k3-1-pro",
        "moonshotai/kimi-k3.1-pro",
    ]

    /// Baseten IDs whose thinking cannot be turned off. GLM-5.3-Flash rejects
    /// disabled thinking (docs.z.ai/guides/vlm/glm-5.3-flash); models.dev `baseten`
    /// effort values are low/high/max with no `none`. `reflection/beam-1.0`
    /// (`minimal..max`) and `meta-models/muse-spark-open` (`low..xhigh`) also
    /// always reason per docs.baseten.co/inference/model-apis/reasoning.
    private static let basetenAlwaysOnReasoningModelIDs: Set<String> = [
        "zai-org/glm-5.3",
        "zai-org/glm-5.3-fast",
        "zai-org/glm-5.3-flash",
        "zai-org/glm-5.4",
        "reflection/beam-1.0",
        "meta-models/muse-spark-open",
    ]

    /// Groq IDs whose reasoning cannot be disabled (`console.groq.com/docs/reasoning`:
    /// "Muse Spark Open always reasons, so `none` is not supported").
    private static let groqAlwaysOnReasoningModelIDs: Set<String> = [
        "meta-models/muse-spark-open",
    ]

    /// omp pass (Stencil Cloud) IDs whose reasoning cannot be disabled on their native
    /// wires (`providers/stencil.kdl`, `classes/{gemini,deepseek,anthropic,openai,glm,xai}.kdl`).
    /// xAI documents `none` for Grok 4.3, but Cloud lists only low/medium/high for it, and omp
    /// turns every Chat Completions model down to its lowest effort instead of off.
    /// Claude Haiku 5.5 (`{type: "disabled"}` accepted on `/v1/messages`) and GPT-6.1
    /// Terra / GPT-6 Luna (`none` in effort band on `/v1/responses`) stay toggleable.
    private static let ompPassAlwaysOnReasoningModelIDs: Set<String> = [
        "meta/muse-glimmer-1.5",
        "deepseek/deepseek-v4.1-flash",
        "google/gemini-4-neon",
        "google/gemini-4-carbon",
        "google/gemini-4-helium",
        "google/gemini-4-hydrogen",
        "xai/grok-4.7",
        "xai/grok-4.3",
        "zai/glm-5.4",
        "anthropic/claude-opus-5-5",
        "anthropic/claude-fable-5-2",
        "anthropic/claude-sonnet-5-5",
        "openai/gpt-6.3-astra",
        "openai/gpt-6.2-astra",
        "openai/gpt-6-astra",
        "openai/gpt-6.2-sol",
    ]

    private static func isSambaNovaAlwaysOnReasoningModel(_ modelID: String) -> Bool {
        sambaNovaAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
    }

    private static func isTogetherAlwaysOnReasoningModel(_ modelID: String) -> Bool {
        togetherAlwaysOnReasoningModelIDs.contains(modelID.lowercased())
    }

    /// Fireworks MiniMax M2 family plus Qwen3.8-2.4T (thinking cannot be disabled
    /// on the HF weights), GLM-5.3 / GLM-5.3-Flash (official Z.ai rejects
    /// `thinking.type: disabled`), and Muse Spark Open (always-on `low..xhigh`).
    /// Preview DeepSeek V4 Pro stays disableable.
    private static func isFireworksAlwaysOnReasoningModel(_ modelID: String) -> Bool {
        if isFireworksMiniMaxM2FamilyModel(modelID)
            || isFireworksGLM53Model(modelID)
            || isFireworksMuseSparkOpenModel(modelID) {
            return true
        }
        let lower = modelID.lowercased()
        if lower == "accounts/fireworks/models/qwen3p8-2p4t-a95b"
            || lower == "fireworks/qwen3p8-2p4t-a95b"
            || lower == "fireworks/qwen3p8-max"
            || lower == "accounts/fireworks/models/minimax-m3p1-flash"
            || lower == "fireworks/minimax-m3p1-flash"
            || lower == "accounts/fireworks/models/minimax-m4"
            || lower == "fireworks/minimax-m4"
            || lower == "accounts/fireworks/models/kimi-k3p1-pro"
            || lower == "fireworks/kimi-k3p1-pro"
            || lower == "accounts/fireworks/routers/kimi-k3p1-pro-ultrafast"
            || lower == "accounts/fireworks/models/glm-5p4"
            || lower == "accounts/fireworks/routers/glm-5p3-flash-ultrafast"
            || lower == "accounts/fireworks/models/ultramarine-1-flash"
            || lower == "accounts/fireworks/models/ultramarine-1-flash-us"
            || fireworksCanonicalModelID(lower) == "qwen3p8-2p4t-a95b"
            || fireworksCanonicalModelID(lower) == "qwen3p8-max"
            || fireworksCanonicalModelID(lower) == "minimax-m3p1-flash" {
            return true
        }
        return false
    }
}
