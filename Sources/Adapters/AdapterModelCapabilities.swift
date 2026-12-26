import Foundation

// MARK: - Model Lookup

/// Finds a model in the provider config by exact ID, with case-insensitive fallback.
func findConfiguredModel(in providerConfig: ProviderConfig, for modelID: String) -> ModelInfo? {
    ProviderModelAliasResolver.resolvedModel(
        for: modelID,
        providerType: providerConfig.type,
        availableModels: providerConfig.models
    )
}

// MARK: - Web Search Support Detection

/// Checks whether a model supports web search based on configured model info or capability registry.
/// This is the shared implementation used by all adapters that duplicate this logic.
func modelSupportsWebSearch(
    providerConfig: ProviderConfig,
    modelID: String
) -> Bool {
    if let resolved = resolvedConfiguredModelSettings(providerConfig: providerConfig, modelID: modelID) {
        return resolved.supportsWebSearch
    }

    return ModelCapabilityRegistry.supportsWebSearch(
        for: providerConfig.type,
        modelID: modelID
    )
}

// MARK: - Reasoning Support Detection

/// Checks whether a model supports video input based on configured model info or the catalog.
/// Exact catalog `.videoInput` only — never inferred from a video-like modality string.
func modelSupportsVideoInput(
    providerConfig: ProviderConfig,
    modelID: String
) -> Bool {
    if let resolved = resolvedConfiguredModelSettings(providerConfig: providerConfig, modelID: modelID) {
        return resolved.capabilities.contains(.videoInput)
    }

    return ModelCatalog.entry(for: modelID, provider: providerConfig.type)?
        .capabilities.contains(.videoInput) == true
}

/// Checks whether a model supports reasoning based on configured model info or capability registry.
func modelSupportsReasoning(
    providerConfig: ProviderConfig,
    modelID: String
) -> Bool {
    if let resolved = resolvedConfiguredModelSettings(providerConfig: providerConfig, modelID: modelID) {
        return supportsReasoning(resolvedModelSettings: resolved)
    }

    return supportsReasoning(
        reasoningConfig: catalogReasoningConfig(providerConfig: providerConfig, modelID: modelID)
    )
}

/// Whether on/off is the model's only reasoning control. The UI leaves `effort` nil for
/// these models, so a nil effort must not be read as "none".
func modelUsesToggleOnlyReasoning(
    providerConfig: ProviderConfig,
    modelID: String
) -> Bool {
    if let resolved = resolvedConfiguredModelSettings(providerConfig: providerConfig, modelID: modelID) {
        return resolved.reasoningConfig?.type == .toggle
    }

    return catalogReasoningConfig(providerConfig: providerConfig, modelID: modelID)?.type == .toggle
}

private func resolvedConfiguredModelSettings(
    providerConfig: ProviderConfig,
    modelID: String
) -> ResolvedModelSettings? {
    guard let model = findConfiguredModel(in: providerConfig, for: modelID) else {
        return nil
    }

    return ModelSettingsResolver.resolve(model: model, providerType: providerConfig.type)
}

private func catalogReasoningConfig(
    providerConfig: ProviderConfig,
    modelID: String
) -> ModelReasoningConfig? {
    if let catalogEntry = ModelCatalog.entry(for: modelID, provider: providerConfig.type) {
        guard catalogEntry.capabilities.contains(.reasoning) else { return nil }
        return catalogEntry.reasoningConfig
    }

    return ModelCapabilityRegistry.defaultReasoningConfig(
        for: providerConfig.type,
        modelID: modelID
    )
}

private func supportsReasoning(resolvedModelSettings: ResolvedModelSettings) -> Bool {
    guard resolvedModelSettings.capabilities.contains(.reasoning) else { return false }
    return supportsReasoning(reasoningConfig: resolvedModelSettings.reasoningConfig)
}

private func supportsReasoning(reasoningConfig: ModelReasoningConfig?) -> Bool {
    guard let reasoningConfig else { return false }
    return reasoningConfig.type != .none
}

// MARK: - Base URL Normalization

/// Strips a trailing `/v1` suffix from a base URL, returning the root.
/// Useful for providers where users may paste a URL with or without the version path.
func stripTrailingV1(_ rawURL: String) -> String {
    let trimmed = rawURL.hasSuffix("/") ? String(rawURL.dropLast()) : rawURL

    if trimmed.hasSuffix("/v1") {
        let withoutV1 = String(trimmed.dropLast(3))
        return withoutV1.hasSuffix("/") ? String(withoutV1.dropLast()) : withoutV1
    }

    return trimmed
}

// MARK: - Reasoning Effort String Mapping

/// Maps a `ReasoningEffort` to the wire string used by providers whose API accepts
/// `low`, `medium`, or `high`, with an explicit `none` option to disable reasoning.
///
/// `.none` → `"none"`, `.minimal`/`.low` → `"low"`, `.medium` → `"medium"`,
/// `.high`/`.xhigh`/`.max` → `"high"`.
///
/// Used by Fireworks and OpenCodeGo adapters.
func mapReasoningEffortNoneDisabled(_ effort: ReasoningEffort) -> String {
    switch effort {
    case .none:
        return "none"
    case .minimal, .low:
        return "low"
    case .medium:
        return "medium"
    case .high, .xhigh, .max:
        return "high"
    }
}

/// Maps a `ReasoningEffort` to the wire string used by providers that always use at
/// least `low` (i.e. `.none` is treated as `"low"` rather than disabling reasoning).
///
/// `.none`/`.minimal`/`.low` → `"low"`, `.medium` → `"medium"`,
/// `.high`/`.xhigh`/`.max` → `"high"`.
///
/// Used by SambaNova and xAI adapters.
func mapReasoningEffortNoneAsLow(_ effort: ReasoningEffort) -> String {
    switch effort {
    case .none, .minimal, .low:
        return "low"
    case .medium:
        return "medium"
    case .high, .xhigh, .max:
        return "high"
    }
}

// MARK: - Audio Model ID Detection

/// Detects whether a model ID (lowercased) supports audio input.
/// Shared across OpenAICompatibleAdapter and OpenRouterAdapter.
func isAudioInputModelID(_ lowerModelID: String) -> Bool {
    if lowerModelID.contains("gpt-audio")
        || lowerModelID.contains("audio-preview")
        || lowerModelID.contains("realtime")
        || lowerModelID.contains("voxtral")
        || lowerModelID.contains("qwen3-asr")
        || lowerModelID.contains("qwen3-omni") {
        return true
    }

    if (lowerModelID.contains("gemini-2.5") || lowerModelID.contains("gemini-3") || lowerModelID.contains("gemini-4") || lowerModelID.contains("gemini-2.0"))
        && !lowerModelID.contains("-image")
        && !lowerModelID.contains("imagen") {
        return true
    }

    return false
}

// MARK: - Fireworks Model ID Utilities

private let fireworksMiniMaxM2CanonicalIDs: Set<String> = [
    "minimax-m2", "minimax-m2p1", "minimax-m2p5", "minimax-m2p7"
]

let fireworksDeepSeekV4ProAccountModelID = "accounts/fireworks/models/deepseek-v4-pro"
let fireworksDeepSeekV4ProCatalogModelID = "deepseek-ai/deepseek-v4-pro"
let fireworksDeepSeekV4ProPreferredModelIDs = [
    fireworksDeepSeekV4ProAccountModelID,
    fireworksDeepSeekV4ProCatalogModelID,
]
let fireworksDeepSeekV4ProModelIDs = Set(fireworksDeepSeekV4ProPreferredModelIDs)
let fireworksDeepSeekV4Pro0813PreferredModelIDs = [
    "accounts/fireworks/models/deepseek-v4-pro-0813",
    "fireworks/deepseek-v4-pro-0813",
    "deepseek-ai/deepseek-v4-pro-0813",
]

/// Extracts the canonical (lowercased, prefix-stripped) Fireworks model ID.
/// Returns nil if the model ID contains an unrecognized namespace prefix.
func fireworksCanonicalModelID(_ modelID: String) -> String? {
    let lower = modelID.lowercased()
    if lower.hasPrefix("fireworks/") {
        return String(lower.dropFirst("fireworks/".count))
    }
    if lower.hasPrefix("accounts/fireworks/models/") {
        return String(lower.dropFirst("accounts/fireworks/models/".count))
    }
    if !lower.contains("/") {
        return lower
    }
    return nil
}

/// Checks whether a Fireworks model ID belongs to the MiniMax M2 family.
func isFireworksMiniMaxM2FamilyModel(_ modelID: String) -> Bool {
    guard let canonical = fireworksCanonicalModelID(modelID) else { return false }
    return fireworksMiniMaxM2CanonicalIDs.contains(canonical)
}

/// Checks exact Fireworks IDs verified for DeepSeek V4 Pro support.
func isFireworksDeepSeekV4ProModel(_ modelID: String) -> Bool {
    fireworksDeepSeekV4ProModelIDs.contains(modelID.lowercased())
}

/// Fireworks GLM-5.3 / GLM-5.3 Fast / GLM-5.3-Flash. Official Z.ai GLM-5.3
/// and GLM-5.3-Flash reject `thinking.type: disabled`; Off maps to
/// `reasoning_effort: low`.
func isFireworksGLM53Model(_ modelID: String) -> Bool {
    let lower = modelID.lowercased()
    if lower == "accounts/fireworks/models/glm-5p3"
        || lower == "fireworks/glm-5p3"
        || lower == "accounts/fireworks/routers/glm-5p3-fast"
        || lower == "fireworks/glm-5p3-fast"
        || lower == "accounts/fireworks/routers/glm-5p3-flex"
        || lower == "fireworks/glm-5p3-flex"
        || lower == "accounts/fireworks/models/glm-5p3-flash"
        || lower == "fireworks/glm-5p3-flash"
        || lower == "accounts/fireworks/routers/glm-5p3-flash-flex"
        || lower == "fireworks/glm-5p3-flash-flex" {
        return true
    }
    guard let canonical = fireworksCanonicalModelID(lower) else { return false }
    return canonical == "glm-5p3"
        || canonical == "glm-5p3-fast"
        || canonical == "glm-5p3-flex"
        || canonical == "glm-5p3-flash"
        || canonical == "glm-5p3-flash-flex"
}

/// Fireworks DeepSeek V4 GA snapshots (`0813`, `flash-0731`, `v4p1-flash`, `v4p1-flash-1017`).
/// Enabled turns send top-level `reasoning_effort` low/high/max (no `thinking` object).
/// Disabled turns use the official DeepSeek `thinking: {type: disabled}` envelope — not
/// `reasoning_effort: none`, which is outside the GA band.
func isFireworksDeepSeekV4GAModel(_ modelID: String) -> Bool {
    let lower = modelID.lowercased()
    if fireworksDeepSeekV4Pro0813PreferredModelIDs.contains(lower)
        || lower == "accounts/fireworks/models/deepseek-v4-flash-0731"
        || lower == "fireworks/deepseek-v4-flash-0731"
        || lower == "accounts/fireworks/models/deepseek-v4p1-flash"
        || lower == "fireworks/deepseek-v4p1-flash"
        || lower == "accounts/fireworks/models/deepseek-v4p1-flash-1017"
        || lower == "fireworks/deepseek-v4p1-flash-1017"
        || lower == "accounts/fireworks/routers/deepseek-v4p1-flash-1017-us"
        || lower == "fireworks/deepseek-v4p1-flash-1017-us"
        || lower == "accounts/fireworks/routers/deepseek-v4p1-flash-1017-spot"
        || lower == "accounts/fireworks/routers/deepseek-v4p1-flash-1017-ultrafast"
        || lower == "fireworks/deepseek-v4p1-flash-1017-spot"
        || lower == "accounts/fireworks/models/deepseek-v4p1-flash-1214"
        || lower == "accounts/fireworks/routers/deepseek-v4p1-flash-1214-us"
        || lower == "accounts/fireworks/routers/deepseek-v4p1-flash-1214-us-spot"
        || lower == "accounts/fireworks/routers/deepseek-v4p1-flash-1214-spot"
        || lower == "accounts/fireworks/routers/deepseek-v4p1-flash-1214-ultrafast"
        || lower == "accounts/fireworks/routers/deepseek-v4p1-flash-1214-flex"
        || lower == "accounts/fireworks/routers/deepseek-v4p1-flash-1214-flex-spot"
        || lower == "accounts/fireworks/routers/deepseek-flash-latest"
        || lower == "fireworks/deepseek-flash-latest" {
        return true
    }
    guard let canonical = fireworksCanonicalModelID(lower) else { return false }
    return canonical == "deepseek-v4-pro-0813"
        || canonical == "deepseek-v4-flash-0731"
        || canonical == "deepseek-v4p1-flash"
        || canonical == "deepseek-v4p1-flash-1017"
        || canonical == "deepseek-v4p1-flash-1017-us"
        || canonical == "deepseek-v4p1-flash-1017-spot"
        || canonical == "deepseek-v4p1-flash-1214"
        || canonical == "deepseek-flash-latest"
}

/// Fireworks Muse Spark Open (`accounts/fireworks/models/muse-spark-open`, `fireworks/muse-spark-open`).
/// Always-on reasoning with `low|medium|high|xhigh` (default `xhigh`); disabled/none maps to `"low"`.
func isFireworksMuseSparkOpenModel(_ modelID: String) -> Bool {
    let lower = modelID.lowercased()
    if lower == "accounts/fireworks/models/muse-spark-open"
        || lower == "fireworks/muse-spark-open" {
        return true
    }
    guard let canonical = fireworksCanonicalModelID(lower) else { return false }
    return canonical == "muse-spark-open"
}

// MARK: - OpenAI Responses API Supported File MIME Types

/// MIME types supported natively by the OpenAI Responses API via `input_file`.
/// Shared by `OpenAIAdapter` and `OpenAIWebSocketAdapter`.
let openAISupportedFileMIMETypes: Set<String> = [
    "application/pdf",
    "application/vnd.openxmlformats-officedocument.wordprocessingml.document", // docx
    "application/msword",                                                        // doc
    "application/vnd.oasis.opendocument.text",                                  // odt
    "application/rtf", "text/rtf",                                              // rtf
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",        // xlsx
    "application/vnd.ms-excel",                                                 // xls
    "text/csv",                                                                 // csv
    "text/tab-separated-values",                                                // tsv
    "application/vnd.openxmlformats-officedocument.presentationml.presentation", // pptx
    "application/vnd.ms-powerpoint",                                            // ppt
    "text/plain",                                                               // txt
    "text/markdown", "text/x-markdown",                                        // md
    "application/json",                                                         // json
    "text/html",                                                                // html
    "application/xml", "text/xml",                                              // xml
]

private let googleSpreadsheetMIMETypes: Set<String> = [
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    "application/vnd.ms-excel"
]

func googleFileFallbackText(_ file: FileContent, providerName: String) -> String {
    let base = AttachmentPromptRenderer.fallbackText(for: file)
    let mimeType = normalizedMIMEType(file.mimeType)
    let hasExtractedText = file.extractedText?.trimmedNonEmpty != nil

    guard googleSpreadsheetMIMETypes.contains(mimeType) || hasExtractedText else {
        return base
    }

    let note: String
    if googleSpreadsheetMIMETypes.contains(mimeType) {
        note = "\(providerName) does not provide .xlsx/.xls attachments as mounted local files in Jin. Use extracted contents instead of opening the original filename from Python."
    } else {
        note = "\(providerName) received extracted document contents, not a mounted local file. Do not open the original filename from Python."
    }

    return """
Attachment access note: \(note)

\(base)
"""
}

// MARK: - OpenAI Audio Model ID Detection

/// Audio input model IDs specific to OpenAI's first-party models.
/// Shared by `OpenAIAdapter` and `OpenAIWebSocketAdapter`.
private let openAIAudioInputModelIDs: Set<String> = [
    "gpt-4o-audio-preview",
    "gpt-4o-audio-preview-2024-10-01",
    "gpt-4o-mini-audio-preview",
    "gpt-4o-mini-audio-preview-2024-12-17",
    "gpt-4o-realtime-preview",
    "gpt-4o-realtime-preview-2024-10-01",
    "gpt-4o-realtime-preview-2024-12-17",
    "gpt-4o-mini-realtime-preview",
    "gpt-4o-mini-realtime-preview-2024-12-17",
    "gpt-realtime",
    "gpt-realtime-mini",
]

/// Checks whether an OpenAI model ID (lowercased) supports audio input.
func isOpenAIAudioInputModelID(_ lowerModelID: String) -> Bool {
    openAIAudioInputModelIDs.contains(lowerModelID)
}

// MARK: - OpenAI Responses Sampling Parameter Support

/// GPT-5 family models generally reject `temperature` / `top_p` on Responses API.
/// Per current OpenAI docs, GPT-5.2-and-newer models only accept these when reasoning is `none`,
/// while older GPT-5 models do not support them on Responses at all.
/// Keep this conservative to avoid `400 invalid_request_error` for unsupported models.
private let openAIResponsesSamplingAllowedModelIDs: Set<String> = [
    "gpt-5.4",
    "gpt-5.4-2026-03-05",
    "gpt-5.4-pro",
    "gpt-5.4-pro-2026-03-05",
    "gpt-5.4-mini",
    "gpt-5.4-mini-2026-03-17",
    "gpt-5.4-nano",
    "gpt-5.4-nano-2026-03-17",
    "gpt-5.2",
    "gpt-5.2-2025-12-11",
    "gpt-5.1",
]

/// GPT-5.6 Daybreak aliases and GPT-6 models whose IDs do not contain `gpt-5`.
/// Exact IDs only — they share Sol/Cyber's Responses sampling rejection. The `-pro`
/// slugs are OpenRouter's naming (canonicalized `openai/gpt-6-*-pro` lookups land
/// here); they are harmless on the native surface where the IDs do not exist.
private let openAIResponsesSamplingDeniedExactModelIDs: Set<String> = [
    "gpt-6.3-astra",
    "gpt-6.2-astra",
    "gpt-6.2-sol",
    "gpt-6.3-astra-healthcare",
    "gpt-6.2-astra-healthcare",
    "gpt-6.2-sol-healthcare",
    "gpt-6-astra",
    "gpt-6-astra-healthcare",
    "gpt-6-astra-pro",
    "gpt-6-sol",
    "gpt-6-sol-pro",
    // GPT-6.1 Sol (2026-09-29) and GPT-6.1 Terra (2026-10-26) belong to the
    // GPT-6 reasoning family — OpenAI's model pages list only reasoning params;
    // temperature/top_p are not documented and upstream rejects them.
    "gpt-6.1-sol",
    "gpt-6.1-sol-healthcare",
    "gpt-6.1-sol-pro",
    "gpt-6.1-terra",
    "gpt-6.1-terra-healthcare",
    "gpt-6.1-terra-pro",
    "gpt-6.1-terra-fast",
    "gpt-6-luna",
    "gpt-6-luna-healthcare",
    "gpt-6-luna-pro",
    "gpt-6.2-cyber",
    "gpt-6-cyber",
    "gpt-daybreak-red-latest",
    "gpt-daybreak-blue-latest",
    "subq-savant-1.4-free",
    "subq-savant-1.4",
    "subq-savant-1.5",
]

func supportsOpenAIResponsesSamplingParameters(
    modelID: String,
    reasoningEnabled: Bool,
    providerType: ProviderType? = nil
) -> Bool {
    if providerType == .vercelAIGateway, ModelCapabilityRegistry.usesVercelResponses(modelID) {
        return false
    }

    // Router relays one Responses payload to whichever upstream serves the model, so
    // Anthropic's own rule leaks through: "`temperature` may only be set to 1 when
    // thinking is enabled." That is invisible from the model ID's shape alone, hence
    // the provider hint (verified against the live gateway 2026-08-22).
    if RouterRequestSupport.suppressesSamplingParameters(
        providerType: providerType,
        modelID: modelID,
        reasoningEnabled: reasoningEnabled
    ) {
        return false
    }

    // Router also forwards sampling to Gemini, whose current models return an error for it.
    if providerType == .router, !GeminiModelConstants.supportsCustomSamplingParameters(modelID) {
        return false
    }

    let lower = modelID.lowercased()
    var canonical = lower
    if canonical.hasPrefix("openai/") {
        canonical = String(canonical.dropFirst("openai/".count))
    }
    // OpenRouter `:batch` slugs share the base model's sampling policy.
    if canonical.hasSuffix(":batch") {
        canonical = String(canonical.dropLast(":batch".count))
    }

    if (providerType == .databricks && DatabricksGateway.usesModelServiceResponses(modelID))
        || openAIResponsesSamplingDeniedExactModelIDs.contains(canonical) {
        return false
    }

    // Preserve prior behavior for non-GPT-5 models.
    guard canonical.contains("gpt-5") else {
        return true
    }

    guard !reasoningEnabled else {
        return false
    }

    return openAIResponsesSamplingAllowedModelIDs.contains(canonical)
}

// MARK: - OpenRouter Sampling Support

/// Whether an OpenRouter request must omit sampling parameters entirely.
///
/// OpenRouter publishes `supported_parameters` per model on `GET /api/v1/models`;
/// every cataloged ID below omits `temperature`/`top_p` (verified 2026-09-23), so
/// forwarding sampling controls can fail upstream. Exact IDs only — `:batch`
/// variants publish their own parameter lists and are listed separately
/// (`anthropic/claude-opus-5.5` accepts `temperature`; its `:batch` twin does not).
/// IDs absent from the live model list cannot be verified and stay out.
func openRouterOmitsSamplingParameters(modelID: String) -> Bool {
    openRouterSamplingDeniedModelIDs.contains(modelID.lowercased())
}

private let openRouterSamplingDeniedModelIDs: Set<String> = [
    // Live /models, 2026-12-22: no `temperature` or `top_p`.
    "anthropic/claude-opus-5.6",
    "anthropic/claude-sonnet-5.6",
    "~anthropic/claude-opus-latest",
    "~anthropic/claude-haiku-latest",
    "~anthropic/claude-fable-latest",
    "anthropic/claude-mythos-5.2",
    "anthropic/claude-mythos-5.1",
    "anthropic/claude-mythos-5",
    "openai/gpt-6.2-cyber",
    "openai/gpt-5.6-cyber",
    "moonshotai/kimi-k3.1-pro:tee",
    "~moonshotai/kimi-pro-latest:tee",
    "thinkingmachines/inkling-2-small:tee",
    "deepseek/deepseek-v4.1-flash-1017:tee",
    // Lists `top_p` only: SubQ fixes temperature at 1.
    "subquadratic/subq-savant-1.5",
    "mistralai/mistral-5-flash",
    "mistralai/mistral-5-nano",
    "openai/gpt-6.3-astra",
    "~openai/gpt-astra-latest",
    "openai/gpt-6.2-astra",
    "openai/gpt-6.2-astra-pro",
    "openai/gpt-6.2-sol",
    "openai/gpt-6.2-sol-pro",
    "anthropic/claude-fable-5.2",
    "anthropic/claude-fable-5.2:batch",
    // GPT-6 family — OpenAI rejects sampling on these reasoning models and
    // OpenRouter's supported_parameters mirror that (base, `-pro`, `:batch`).
    "openai/gpt-6-astra",
    "openai/gpt-6-astra:batch",
    "openai/gpt-6-astra-pro",
    "openai/gpt-6-astra-pro:batch",
    "openai/gpt-6-sol",
    "openai/gpt-6-sol:batch",
    "openai/gpt-6-sol-pro",
    "openai/gpt-6-sol-pro:batch",
    // GPT-6.1 Sol (live /models, created 2026-09-29) — same reasoning-model
    // sampling restriction as its GPT-6 Sol parent, base and `-pro` alike.
    // `unbiased/pareto-26.10-preview` serves the same upstream model with the
    // same supported_parameters (no temperature/top_p).
    "openai/gpt-6.1-sol",
    "openai/gpt-6.1-sol-pro",
    // GPT-6.1 Terra (live /models, created 2026-10-26) — omits `temperature`/`top_p`
    // from `supported_parameters` across base, `-pro`, and `:batch` slugs.
    "openai/gpt-6.1-terra",
    "openai/gpt-6.1-terra:batch",
    "openai/gpt-6.1-terra-pro",
    "openai/gpt-6.1-terra-pro:batch",
    "unbiased/pareto-26.10-preview",
    "openai/gpt-6-luna",
    "openai/gpt-6-luna:batch",
    "openai/gpt-6-luna-pro",
    "openai/gpt-6-luna-pro:batch",
    // Earlier OpenAI reasoning generations with the same published restriction.
    "openai/gpt-5.4-image-2",
    "openai/gpt-5.4-mini",
    "openai/gpt-5.4-nano",
    "openai/gpt-5.5",
    "openai/gpt-5.5-pro",
    "openai/gpt-5.6-sol",
    "openai/gpt-5.6-sol-pro",
    "openai/gpt-5.6-terra",
    "openai/gpt-5.6-terra-pro",
    "openai/gpt-5.6-luna",
    "openai/gpt-5.6-luna-pro",
    "openai/gpt-chat-latest",
    // Anthropic always-on-thinking models — upstream rejects temperature when
    // thinking is enabled and these cannot disable it through OpenRouter.
    "anthropic/claude-opus-5.5:batch",
    // Sonnet 5.5's `:batch` twin publishes no `temperature`/`top_p` (live /models
    // 2026-09-29); the sync slug lists `temperature`, so it stays out, like Opus 5.5.
    "anthropic/claude-sonnet-5.5:batch",
    "anthropic/claude-sonnet-5",
    "anthropic/claude-fable-5",
    "anthropic/claude-fable-5.1",
    "anthropic/claude-opus-4.7",
    // OpenRouter-native routers and other cataloged IDs whose published
    // supported_parameters omit sampling.
    "openrouter/fusion",
    "openrouter/pareto-code",
    "sakana/fugu-ultra",
    "sakana/fugu-ultra-v2",
    "sakana/fugu-max",
    "~openai/gpt-mini-latest",
    "~anthropic/claude-sonnet-latest",
    "~openai/gpt-astra-latest",
    "~openai/gpt-sol-latest",
    "~openai/gpt-terra-latest",
    "~openai/gpt-luna-latest",
    // MoonshotAI Kimi K3.1 Pro (live /models 2026-10-23): `supported_parameters`
    // omits `temperature` and `top_p`.
    "moonshotai/kimi-k3.1-pro",
]

// MARK: - Gateway Sampling Support

/// Hosted chat models that accept no sampling parameters. Vercel omits `temperature` from their
/// `/v1/models` entry. On Cloudflare, Claude 5.6 returns 400 for a custom value. models.dev marks
/// Kimi K3.1 Pro's temperature as fixed on Cloudflare and Morph.
func gatewayRejectsSampling(providerType: ProviderType, modelID: String) -> Bool {
    switch providerType {
    case .vercelAIGateway:
        return vercelSamplingDeniedModelIDs.contains(modelID.lowercased())
    case .cloudflareAIGateway:
        return cloudflareSamplingDeniedModelIDs.contains(modelID.lowercased())
    case .morphllm:
        return ["morph-kimik31", "morph-kimik31-fast"].contains(modelID.lowercased())
    default:
        return false
    }
}

private let vercelSamplingDeniedModelIDs: Set<String> = [
    "anthropic/claude-fable-5.2",
    "anthropic/claude-fable-5.2-fast",
    "anthropic/claude-opus-5.6",
    "anthropic/claude-sonnet-5.6",
    "openai/gpt-6-astra-fast",
    // Gemini 4 Neon ignores custom sampling; GeminiModelConstants only knows the base ID.
    "google/gemini-4-neon-fast",
]

private let cloudflareSamplingDeniedModelIDs: Set<String> = [
    "anthropic/claude-opus-5.6",
    "anthropic/claude-sonnet-5.6",
    "moonshotai/kimi-k3.1-pro",
    "moonshotai/kimi-k3.1-pro-highspeed",
]

// MARK: - OpenAI Service Tier Support

/// Resolves OpenAI `service_tier` from structured controls, with legacy fallback.
///
/// Legacy fallback keeps compatibility with older persisted `providerSpecific["service_tier"]`.
func resolvedOpenAIServiceTier(
    from controls: GenerationControls,
    modelID: String,
    providerType: ProviderType
) -> String? {
    OpenAIServiceTier.selected(in: controls, modelID: modelID, providerType: providerType)?.rawValue
}

// MARK: - OpenAI-Compatible Streaming Dispatch

/// Common send/stream dispatch for OpenAI Chat Completions-compatible adapters.
/// Eliminates the identical streaming/non-streaming branching duplicated in
/// DeepSeek, Cerebras, Fireworks, Perplexity, OpenRouter, and OpenAICompatible adapters.
func sendOpenAICompatibleMessage(
    request: URLRequest,
    streaming: Bool,
    reasoningField: OpenAIChatCompletionsReasoningField,
    networkManager: NetworkManager
) async throws -> AsyncThrowingStream<StreamEvent, Error> {
    if !streaming {
        let (data, _) = try await networkManager.sendRequest(request)
        let response = try OpenAIChatCompletionsCore.decodeResponse(data)
        return OpenAIChatCompletionsCore.makeNonStreamingStream(
            response: response,
            reasoningField: reasoningField
        )
    }

    let parser = SSEParser()
    let sseStream = await networkManager.streamRequest(request, parser: parser)
    return OpenAIChatCompletionsCore.makeStreamingStream(
        sseStream: sseStream,
        reasoningField: reasoningField
    )
}
