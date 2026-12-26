import Foundation

/// Shared model-family identification constants used by both `GeminiAdapter`
/// and `VertexAIAdapter`. Centralizes the sets so they stay in sync when new
/// models are added.
enum GeminiModelConstants {

    /// All known Gemini model IDs (lowercased) used for capability inference.
    static let knownModelIDs: Set<String> = [
        "gemini-helium",
        "gemini-helium-cyber-permissive",
        "gemini-4-neon",
        "gemini-4-argon",
        "gemini-4-argon-cyber-permissive",
        "gemini-4-carbon",
        "gemini-4-carbon-cyber-permissive",
        "gemini-4-hydrogen",
        "gemini-3",
        "gemini-3-pro",
        "gemini-3-pro-preview",
        "gemini-3.1-pro-preview",
        "gemini-nano-banana-3",
        "gemini-nano-banana-2.1",
        "gemini-3.1-flash-image",
        "gemini-3.1-flash-image-preview",
        "gemini-3.1-flash-lite-image",
        "gemini-3.1-flash-lite-preview",
        "gemini-3.1-flash-lite",
        "gemini-3-flash-preview",
        "gemini-3-pro-image",
        "gemini-3-pro-image-preview",
        "gemini-3.5-flash",
        "gemini-3.5-flash-lite",
        "gemini-3.6-flash",
        "gemini-3.7-flash",
        "gemini-3.8-flash",
        "gemini-3.8-flash-preview",
        "gemini-2.5",
        "gemini-2.5-pro",
        "gemini-2.5-flash",
        "gemini-2.5-flash-lite",
        "gemini-2.5-flash-image",
        "gemini-2.0-flash",
        "gemini-2.0-flash-lite",
        "gemini-1.5-pro",
        "gemini-1.5-flash",
    ]

    /// Gemini 4 / post-4 family models (lowercased). Thinking cannot be disabled and legacy
    /// `thinkingBudget` returns HTTP 400 (ai.google.dev thinking docs, 2026-10-13).
    static let gemini4ModelIDs: Set<String> = [
        "gemini-helium",
        "gemini-helium-cyber-permissive",
        "gemini-4-neon",
        "gemini-4-argon",
        "gemini-4-argon-cyber-permissive",
        "gemini-4-carbon",
        "gemini-4-carbon-cyber-permissive",
        "gemini-4-hydrogen",
    ]

    static let geminiXHighThinkingModelIDs: Set<String> = [
        "gemini-helium",
        "gemini-helium-cyber-permissive",
        "gemini-4-hydrogen",
        "gemini-4-neon",
    ]

    /// Gemini 3 & 4 thinkingLevel-capable models (lowercased).
    static let gemini3ModelIDs: Set<String> = [
        "gemini-helium",
        "gemini-helium-cyber-permissive",
        "gemini-4-neon",
        "gemini-4-argon",
        "gemini-4-argon-cyber-permissive",
        "gemini-4-carbon",
        "gemini-4-carbon-cyber-permissive",
        "gemini-4-hydrogen",
        "gemini-3",
        "gemini-3-pro",
        "gemini-3-pro-preview",
        "gemini-3.1-pro-preview",
        "gemini-nano-banana-3",
        "gemini-nano-banana-2.1",
        "gemini-3.1-flash-image",
        "gemini-3.1-flash-image-preview",
        "gemini-3.1-flash-lite-image",
        "gemini-3.1-flash-lite-preview",
        "gemini-3.1-flash-lite",
        "gemini-3-flash-preview",
        "gemini-3-pro-image",
        "gemini-3-pro-image-preview",
        "gemini-3.5-flash",
        "gemini-3.5-flash-lite",
        "gemini-3.6-flash",
        "gemini-3.7-flash",
        "gemini-3.8-flash",
        "gemini-3.8-flash-preview",
    ]

    /// Exact IDs where custom temperature / topP / topK are ignored or deprecated.
    /// Docs (Vertex 3.6 Flash / 3.5 Flash-Lite model pages + Gemini API 2026-07-21 changelog;
    /// 3.7 Flash "What's new" migration guide, 2026-08-13: "Strip temperature, top_p, and top_k";
    /// Nano Banana 2.1 Vertex model page, GA 2026-10-06: seed/topK/logprobs/temperature/topP
    /// "aren't supported ... Setting any of these parameters returns an API error";
    /// Gemini 4 Argon model card, GA 2026-10-13: temperature/top_p/top_k aren't supported and
    /// return an API error if set).
    static let customSamplingUnsupportedModelIDs: Set<String> = [
        "gemini-helium",
        "gemini-helium-cyber-permissive",
        "gemini-4-neon",
        "gemini-4-argon",
        "gemini-4-argon-cyber-permissive",
        "gemini-4-carbon",
        "gemini-4-carbon-cyber-permissive",
        "gemini-4-hydrogen",
        "gemini-3.8-flash",
        "gemini-3.8-flash-preview",
        "gemini-3.7-flash",
        "gemini-3.6-flash",
        "gemini-3.5-flash-lite",
        "gemini-nano-banana-3",
        "gemini-nano-banana-2.1",
    ]

    /// Gemini models that support native image generation (lowercased).
    /// Includes retired preview IDs so legacy persisted chats still classify correctly.
    static let imageGenerationModelIDs: Set<String> = [
        "gemini-3-pro-image",
        "gemini-3-pro-image-preview",
        "gemini-nano-banana-3",
        "gemini-nano-banana-2.1",
        "gemini-3.1-flash-image",
        "gemini-3.1-flash-image-preview",
        "gemini-3.1-flash-lite-image",
        "gemini-2.5-flash-image",
    ]

    /// Pro-class image models: 1K/2K/4K (no 512px).
    static let proImageGenerationModelIDs: Set<String> = [
        "gemini-3-pro-image",
        "gemini-3-pro-image-preview",
    ]

    /// Flash-class image models that accept the Nano Banana 2 aspect-ratio set.
    /// All members accept 512px + 1K/2K/4K unless also listed in
    /// `imageModelsWithout512pxModelIDs`.
    static let flashImageGenerationModelIDs: Set<String> = [
        "gemini-nano-banana-3",
        "gemini-nano-banana-2.1",
        "gemini-3.1-flash-image",
        "gemini-3.1-flash-image-preview",
        "gemini-3.1-flash-lite-image",
    ]

    /// Flash-class image models documented with 1K/2K/4K sizes only (no 512px).
    /// Nano Banana 2.1 (ai.google.dev image-generation table, 2026-10-06) lists
    /// 1K/2K/4K columns only.
    static let imageModelsWithout512pxModelIDs: Set<String> = [
        "gemini-nano-banana-3",
        "gemini-nano-banana-2.1",
    ]

    /// Image models that support 8K output (`imageSize: "8K"`, ~67 MP).
    /// Nano Banana 3 (GA 2026-12-08) adds 8K alongside 1K/2K/4K.
    static let imageModelsWith8KModelIDs: Set<String> = [
        "gemini-nano-banana-3",
    ]

    /// Exact image model IDs whose `seed` generation field is documented
    /// unsupported. Nano Banana 2.1 (Vertex model page, GA 2026-10-06):
    /// seed/topK/logprobs/temperature/topP "aren't supported ... Setting any of
    /// these parameters returns an API error". Other image models accept seed.
    static let imageSeedUnsupportedModelIDs: Set<String> = [
        "gemini-nano-banana-3",
        "gemini-nano-banana-2.1",
    ]

    /// Exact image model IDs that reject or break on `maxOutputTokens` /
    /// `max_output_tokens` (`gemini-nano-banana-3` returns HTTP 400
    /// "max_output_tokens is not supported for this model."; Google AI
    /// Developers Forum + Firebase AI Logic docs also advise omitting
    /// `maxOutputTokens` on `gemini-nano-banana-2.1`).
    static let maxOutputTokensUnsupportedModelIDs: Set<String> = [
        "gemini-nano-banana-3",
        "gemini-nano-banana-2.1",
    ]

    /// Flash-Lite Image is 1K-only (docs: 1024px).
    static let flashLiteImageGenerationModelIDs: Set<String> = [
        "gemini-3.1-flash-lite-image",
    ]

    /// Gemini 2.5 text-only models (lowercased). Used to suppress certain
    /// VertexAI generation config fields (e.g., `thinkingLevel`).
    static let gemini25TextModelIDs: Set<String> = [
        "gemini-2.5",
        "gemini-2.5-pro",
        "gemini-2.5-flash",
        "gemini-2.5-flash-lite",
    ]

    /// Models that accept native PDF via `inlineData` (lowercased).
    /// Gemini 3 & 4 family models, plus Gemini 2.5 text models for Vertex.
    static let nativePDFModelIDs: Set<String> = [
        "gemini-helium",
        "gemini-helium-cyber-permissive",
        "gemini-4-neon",
        "gemini-4-argon",
        "gemini-4-argon-cyber-permissive",
        "gemini-4-carbon",
        "gemini-4-carbon-cyber-permissive",
        "gemini-4-hydrogen",
        "gemini-3",
        "gemini-3-pro",
        "gemini-3-pro-preview",
        "gemini-3.1-pro-preview",
        "gemini-nano-banana-3",
        "gemini-nano-banana-2.1",
        "gemini-3-flash-preview",
        "gemini-3.1-flash-image",
        "gemini-3.1-flash-image-preview",
        "gemini-3.1-flash-lite-preview",
        "gemini-3.1-flash-lite",
        "gemini-3.5-flash",
        "gemini-3.5-flash-lite",
        "gemini-3.6-flash",
        "gemini-3.7-flash",
        "gemini-3.8-flash",
        "gemini-3.8-flash-preview",
    ]

    /// Extended native PDF set for Vertex AI, which also supports Gemini 2.5 family.
    static let vertexNativePDFModelIDs: Set<String> = {
        nativePDFModelIDs.union(gemini25TextModelIDs)
    }()

    // MARK: - Query Helpers

    static func isKnownModel(_ modelID: String) -> Bool {
        knownModelIDs.contains(modelID.lowercased())
    }

    static func isGemini4Model(_ modelID: String) -> Bool {
        gemini4ModelIDs.contains(modelID.lowercased())
    }

    static func isGemini3Model(_ modelID: String) -> Bool {
        gemini3ModelIDs.contains(modelID.lowercased())
    }

    static func isImageGenerationModel(_ modelID: String) -> Bool {
        imageGenerationModelIDs.contains(modelID.lowercased())
    }

    static func isProImageGenerationModel(_ modelID: String) -> Bool {
        proImageGenerationModelIDs.contains(modelID.lowercased())
    }

    static func isFlashImageGenerationModel(_ modelID: String) -> Bool {
        flashImageGenerationModelIDs.contains(modelID.lowercased())
    }

    static func isFlashLiteImageGenerationModel(_ modelID: String) -> Bool {
        flashLiteImageGenerationModelIDs.contains(modelID.lowercased())
    }

    static func isGemini25TextModel(_ modelID: String) -> Bool {
        gemini25TextModelIDs.contains(modelID.lowercased())
    }

    static func supportsNativePDF(_ modelID: String) -> Bool {
        nativePDFModelIDs.contains(modelID.lowercased())
    }

    static func supportsVertexNativePDF(_ modelID: String) -> Bool {
        vertexNativePDFModelIDs.contains(modelID.lowercased())
    }

    /// Whether the model accepts custom sampling (`temperature` / `topP` / `topK`).
    /// When false, omit those fields so defaults apply (custom values are ignored or deprecated).
    /// Path-qualified IDs (`models/...`, `publishers/google/models/...`) are canonicalized first,
    /// which also covers the gateway prefixes (`google/...`, `google-ai-studio/...`,
    /// `google-vertex-ai/google/...`) so proxied requests suppress the same fields.
    static func supportsCustomSamplingParameters(_ modelID: String) -> Bool {
        !customSamplingUnsupportedModelIDs.contains(canonicalTerminalModelID(modelID))
    }

    /// Whether the image model accepts a `seed` generation field.
    /// Path-qualified IDs are canonicalized first (same forms as sampling above).
    static func supportsImageSeed(_ modelID: String) -> Bool {
        !imageSeedUnsupportedModelIDs.contains(canonicalTerminalModelID(modelID))
    }

    /// Whether the model accepts `maxOutputTokens` / `max_tokens`.
    /// Path-qualified and gateway-prefixed IDs are canonicalized first.
    static func supportsMaxOutputTokens(_ modelID: String) -> Bool {
        !maxOutputTokensUnsupportedModelIDs.contains(canonicalTerminalModelID(modelID))
    }

    static func supportsExplicitContextCaching(_ modelID: String) -> Bool {
        let canonical = canonicalTerminalModelID(modelID)
        return canonical != "gemini-helium"
            && canonical != "gemini-helium-cyber-permissive"
            && canonical != "gemini-4-neon"
            && canonical != "gemini-nano-banana-3"
            && canonical != "gemini-nano-banana-2.1"
    }

    /// Terminal model ID from path-qualified forms used by Gemini/Vertex routing.
    static func canonicalTerminalModelID(_ modelID: String) -> String {
        let trimmed = modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }

        let segments = trimmed
            .split(separator: "/")
            .map { String($0) }
            .filter { !$0.isEmpty }
        guard !segments.isEmpty else { return trimmed.lowercased() }

        if let modelsIndex = segments.lastIndex(where: { $0.caseInsensitiveCompare("models") == .orderedSame }),
           modelsIndex < segments.index(before: segments.endIndex) {
            return segments[segments.index(after: modelsIndex)].lowercased()
        }

        return (segments.last ?? trimmed).lowercased()
    }

    /// Maps a `ReasoningEffort` to a Google thinking level string.
    /// Shared by both GeminiAdapter and VertexAIAdapter.
    static func mapEffortToThinkingLevel(
        _ effort: ReasoningEffort,
        for providerType: ProviderType,
        modelID: String
    ) -> String {
        let supportedEfforts = ModelCapabilityRegistry.supportedReasoningEfforts(
            for: providerType,
            modelID: modelID
        )
        let supportsMinimal = supportedEfforts.contains(.minimal)
        let supportsMedium = supportedEfforts.contains(.medium)
        let supportsXHigh = supportedEfforts.contains(.xhigh)

        switch effort {
        case .none, .minimal:
            return supportsMinimal ? "MINIMAL" : "LOW"
        case .low:
            return "LOW"
        case .medium:
            return supportsMedium ? "MEDIUM" : "HIGH"
        case .high:
            return "HIGH"
        case .xhigh, .max:
            return supportsXHigh ? "XHIGH" : "HIGH"
        }
    }

    /// Returns the default thinking level when reasoning is off.
    static func defaultThinkingLevelWhenOff(
        for providerType: ProviderType,
        modelID: String
    ) -> String {
        let supportsMinimal = ModelCapabilityRegistry.supportedReasoningEfforts(
            for: providerType,
            modelID: modelID
        ).contains(.minimal)
        return supportsMinimal ? "MINIMAL" : "LOW"
    }

}
