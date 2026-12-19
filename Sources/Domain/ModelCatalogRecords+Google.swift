import Foundation

// MARK: - Gemini, Vertex AI & OpenRouter Records

extension ModelCatalog {

    // MARK: Shared Veo Video-Generation Records

    /// Veo model records shared between the Gemini (AI Studio) and Vertex AI catalogs.
    /// Veo 3.0 / 2.0 `*-001` IDs were shut down 2026-06-30 (docs deprecations page);
    /// keep catalog-only recognition for persisted conversations. Prefer 3.1 previews.
    private static let veoVideoRecords: [Record] = [
        Record(id: "veo-3.1-generate-preview", displayName: "Veo 3.1 (Preview)",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "veo-3.1-fast-generate-preview", displayName: "Veo 3.1 Fast (Preview)",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "veo-3.1-lite-generate-preview", displayName: "Veo 3.1 Lite (Preview)",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Catalog aliases / legacy discovery IDs
        Record(id: "veo-2", displayName: "Veo 2",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "veo-3", displayName: "Veo 3",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Shut down 2026-06-30 — recognized for legacy data only
        Record(id: "veo-3.0-generate-001", displayName: "Veo 3 (Retired)",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "veo-3.0-fast-generate-001", displayName: "Veo 3 Fast (Retired)",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "veo-2.0-generate-001", displayName: "Veo 2 (Retired)",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
    ]

    // Gemini Omni Flash (AI Studio / Gemini API only). Interactions API, not Veo
    // `:predictLongRunning`. Verified 2026-08-28:
    // https://ai.google.dev/gemini-api/docs/models/gemini-omni-flash
    // https://ai.google.dev/gemini-api/docs/omni
    // https://ai.google.dev/gemini-api/docs/models
    // Output is video (3–10s, 360p/720p/1080p/4K). Do not claim `.videoInput`
    // (media-generation records keep that bit off). Vertex AI generative-ai does
    // not publish these IDs — Gemini Enterprise Agent Platform slugs are a
    // different product surface.
    private static let geminiOmniVideoRecords: [Record] = [
        // aistudio.google.com/docs/models/gemini-omni-flash, released 2026-11-05.
        // Interactions video generation/editing, 3–15 seconds (interpolation/extension: 3–10).
        Record(id: "gemini-omni-1.2-flash", displayName: "Gemini Omni 1.2 Flash",
               capabilities: [.videoGeneration],
               contextWindow: 131_072,
               maxOutputTokens: 65_536,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),

        Record(id: "gemini-omni-1.1-flash", displayName: "Gemini Omni Flash",
               capabilities: [.videoGeneration],
               contextWindow: 1_048_576,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Preview predecessor (2026-06-30). Still listed on the model card;
        // Interactions shape for this exact ID is not re-verified — catalog only.
        Record(id: "gemini-omni-flash-preview", displayName: "Gemini Omni Flash (Preview)",
               capabilities: [.videoGeneration],
               contextWindow: 1_048_576,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
    ]


    // MARK: Gemini (AI Studio)

    // Seed list verified against ai.google.dev/gemini-api/docs/models + deprecations
    // (2026-07-15). Shut-down previews stay catalog-only for legacy persisted chats.
    //
    // `.videoInput`: every text model here takes video. `GeminiContentTranslation` has
    // always emitted `.video` parts as `inlineData`, so this was working while the catalog
    // said otherwise — the missing claim only suppressed the UI affordances (remote video
    // URL input, composer help text). Verified live 2026-08-22 against `:generateContent`
    // with a four-segment colour clip: 3.7-flash, 3.6-flash, 3.5-flash, 3.5-flash-lite,
    // 3.1-flash-lite, 3.1-flash-lite-preview, 3.1-pro-preview, 3-flash-preview, 2.5-pro,
    // 2.5-flash, 2.5-flash-lite, gemma-4-31b-it and gemma-4-26b-a4b-it all returned the
    // colours in order. The remaining IDs (gemini-3, gemini-3-pro, gemini-2.5,
    // gemini-3-pro-preview) 404 on AI Studio — they are carried for persisted chats and
    // claim video on Google's documented family behaviour, not a probe.
    //
    // Image-generation records are deliberately excluded: `supportsVideoInput` is gated off
    // whenever a media-generation control is active, so the claim would be dead weight.
    static let geminiRecords: [Record] = [
        // Seeded — live stable / current preview IDs only
        // Gemini Helium (GA 2026-12-18, aistudio.google.com/docs/models/gemini-helium):
        // 1,048,576 unified context / 65,536 synchronous output; text/image/video/audio/PDF;
        // thinkingLevel minimal|low|medium|high(default)|xhigh; implicit caching only;
        // custom temperature/topP/topK omitted via GeminiModelConstants.
        Record(id: "gemini-helium", displayName: "Gemini Helium",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.minimal, .low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: true),
        // Gemini 4 Argon (GA 2026-10-08, ai.google.dev/gemini-api/docs/models/gemini-4-argon):
        // 1,048,576 input / 65,536 output; text/image/video/audio/PDF input;
        // thinkingLevel low/medium/high (default medium; thinkingBudget is NOT
        // supported and returns HTTP 400); custom temperature/topP are NOT
        // supported (omitted by GeminiModelConstants.customSamplingUnsupportedModelIDs).
        Record(id: "gemini-4-argon", displayName: "Gemini 4 Argon",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: true),
        // Gemini 4 Neon supports 65,536 tokens per synchronous response. Longer
        // decodes require a continuation token and multiple response segments.
        Record(id: "gemini-4-neon", displayName: "Gemini 4 Neon",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: true),
        // Gemini 4 Carbon (GA 2026-11-10, ai.google.dev/gemini-api/docs/models/gemini-4-carbon
        // + Vertex release notes 2026-11-10): same 1,048,576 unified envelope as Argon;
        // single foreground segment emits up to 65,536 output tokens (long decodes can
        // extend toward the unified limit). thinkingLevel LOW/MEDIUM(default)/HIGH —
        // `thinking_budget` and MINIMAL return HTTP 400; custom temperature/topP/topK
        // are ignored (GeminiModelConstants.customSamplingUnsupportedModelIDs).
        // Implicit caching only; no Live API, no image generation.
        Record(id: "gemini-4-carbon", displayName: "Gemini 4 Carbon",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: true),
        // Gemini 4 Hydrogen (GA 2026-11-12, ai.google.dev changelog + Vertex release
        // notes 2026-11-12): short-term GA release, same 1,048,576 unified envelope
        // and 65,536 per-segment output cap as Carbon. thinkingLevel
        // LOW/MEDIUM/HIGH(default)/XHIGH — `thinking_budget` and MINIMAL return
        // HTTP 400; custom sampling parameters are ignored. Implicit caching only.
        Record(id: "gemini-4-hydrogen", displayName: "Gemini 4 Hydrogen",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.1-pro-preview", displayName: "Gemini 3.1 Pro (Preview)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3-pro-image", displayName: "Gemini 3 Pro Image",
               capabilities: [.streaming, .vision, .reasoning, .imageGeneration],
               contextWindow: 65_536,
               maxOutputTokens: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.1-flash-image", displayName: "Gemini 3.1 Flash Image",
               capabilities: [.streaming, .vision, .reasoning, .nativePDF, .imageGeneration],
               contextWindow: 131_072,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: true, isSeeded: true),
        // GA 2026-12-08. Docs: 131_072 input / 65_536 output; thinking
        // minimal|medium|high (default medium); image sizes 1K/2K/4K/8K (no 512px);
        // no function calling on the image surface.
        Record(id: "gemini-nano-banana-3", displayName: "Gemini Nano Banana 3",
               capabilities: [.streaming, .vision, .reasoning, .nativePDF, .imageGeneration],
               contextWindow: 131_072,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.minimal, .medium, .high]),
               isFullySupported: true, isSeeded: true),
        // GA 2026-10-06. Docs: 131_072 input / 32_768 output; thinking
        // minimal|medium|high (default medium); image sizes 1K/2K/4K (no 512px);
        // no function calling on the image surface.
        Record(id: "gemini-nano-banana-2.1", displayName: "Gemini Nano Banana 2.1",
               capabilities: [.streaming, .vision, .reasoning, .nativePDF, .imageGeneration],
               contextWindow: 131_072,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.minimal, .medium, .high]),
               isFullySupported: true, isSeeded: true),
        // Docs: 65_536 input / 4_096 output; thinking minimal|high; image size 1K only.
        Record(id: "gemini-3.1-flash-lite-image", displayName: "Gemini 3.1 Flash-Lite Image",
               capabilities: [.streaming, .vision, .reasoning, .imageGeneration],
               contextWindow: 65_536,
               maxOutputTokens: 4_096,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3-flash-preview", displayName: "Gemini 3 Flash (Preview)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: true),
        // Gemini 3.8 Flash (2026-09). Thinking is LOW/MEDIUM/HIGH — MINIMAL is rejected by the API.
        Record(id: "gemini-3.8-flash", displayName: "Gemini 3.8 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // GA 2026-08-13. Thinking is LOW/MEDIUM/HIGH — MINIMAL is rejected by the API.
        Record(id: "gemini-3.7-flash", displayName: "Gemini 3.7 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.6-flash", displayName: "Gemini 3.6 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.5-flash", displayName: "Gemini 3.5 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.5-flash-lite", displayName: "Gemini 3.5 Flash-Lite",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.1-flash-lite", displayName: "Gemini 3.1 Flash-Lite",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-2.5-flash-image", displayName: "Gemini 2.5 Flash Image",
               capabilities: [.streaming, .vision, .imageGeneration],
               contextWindow: 65_536,
               maxOutputTokens: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Gemini 2.5 text on AI Studio: vision yes, `.nativePDF` no. The Gemini
        // adapter's nativePDFModelIDs is Gemini 3-only, so offering Native here
        // would send a filename stub. Vertex keeps `.nativePDF` for the same IDs
        // because that adapter can inline application/pdf.
        Record(id: "gemini-2.5-pro", displayName: "Gemini 2.5 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_535,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 2048),
               isFullySupported: true, isSeeded: false),
        Record(id: "gemini-2.5", displayName: "Gemini 2.5",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 2048),
               isFullySupported: true, isSeeded: false),
        Record(id: "gemini-2.5-flash", displayName: "Gemini 2.5 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_535,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 2048),
               isFullySupported: true, isSeeded: false),
        Record(id: "gemini-2.5-flash-lite", displayName: "Gemini 2.5 Flash Lite",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_535,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 2048),
               isFullySupported: true, isSeeded: false),
        // Catalog-only — shut-down previews (still resolve for persisted model IDs)
        Record(id: "gemini-3-pro-preview", displayName: "Gemini 3 Pro (Preview, Retired)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: false, isSeeded: false),
        Record(id: "gemini-3-pro-image-preview", displayName: "Gemini 3 Pro Image (Preview, Retired)",
               capabilities: [.streaming, .vision, .reasoning, .imageGeneration],
               contextWindow: 65_536,
               maxOutputTokens: 32_768,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "gemini-3.1-flash-image-preview", displayName: "Gemini 3.1 Flash Image (Preview, Retired)",
               capabilities: [.streaming, .vision, .reasoning, .nativePDF, .imageGeneration],
               contextWindow: 131_072,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: false, isSeeded: false),
        Record(id: "gemini-3.1-flash-lite-preview", displayName: "Gemini 3.1 Flash-Lite (Preview, Retired)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: false, isSeeded: false),
        Record(id: "gemini-3", displayName: "Gemini 3",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "gemini-3-pro", displayName: "Gemini 3 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: false, isSeeded: false),
        Record(id: "gemma-4-31b-it", displayName: "Gemma 4 31B",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "gemma-4-26b-a4b-it", displayName: "Gemma 4 26B A4B",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // Catalog-only — Gemini 3.8 Live (2026-09-15 changelog) are audio-to-audio
        // models served over the Live API (WebSocket realtime sessions), not
        // `generateContent`. Jin's Gemini adapter has no Live-API transport, so
        // these stay catalog-only to resolve metadata for fetched/persisted IDs.
        // Context window is unpublished; the conservative sentinel applies.
        Record(id: "gemini-3.8-live", displayName: "Gemini 3.8 Live",
               capabilities: [.audio],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "gemini-3.8-live-extended-thinking", displayName: "Gemini 3.8 Live (Extended Thinking)",
               capabilities: [.audio, .reasoning],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        // Gemini 3.8 Flash TTS pair (GA 2026-09-22, ai.google.dev changelog):
        // text-to-speech models that return synthesized audio, not chat text.
        // Jin's Gemini adapter speaks generateContent text/image; there is no
        // TTS surface, so these stay catalog-only for fetched/persisted IDs.
        // Context windows are unpublished for TTS; conservative sentinel.
        Record(id: "gemini-3.8-flash-tts", displayName: "Gemini 3.8 Flash TTS",
               capabilities: [.audio],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "gemini-3.8-flash-lite-tts", displayName: "Gemini 3.8 Flash-Lite TTS",
               capabilities: [.audio],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
    ] + geminiOmniVideoRecords + veoVideoRecords

    // MARK: Vertex AI

    // `.videoInput` mirrors `geminiRecords`: `VertexAIMessageTranslation` routes `.video`
    // through the same `GoogleModelConstants.inlineDataPart` helper as the AI Studio
    // adapter, so the wire shape is byte-identical to the one probed there, and Vertex
    // documents video input for the whole Gemini line. This table is claimed on that basis
    // (no Vertex credentials on hand to probe); if a Vertex Gemini model ever rejects
    // `inlineData` video, drop the claim on that record rather than the whole table.
    static let vertexAIRecords: [Record] = [
        // NOTE (2026-09-22): Vertex lists Anthropic partner model `claude-opus-5-5`,
        // but Jin's Vertex adapter only speaks the Gemini `generateContent` API —
        // there is no `:rawPredict` Anthropic Messages path, so it is intentionally
        // absent from this table (blocked-adapter). The same holds for
        // `claude-sonnet-5-5` (GA 2026-09-28), `claude-haiku-5-5` (GA 2026-10-07,
        // partner card: text/image/PDF in, 1,000,000 / 128,000), the Meta partner
        // model `meta/muse-spark-1.3` (Preview 2026-09-24) and the Live-API-only
        // `gemini-3.8-live` (GA 2026-09-24, chat completions / Interactions
        // "Not supported").
        // Seeded — live stable / current preview IDs only
        // Gemini 4 Argon (GA 2026-10-08, docs.cloud.google.com/vertex-ai/generative-ai/docs/models/gemini/4-argon):
        // 1,048,576 input / 65,536 output; text/image/video/audio/PDF input;
        // thinkingLevel low/medium/high (default medium; thinkingBudget is NOT
        // supported and returns HTTP 400).
        Record(id: "gemini-4-argon", displayName: "Gemini 4 Argon",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: true),
        // Vertex GA, December 18, 2026 (docs.cloud.google.com/gemini/platform/models/gemini/helium).
        // Same 1,048,576 / 65,536 synchronous envelope and minimal..xhigh thinking levels (default high).
        Record(id: "gemini-helium", displayName: "Gemini Helium",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.minimal, .low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: true),
        // Vertex GA, November 18. The verified-enterprise model uses the same
        // single-segment output limit on GenerateContent.
        Record(id: "gemini-4-neon", displayName: "Gemini 4 Neon",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: true),
        // Gemini 4 Argon Cyber Permissive (GA 2026-10-08, Vertex-only allowlisted
        // model: docs.cloud.google.com/vertex-ai/generative-ai/docs/models/gemini/4-argon-cyber-permissive):
        // Same 1,048,576 / 65,536 envelope, multimodal inputs, and tool support
        // (Google Search, Code execution, Function calling, URL context) as
        // gemini-4-argon, with default thinkingLevel HIGH (low/medium/high).
        // Vertex-only ID — do not mirror into geminiRecords; isSeeded stays false
        // because the model is allowlist-gated upstream.
        Record(id: "gemini-4-argon-cyber-permissive", displayName: "Gemini 4 Argon Cyber Permissive",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Gemini 4 Carbon (GA 2026-11-10, Vertex release notes +
        // docs.cloud.google.com/gemini-enterprise-agent-platform/models/gemini/4-carbon):
        // same 1,048,576 unified envelope and 65,536 per-segment output cap as Argon;
        // thinkingLevel LOW/MEDIUM(default)/HIGH — `thinking_budget`/MINIMAL 400;
        // custom sampling ignored; implicit caching only. Verified-enterprise
        // gated upstream like Argon — keep seeded so the picker stays honest.
        Record(id: "gemini-4-carbon", displayName: "Gemini 4 Carbon",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: true),
        // Gemini 4 Carbon Cyber Permissive (GA 2026-11-10, same Vertex model page's
        // `#cyber` anchor): identical envelope and tool surface as gemini-4-carbon,
        // default thinkingLevel HIGH (low/medium/high). Vertex-only allowlisted ID —
        // do not mirror into geminiRecords; isSeeded stays false.
        Record(id: "gemini-4-carbon-cyber-permissive", displayName: "Gemini 4 Carbon Cyber Permissive",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Gemini 4 Hydrogen (GA 2026-11-12, Vertex release notes +
        // models/gemini/4-hydrogen): short-term GA release, same envelope; thinking
        // LOW/MEDIUM/HIGH(default)/XHIGH — `thinking_budget`/MINIMAL 400; custom
        // sampling ignored; implicit caching only.
        Record(id: "gemini-4-hydrogen", displayName: "Gemini 4 Hydrogen",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.1-pro-preview", displayName: "Gemini 3.1 Pro (Preview)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3-pro-image", displayName: "Gemini 3 Pro Image",
               capabilities: [.streaming, .vision, .reasoning, .imageGeneration],
               contextWindow: 65_536,
               maxOutputTokens: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.1-flash-image", displayName: "Gemini 3.1 Flash Image",
               capabilities: [.streaming, .vision, .reasoning, .nativePDF, .imageGeneration],
               contextWindow: 131_072,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: true, isSeeded: true),
        // GA 2026-12-08 on Vertex (same ID as Gemini API, global endpoint).
        // 131_072 / 65_536; thinking minimal|medium|high (default medium);
        // image sizes 1K/2K/4K/8K (no 512px).
        Record(id: "gemini-nano-banana-3", displayName: "Gemini Nano Banana 3",
               capabilities: [.streaming, .vision, .reasoning, .nativePDF, .imageGeneration],
               contextWindow: 131_072,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.minimal, .medium, .high]),
               isFullySupported: true, isSeeded: true),
        // GA 2026-10-06 on Vertex (same ID as Gemini API). Thinking
        // minimal|medium|high (default medium); image sizes 1K/2K/4K (no 512px).
        Record(id: "gemini-nano-banana-2.1", displayName: "Gemini Nano Banana 2.1",
               capabilities: [.streaming, .vision, .reasoning, .nativePDF, .imageGeneration],
               contextWindow: 131_072,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.minimal, .medium, .high]),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3-flash-preview", displayName: "Gemini 3 Flash (Preview)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Gemini 3.8 Flash (2026-09). Thinking is LOW/MEDIUM/HIGH — MINIMAL is rejected by the API.
        Record(id: "gemini-3.8-flash", displayName: "Gemini 3.8 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        // Gemini 3.8 Flash Cyber (Vertex model page, GA 2026-09-16): allowlisted
        // security-focused 3.8 Flash variant. Same 1,048,576 / 65,536 envelope and
        // multimodal input as gemini-3.8-flash; thinking is LOW/MEDIUM/HIGH.
        // Vertex-only ID — do not mirror into geminiRecords. .codeExecution is not
        // claimed: the Cyber model page does not list the code-execution tool.
        // isSeeded stays false — the model is allowlist-gated upstream.
        Record(id: "gemini-3.8-flash-cyber", displayName: "Gemini 3.8 Flash Cyber",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // GA 2026-08-13. Thinking is LOW/MEDIUM/HIGH — MINIMAL is rejected by the API.
        Record(id: "gemini-3.7-flash", displayName: "Gemini 3.7 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.6-flash", displayName: "Gemini 3.6 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.5-flash", displayName: "Gemini 3.5 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.5-flash-lite", displayName: "Gemini 3.5 Flash-Lite",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-3.1-flash-lite", displayName: "Gemini 3.1 Flash-Lite",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-2.5-pro", displayName: "Gemini 2.5 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_535,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 2048),
               isFullySupported: true, isSeeded: true),
        Record(id: "gemini-2.5-flash-image", displayName: "Gemini 2.5 Flash Image",
               capabilities: [.streaming, .vision, .imageGeneration],
               contextWindow: 32_768,
               maxOutputTokens: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: true),
        // Catalog-only — shut-down previews + live non-seeded 2.5 text
        Record(id: "gemini-3-pro-preview", displayName: "Gemini 3 Pro (Preview, Retired)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: false, isSeeded: false),
        Record(id: "gemini-3-pro-image-preview", displayName: "Gemini 3 Pro Image (Preview, Retired)",
               capabilities: [.streaming, .vision, .reasoning, .imageGeneration],
               contextWindow: 65_536,
               maxOutputTokens: 32_768,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "gemini-3.1-flash-image-preview", displayName: "Gemini 3.1 Flash Image (Preview, Retired)",
               capabilities: [.streaming, .vision, .reasoning, .nativePDF, .imageGeneration],
               contextWindow: 131_072,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: false, isSeeded: false),
        Record(id: "gemini-3.1-flash-lite-preview", displayName: "Gemini 3.1 Flash-Lite (Preview, Retired)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: false, isSeeded: false),
        Record(id: "gemini-3", displayName: "Gemini 3",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "gemini-3-pro", displayName: "Gemini 3 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: false, isSeeded: false),
        Record(id: "gemini-2.5", displayName: "Gemini 2.5",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 2048),
               isFullySupported: true, isSeeded: false),
        Record(id: "gemini-2.5-flash", displayName: "Gemini 2.5 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_535,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 2048),
               isFullySupported: true, isSeeded: false),
        Record(id: "gemini-2.5-flash-lite", displayName: "Gemini 2.5 Flash Lite",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_535,
               reasoningConfig: ModelReasoningConfig(type: .budget, defaultBudget: 2048),
               isFullySupported: true, isSeeded: false),
    ] + veoVideoRecords

    // MARK: OpenRouter

    // `.videoInput` policy for this table (and for `opencodeGoRecords`, which shares the
    // same `openAIInputVideoPart` wire shape):
    //
    // OpenRouter's `architecture.input_modalities` listing `video` is NOT sufficient — it
    // describes the model, not what this gateway's upstream will accept. `stealth/ox-alpha`
    // advertises video and answers `400 Provider returned error` for it. Claim `.videoInput`
    // only after a live POST of
    // `{"type":"video_url","video_url":{"url":"data:video/mp4;base64,…"}}` (OpenRouter's
    // documented shape, and exactly what `openAIInputVideoPart` builds) comes back
    // describing the clip's actual frames. "200 with a plausible answer" is not enough
    // either: probe with a synthetic clip whose ground truth you know — a model that only
    // received the prompt will confabulate or say it sees nothing.
    //
    // Every `.videoInput` below was verified that way on 2026-08-22 with a four-segment
    // red/yellow/blue/black clip. Models that are colour-approximate but clearly reading
    // frames (they report the crossfade colours — orange/olive) count as reading.
    static let openRouterRecords: [Record] = [
        // OpenRouter chat inventory (live /api/v1/models, 2026-11-20 through 2026-11-26).
        Record(id: "inclusionai/lingsante-3.1-air-vl", displayName: "inclusionAI: LingSante 3.1 Air VL",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 131_072,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "upstage/solar-pro-4-contributor", displayName: "Upstage: Solar Pro 4 Contributor",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 524_288,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.none, .minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "upstage/solar-mini-4-5", displayName: "Upstage: Solar Mini 4.5 (Preview)",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 524_288,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.none, .minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // `video` is advertised in input_modalities but not claimed without a live video probe.
        Record(id: "xiaomi/mimo-v2.6-flash-mopd", displayName: "Xiaomi: MiMo-V2.6-Flash-MOPD",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "thinkingmachines/inkling-2-mini", displayName: "Thinking Machines: Inkling 2 Mini",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .minimal, .low, .medium, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "radixark/daisyrose-27b", displayName: "RadixArk: DaisyRose 27B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 235_929,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .xhigh,
                   supportedEfforts: [.none, .low, .medium, .xhigh]),
               isFullySupported: true, isSeeded: false),
        Record(id: "mistralai/pixtral-large-2502", displayName: "Mistral: Pixtral Large 2502",
               capabilities: [.streaming, .vision],
               contextWindow: 128_000,
               maxOutputTokens: 102_400,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // OpenRouter chat inventory and serving endpoints (2026-11-18).
        // Live /api/v1/models (2026-12-18): 1M / 65,536 synchronous output;
        // text+image+file+audio+video->text (`.videoInput` withheld until live-probed on OR).
        Record(id: "google/gemini-helium", displayName: "Google: Gemini Helium",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.minimal, .low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-helium:batch", displayName: "Google: Gemini Helium (batch)",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.minimal, .low, .medium, .high, .xhigh]),
               isFullySupported: false, isSeeded: false),
        // Mistral 5 Flash / Nano (live /api/v1/models 2026-12-17): 1M / 256K,
        // text+image, tools, always-on low/high/max (default high). Temperature omitted on OR.
        Record(id: "mistralai/mistral-5-flash", displayName: "Mistral: Mistral 5 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "mistralai/mistral-5-nano", displayName: "Mistral: Mistral 5 Nano",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // DeepSeek V4.1 Flash 1214 (live /api/v1/models 2026-12-14):
        // text+image, tools, cache read pricing, reasoning none/low/high/max (default high).
        Record(id: "deepseek/deepseek-v4.1-flash-1214", displayName: "DeepSeek: DeepSeek V4.1 Flash 1214",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek/deepseek-v4.1-flash-1214:tee", displayName: "DeepSeek: DeepSeek V4.1 Flash 1214 (TEE)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 393_216,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek/deepseek-v4.1-flash-1214:batch", displayName: "DeepSeek: DeepSeek V4.1 Flash 1214 (batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: false, isSeeded: false),
        // Nex AGI: Nex-IC (live /api/v1/models 2026-12-17): 262,144 / 235,929, text+image, toggle reasoning.
        Record(id: "nex-agi/nex-ic", displayName: "Nex AGI: Nex-IC",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 235_929,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Google: Lyria 4 (live /api/v1/models 2026-12-15): audio+text music model, catalog-only
        // because Jin's OpenRouter chat surface does not handle audio generation output.
        Record(id: "google/lyria-4", displayName: "Google: Lyria 4",
               capabilities: [.streaming, .audio],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        // OpenRouter's dedicated /videos/models inventory (2026-12-19):
        Record(id: "meta/muse-video-2", displayName: "Meta: Muse Video 2",
               capabilities: [.videoGeneration], contextWindow: 0, reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "bytedance/seedance-2.6", displayName: "ByteDance: Seedance 2.6",
               capabilities: [.videoGeneration], contextWindow: 0, reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-4-neon", displayName: "Google: Gemini 4 Neon",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .audio],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium, supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        // OpenRouter's dedicated /videos/models inventory.
        Record(id: "black-forest-labs/flux-3-1-video", displayName: "Black Forest Labs: FLUX 3.1 Video",
               capabilities: [.videoGeneration], contextWindow: 0, reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "alibaba/happywan", displayName: "Alibaba: HappyWan",
               capabilities: [.videoGeneration], contextWindow: 0, reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "alibaba/happywan-prime", displayName: "Alibaba: HappyWan Prime",
               capabilities: [.videoGeneration], contextWindow: 0, reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "bytedance/seedance-2.5-flash", displayName: "ByteDance: Seedance 2.5 Flash",
               capabilities: [.videoGeneration],
               contextWindow: 0,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // OpenRouter publishes audio input on the chat route. Batch is /batches only.
        Record(id: "openai/gpt-6.3-astra", displayName: "OpenAI: GPT-6.3 Astra",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .audio],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6.3-astra:batch", displayName: "OpenAI: GPT-6.3 Astra (Batch)",
               capabilities: [],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        // OpenRouter /api/v1/models (2026-11-18). Pro is routed by its own ID.
        Record(id: "openai/gpt-6.2-astra", displayName: "OpenAI: GPT-6.2 Astra",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6.2-astra-pro", displayName: "OpenAI: GPT-6.2 Astra Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6.2-sol", displayName: "OpenAI: GPT-6.2 Sol",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6.2-sol-pro", displayName: "OpenAI: GPT-6.2 Sol Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // The batch twins only advertise /api/v1/batches.
        Record(id: "openai/gpt-6.2-astra:batch", displayName: "OpenAI: GPT-6.2 Astra (Batch)",
               capabilities: [],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "openai/gpt-6.2-astra-pro:batch", displayName: "OpenAI: GPT-6.2 Astra Pro (Batch)",
               capabilities: [],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "openai/gpt-6.2-sol:batch", displayName: "OpenAI: GPT-6.2 Sol (Batch)",
               capabilities: [],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "openai/gpt-6.2-sol-pro:batch", displayName: "OpenAI: GPT-6.2 Sol Pro (Batch)",
               capabilities: [],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "tencent/hy4-flash", displayName: "Tencent: Hy4 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "qwen/qwen4-max", displayName: "Qwen: Qwen4 Max",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.none, .low, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        // Live /api/v1/models (2026-12-08): 1M context / 65,536 max output, text+image+video
        // (videoInput withheld until live-probed).
        Record(id: "qwen/qwen4-35b-a3b", displayName: "Qwen: Qwen4 35B A3B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.none, .low, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        Record(id: "qwen/qwen4-35b-a3b:tee", displayName: "Qwen: Qwen4 35B A3B (TEE)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.none, .low, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        // Official live /models, verified 2026-11-10. Limits and effort bands belong to this gateway.
        Record(id: "thinkingmachines/inkling-2-small:free", displayName: "Thinking Machines: Inkling 2 Small (free)",
               capabilities: [.streaming, .toolCalling, .reasoning, .vision],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high, supportedEfforts: [.minimal, .low, .medium, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "anthropic/claude-fable-5.2", displayName: "Anthropic: Claude Fable 5.2",
               capabilities: [.streaming, .toolCalling, .reasoning, .vision, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high, supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Video is advertised, but stays disabled until the required gateway video probe.
        Record(id: "meta/muse-ember", displayName: "Meta: Muse Ember",
               capabilities: [.streaming, .toolCalling, .reasoning, .audio, .vision, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max, supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Live /api/v1/models (2026-12-08): 1M context / 524,288 max output,
        // text+image+file+audio+video -> text (videoInput withheld until live-probed).
        Record(id: "meta/muse-ember-1.1:free", displayName: "Meta: Muse Ember 1.1 (free)",
               capabilities: [.streaming, .toolCalling, .reasoning, .audio, .vision],
               contextWindow: 1_048_576,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max, supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "liquid/lfm-3-1.7b", displayName: "LiquidAI: LFM3-1.7B",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 8_192,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "liquid/lfm-3-1.7b:free", displayName: "LiquidAI: LFM3-1.7B (free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 8_192,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),

        // Official /api/v1/models, fetched 2026-11-05. Limits and effort bands are host-specific.
        Record(id: "ricursiveai/ripple-65b-preview", displayName: "ricursiveAI: Ripple 65B Preview",
               capabilities: [.streaming, .toolCalling, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "tencent/hy4", displayName: "Tencent: Hy4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.none, .low, .high]),
               isFullySupported: true, isSeeded: false),
        // Audio uses the existing input_audio path; PDF/video inputs remain unclaimed.
        Record(id: "stealth/crouton-alpha", displayName: "Crouton Alpha",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max,
                                                     supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Live /api/v1/models (2026-12-08): 1M context / 943,718 max output.
        // Audio uses the existing input_audio path; PDF/video inputs remain unclaimed.
        Record(id: "stealth/tinsel-alpha", displayName: "Tinsel Alpha",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max,
                                                     supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Video remains unclaimed until the exact hosted route is verified.
        Record(id: "z-ai/glm-5.3-flashx-legal", displayName: "Z.ai: GLM 5.3 FlashX Legal",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max,
                                                     supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Cohere distribution announcement: retrieval endpoints, not chat (blocked-adapter).
        Record(id: "cohere/embed-5-pro", displayName: "Cohere: Embed 5 Pro",
               capabilities: [],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "cohere/embed-5-fast", displayName: "Cohere: Embed 5 Fast",
               capabilities: [],
               contextWindow: 128_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "cohere/rerank-5-pro", displayName: "Cohere: Rerank 5 Pro",
               capabilities: [],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "cohere/rerank-5-fast", displayName: "Cohere: Rerank 5 Fast",
               capabilities: [],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        // Ox Alpha stealth preview (verified against live OpenRouter
        // GET /api/v1/model/stealth/ox-alpha + /endpoints, 2026-08-22). Single
        // Stealth upstream. 1,048,576 context / 131,072 max output. Tools +
        // response_format; no structured outputs, no cached-input pricing.
        // Reasoning is mandatory (cannot send effort "none") with
        // supported_efforts max/high/low, default max.
        //
        // .videoInput is NOT claimed even though OpenRouter's own
        // `architecture.input_modalities` lists `video` for this slug: a live
        // `video_url` request (2026-08-22, base64 data URL per OpenRouter's
        // documented shape) answers `400 Provider returned error`, while the same
        // request with an `image_url` part answers 200. The identical upstream on
        // OpenCode Go (`ox-alpha-free`) rejects video with `[1210] Invalid API
        // parameter`. Modality tables lie for this model — only re-add .videoInput
        // if a live probe returns frame content. Adapter text-fallbacks files; no
        // native PDF / code execution / web-search plugin on this slug.
        Record(id: "stealth/ox-alpha", displayName: "Stealth: Ox Alpha",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),

        // Dots Studio dots3-note preview (Xiaohongshu; verified against live OpenRouter
        // /models + /endpoints, 2026-08-15, plus HF `dots-studio/dots3-note-prev` and
        // studio.dots.ai). Only the live `:free` slug (AtlasCloud fp8) is catalogued —
        // OpenRouter also documents `dots-studio/dots-3-note-preview`, but that ID has
        // no endpoints, so it stays unsupported until a provider comes up. 512,000
        // context / 512,000 max output. Input is text+image only on OpenRouter (the
        // open weights also understand audio/video; do not claim those modalities on
        // this gateway). Tools + structured outputs. Reasoning is optional
        // (mandatory=false) and toggle-only: supported_parameters list `reasoning` /
        // `include_reasoning` but not `reasoning_effort`. No cached-input pricing /
        // implicit cache. Official weights have no native-PDF contract on this
        // gateway — adapter text-fallbacks files.
        Record(id: "dots-studio/dots-3-note-preview:free", displayName: "Dots Studio: Dots3-Note Preview (Free)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 512_000,
               maxOutputTokens: 512_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),

        // Qwen3.8-27B (OpenRouter live /models, 2026-08-14): dense VLM, 262,144 /
        // 131,072, text+image+video. .videoInput verified live (see the note above
        // openRouterRecords). Thinking default on and disableable;
        // efforts xhigh/medium/low (default xhigh). Cached-input pricing.
        Record(id: "qwen/qwen3.8-27b", displayName: "Qwen: Qwen3.8 27B",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: false),
        // Qwen3.8-2.4T-A95B open weights (OpenRouter live /models, 2026-08-12).
        // Text-only. Reasoning mandatory; xhigh/medium/low; default xhigh.
        Record(id: "qwen/qwen3.8-2.4t-a95b", displayName: "Qwen: Qwen3.8 2.4T A95B",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: false),
        // Alibaba Cloud Qwen3.8 Max (OpenRouter live /models, 2026-08-03). Not the
        // open-weight 2.4T checkpoint: this slug is multimodal (text+image+video)
        // with a wider effort band including high/minimal. .videoInput verified live.
        Record(id: "qwen/qwen3.8-max", displayName: "Qwen: Qwen3.8 Max",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: false),
        // Qwen3.8 Flash (OpenRouter live /models, 2026-08-29). 1,000,000 / 131,072,
        // tools, cached-input. `reasoning` + `include_reasoning` with
        // supports_max_tokens and NO reasoning_effort → toggle only (do not copy
        // Max's xhigh effort band). Architecture lists image+video; Alibaba Model
        // Studio files this ID under text generation and omits it from image and video understanding,
        // and .videoInput requires a live colour-clip probe, so neither .vision nor
        // .videoInput is claimed.
        Record(id: "qwen/qwen3.8-flash", displayName: "Qwen: Qwen3.8 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // DeepSeek V4 Pro 0813 GA (OpenRouter live /models, 2026-08-12). Distinct
        // from the April preview `deepseek/deepseek-v4-pro` (high/xhigh). Efforts
        // max/high/low, default high, not mandatory.
        Record(id: "deepseek/deepseek-v4-pro-0813", displayName: "DeepSeek: DeepSeek V4 Pro 0813",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek/deepseek-v4-flash-0731", displayName: "DeepSeek: DeepSeek V4 Flash 0731",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // DeepSeek V4 Flash Vision Exp (OpenRouter live /models, 2026-08-29).
        // Same 1,048,576 / 384,000 and max/high/low (default high) band as the 0731
        // text snapshot, plus image input. .videoInput is not claimed (no live probe).
        Record(id: "deepseek/deepseek-v4-flash-vision-exp", displayName: "DeepSeek: DeepSeek V4 Flash Vision Exp",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // DeepSeek V4.1 Flash (OpenRouter live /models, created 2026-09-10 with the
        // origin release). 1,048,576 / 384,000, text+image input, tools,
        // cached-input → promptCaching. Same low/high/max GA band as the V4 GA
        // family via openRouterDeepSeekV4GAReasoningEffortModelIDs.
        Record(id: "deepseek/deepseek-v4.1-flash", displayName: "DeepSeek: DeepSeek V4.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Nemotron 3.5 Lightning (OpenRouter live /models, 2026-08-11). 1M / 131k,
        // text-only, tools, cached-input. `reasoning` + `include_reasoning` with no
        // reasoning_effort → toggle only.
        Record(id: "nvidia/nemotron-3.5-lightning", displayName: "NVIDIA: Nemotron 3.5 Lightning",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "nvidia/nemotron-3.5-lightning:free", displayName: "NVIDIA: Nemotron 3.5 Lightning (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),

        // Meta Muse Spark (OpenRouter live /models, 2026-08-06): 1M context, always-on
        // reasoning (mandatory=true, minimal..xhigh). OpenRouter chat path still
        // text-fallbacks files — claim vision/reasoning/promptCaching only.
        Record(id: "meta/muse-spark-1.3", displayName: "Meta: Muse Spark 1.3",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "meta/muse-spark-1.3-contributor", displayName: "Meta: Muse Spark 1.3 Contributor",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "meta/muse-spark-1.2", displayName: "Meta: Muse Spark 1.2",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "meta/muse-spark-1.1", displayName: "Meta: Muse Spark 1.1",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "meta/muse-spark-1.2-contributor", displayName: "Meta: Muse Spark 1.2 Contributor",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),

        // OpenRouter: no native PDF path (adapter text-fallbacks files). Effort default
        // is `low` per OpenRouter model card; context for 4.20 family is 2M on OR.
        Record(id: "x-ai/grok-4.3", displayName: "xAI: Grok 4.3",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: false),
        Record(id: "x-ai/grok-4.20", displayName: "xAI: Grok 4.20",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 2_000_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "x-ai/grok-4.20-multi-agent", displayName: "xAI: Grok 4.20 Multi-Agent",
               capabilities: [.streaming, .vision, .reasoning, .promptCaching],
               contextWindow: 2_000_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: false),
        Record(id: "xiaomi/mimo-v2-omni", displayName: "MiMo V2 Omni",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "xiaomi/mimo-v2-pro", displayName: "MiMo V2 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "xiaomi/mimo-v2-flash", displayName: "MiMo V2 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "minimax/minimax-m2.7", displayName: "MiniMax M2.7",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 204_800,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "minimax/minimax-m2.5", displayName: "MiniMax M2.5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 196_608,
               maxOutputTokens: 196_608,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "minimax/minimax-m2.5:free", displayName: "MiniMax M2.5 (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 196_608,
               maxOutputTokens: 196_608,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "minimax/minimax-m2-her", displayName: "MiniMax M2-her",
               capabilities: [.streaming, .promptCaching],
               contextWindow: 65_536,
               maxOutputTokens: 2_048,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "minimax/minimax-m2.1", displayName: "MiniMax M2.1",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 196_608,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "minimax/minimax-m2", displayName: "MiniMax M2",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 196_608,
               maxOutputTokens: 196_608,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "minimax/minimax-m1", displayName: "MiniMax M1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 40_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "minimax/minimax-01", displayName: "MiniMax-01",
               capabilities: [.streaming, .vision],
               contextWindow: 1_000_192,
               maxOutputTokens: 1_000_192,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // OpenRouter currently reports `context_length: 0` for async video models.
        // Keep a conservative placeholder until provider docs expose a prompt window.
        Record(id: "bytedance/seedance-1-5-pro", displayName: "Seedance 1.5 Pro",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "bytedance/seedance-2.0", displayName: "Seedance 2.0",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "bytedance/seedance-2.0-fast", displayName: "Seedance 2.0 Fast",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // OpenRouter video model: durations 4–30s, 480p/720p, first/last frame + references.
        Record(id: "bytedance/seedance-2.5", displayName: "Seedance 2.5",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-5.4-image-2", displayName: "GPT-5.4 Image 2",
               capabilities: [.streaming, .vision, .reasoning, .promptCaching, .imageGeneration],
               contextWindow: 272_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek/deepseek-v4-flash", displayName: "DeepSeek V4 Flash",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "deepseek/deepseek-v4-pro", displayName: "DeepSeek V4 Pro",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-3-pro-preview", displayName: "Gemini 3 Pro (Preview)",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-3.1-pro-preview", displayName: "Gemini 3.1 Pro (Preview)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-3.1-flash-lite-preview", displayName: "Gemini 3.1 Flash-Lite (Preview)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-3.1-flash-lite", displayName: "Gemini 3.1 Flash-Lite",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-3.8-flash", displayName: "Gemini 3.8 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-3.7-flash", displayName: "Gemini 3.7 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-3.6-flash", displayName: "Gemini 3.6 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-3.5-flash", displayName: "Gemini 3.5 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-3.5-flash-lite", displayName: "Gemini 3.5 Flash-Lite",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: true, isSeeded: false),
        Record(id: "moonshotai/kimi-k2.6", displayName: "Kimi K2.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // Kimi K3 (verified against live OpenRouter /models metadata, 2026-07-18):
        // 1,048,576 context, text+image->text, cached-input pricing. Reasoning is
        // mandatory with supported_efforts = ["max"] only, so reasoningConfig stays
        // nil — Jin sends no reasoning shape and OpenRouter applies its default max
        // effort (same pattern as the `k3` Kimi for Coding record, including leaving
        // the always-on resolver default moot). Moonshot documents
        // max_completion_tokens up to the full window with a 131,072 default while
        // OpenRouter reports no provider cap, so maxOutputTokens stays conservative.
        Record(id: "moonshotai/kimi-k3", displayName: "Kimi K3",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "moonshotai/kimi-k3-fast", displayName: "Kimi K3 Fast",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        Record(id: "moonshotai/kimi-k2.7-code", displayName: "Kimi K2.7 Code",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // Thinking Machines Inkling (open-weight MoE; verified against live OpenRouter
        // /models metadata, 2026-07-18): 1,048,576 model-level context (the sole
        // inference provider currently caps requests at 524,288), text+image+audio->text,
        // cached-input pricing. Reasoning is on by default (default_effort "high") with
        // a none/minimal/low/medium/high/max band and no xhigh — see
        // ModelCapabilityRegistry.openRouterMinimalMaxEffortModelIDs. Max output is
        // undocumented by both Thinking Machines and OpenRouter, so it stays unset.
        Record(id: "thinkingmachines/inkling", displayName: "Thinking Machines: Inkling",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemma-4-31b-it", displayName: "Gemma 4 31B",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemma-4-26b-a4b-it", displayName: "Gemma 4 26B A4B",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // MARK: New OpenRouter models (verified against OpenRouter /models, 2026-06)
        Record(id: "nvidia/nemotron-3.5-content-safety:free", displayName: "NVIDIA: Nemotron 3.5 Content Safety (Free)",
               capabilities: [.streaming, .vision, .reasoning],
               contextWindow: 128000,
               maxOutputTokens: 8192,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: false),
        Record(id: "nvidia/nemotron-3-ultra-550b-a55b:free", displayName: "NVIDIA: Nemotron 3 Ultra (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1000000,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "qwen/qwen3.7-plus", displayName: "Qwen: Qwen3.7 Plus",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "minimax/minimax-m3", displayName: "MiniMax: MiniMax M3",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning, .promptCaching],
               contextWindow: 1048576,
               maxOutputTokens: 512000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "stepfun/step-3.7-flash", displayName: "StepFun: Step 3.7 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning, .promptCaching],
               contextWindow: 256000,
               maxOutputTokens: 256000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: false),
        // Opus 5 on OpenRouter keeps the undotted upstream ID (`anthropic/claude-opus-5`),
        // unlike the dotted 4.x aliases. Live /models metadata (2026-07-25): 1,000,000 context /
        // 128,000 output, efforts low…max defaulting to high, reasoning.mandatory=false with
        // default_enabled=true — so it is deliberately NOT in `openRouterAlwaysOnReasoningModelIDs`.
        // Opus 5.5 on OpenRouter (created 2026-09-22) uses the DOTTED upstream ID
        // `anthropic/claude-opus-5.5` — unlike Opus 5's undotted `anthropic/claude-opus-5`.
        // 1M context / 128K output. Upstream thinking is adaptive-only (cannot be
        // disabled), so both IDs join openRouterAlwaysOnReasoningModelIDs and the
        // full-ladder effort set. Default effort is `medium` (Opus 5 defaults `high`).
        Record(id: "anthropic/claude-opus-5.5", displayName: "Anthropic: Claude Opus 5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "anthropic/claude-opus-5.5:batch", displayName: "Anthropic: Claude Opus 5.5 (Batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "anthropic/claude-opus-5-fast", displayName: "Anthropic: Claude Opus 5 (Fast)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "anthropic/claude-opus-5", displayName: "Anthropic: Claude Opus 5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "anthropic/claude-opus-4.8-fast", displayName: "Anthropic: Claude Opus 4.8 (Fast)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "anthropic/claude-opus-4.8", displayName: "Anthropic: Claude Opus 4.8",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "qwen/qwen3.7-max", displayName: "Qwen: Qwen3.7 Max",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "x-ai/grok-build-0.1", displayName: "xAI: Grok Build 0.1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 256000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "anthropic/claude-opus-4.7-fast", displayName: "Anthropic: Claude Opus 4.7 (Fast)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "openrouter/fusion", displayName: "OpenRouter: Fusion",
               capabilities: [.streaming],
               contextWindow: 128000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "perceptron/perceptron-mk1", displayName: "Perceptron: Perceptron Mk1",
               capabilities: [.streaming, .vision, .videoInput, .reasoning],
               contextWindow: 32768,
               maxOutputTokens: 8192,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "inclusionai/ring-2.6-1t", displayName: "inclusionAI: Ring-2.6-1T",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262144,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-chat-latest", displayName: "OpenAI: GPT Chat (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .promptCaching],
               contextWindow: 400000,
               maxOutputTokens: 128000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "ibm-granite/granite-4.1-8b", displayName: "IBM: Granite 4.1 8B",
               capabilities: [.streaming, .toolCalling, .promptCaching],
               contextWindow: 131072,
               maxOutputTokens: 131072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "mistralai/mistral-medium-3-5", displayName: "Mistral: Mistral Medium 3.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: false),
        Record(id: "openrouter/owl-alpha", displayName: "OpenRouter: Owl Alpha",
               capabilities: [.streaming, .toolCalling],
               contextWindow: 1048576,
               maxOutputTokens: 262144,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free", displayName: "NVIDIA: Nemotron 3 Nano Omni (Free)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning],
               contextWindow: 256000,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: false),
        Record(id: "poolside/laguna-xs.2:free", displayName: "Poolside: Laguna XS.2 (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 32768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: false),
        Record(id: "poolside/laguna-m.1:free", displayName: "Poolside: Laguna M.1 (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 32768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "~anthropic/claude-haiku-latest", displayName: "Anthropic: Claude Haiku (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 200000,
               maxOutputTokens: 64000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: false),
        Record(id: "~openai/gpt-mini-latest", displayName: "OpenAI: GPT Mini (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 400000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: false),
        Record(id: "~google/gemini-pro-latest", displayName: "Google: Gemini Pro (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1048576,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "~moonshotai/kimi-latest", displayName: "MoonshotAI: Kimi (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning, .promptCaching],
               contextWindow: 262144,
               maxOutputTokens: 262144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "~google/gemini-flash-latest", displayName: "Google: Gemini Flash (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1048576,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "~anthropic/claude-sonnet-latest", displayName: "Anthropic: Claude Sonnet (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "~openai/gpt-latest", displayName: "OpenAI: GPT (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "qwen/qwen3.5-plus-20260420", displayName: "Qwen: Qwen3.5 Plus 2026-04-20",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 1000000,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "qwen/qwen3.6-flash", displayName: "Qwen: Qwen3.6 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 1000000,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: false),
        Record(id: "qwen/qwen3.6-35b-a3b", displayName: "Qwen: Qwen3.6 35B A3B",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 262140,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "qwen/qwen3.6-max-preview", displayName: "Qwen: Qwen3.6 Max Preview",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "qwen/qwen3.6-27b", displayName: "Qwen: Qwen3.6 27B",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 262140,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-5.5-pro", displayName: "OpenAI: GPT-5.5 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-5.5", displayName: "OpenAI: GPT-5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "inclusionai/ling-2.6-1t", displayName: "inclusionAI: Ling-2.6-1T",
               capabilities: [.streaming, .toolCalling, .promptCaching],
               contextWindow: 262144,
               maxOutputTokens: 32768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "tencent/hy3-preview", displayName: "Tencent: Hy3 Preview",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: false),
        // MiMo-V2.6 (openrouter.ai/xiaomi/mimo-v2.6-*, released 2026-09-21).
        // Xiaomi authors the cards: 1,048,576 context, 131,072 output, image
        // input, tools, cache reads. Audio and video are named on the cards
        // but are not claimed until a live clip probe. Effort default follows
        // the V2.5 siblings because Xiaomi does not publish a default.
        Record(id: "xiaomi/mimo-v2.6-pro", displayName: "Xiaomi: MiMo-V2.6-Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1048576,
               maxOutputTokens: 131072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "xiaomi/mimo-v2.6-flash", displayName: "Xiaomi: MiMo-V2.6-Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1048576,
               maxOutputTokens: 131072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "xiaomi/mimo-v2.6-pro-ultraspeed", displayName: "Xiaomi: MiMo-V2.6-Pro-UltraSpeed",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1048576,
               maxOutputTokens: 131072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "xiaomi/mimo-v2.5-pro", displayName: "Xiaomi: MiMo-V2.5-Pro",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1048576,
               maxOutputTokens: 131072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "xiaomi/mimo-v2.5", displayName: "Xiaomi: MiMo-V2.5",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching],
               contextWindow: 1048576,
               maxOutputTokens: 131072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "inclusionai/ling-2.6-flash", displayName: "inclusionAI: Ling-2.6-flash",
               capabilities: [.streaming, .toolCalling, .promptCaching],
               contextWindow: 262144,
               maxOutputTokens: 32768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "inclusionai/ling-3.0-flash", displayName: "inclusionAI: Ling-3.0-Flash",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "inclusionai/ling-3.0-flash-fin", displayName: "inclusionAI: Ling-3.0-Flash-Fin",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Ling 3.1 Flash (live /models, created 2026-10-02): hybrid-reasoning MoE
        // (25B active / 560B total). 262,144 / 32,768, text-only, tools +
        // `reasoning`/`include_reasoning` but no effort parameter → toggle.
        Record(id: "inclusionai/ling-3.1-flash", displayName: "inclusionAI: Ling-3.1-Flash",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "~anthropic/claude-opus-latest", displayName: "Anthropic: Claude Opus (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "openrouter/pareto-code", displayName: "OpenRouter: Pareto Code",
               capabilities: [.streaming],
               contextWindow: 2000000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "moonshotai/kimi-k2.6:free", displayName: "MoonshotAI: Kimi K2.6 (Free)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "anthropic/claude-opus-4.7", displayName: "Anthropic: Claude Opus 4.7",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "anthropic/claude-opus-4.6-fast", displayName: "Anthropic: Claude Opus 4.6 (Fast)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "z-ai/glm-5.3", displayName: "Z.ai: GLM 5.3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1048576,
               maxOutputTokens: 131072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        // GLM-5.3-Flash (OpenRouter live /models, 2026-08-26). Exact ID
        // `z-ai/glm-5.3-flash`. models.dev `openrouter` lists 1,310,720 / 131,072,
        // tools, cached-input, text+image+video. Video is NOT claimed — this is the
        // GA of stealth/ox-alpha, whose live video_url probe returned 400.
        // Always-on low/high/max (docs.z.ai/guides/vlm/glm-5.3-flash).
        Record(id: "z-ai/glm-5.3-flash", displayName: "Z.ai: GLM 5.3 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_310_720,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        // GLM-5.3-FlashX (created 2026-09-18). Live /models: 1,048,576 / 131,072,
        // text+image+video input, tools, reasoning_effort. Video is NOT claimed —
        // same Flash family as ox-alpha, whose live video_url probe returned 400.
        // Always-on low/high/max per docs.z.ai/guides/vlm/glm-5.3-flash
        // (glm53LowHighMaxReasoningEffortModelIDs).
        Record(id: "z-ai/glm-5.3-flashx", displayName: "Z.ai: GLM 5.3 FlashX",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max),
               isFullySupported: true, isSeeded: false),
        // Unbiased Pareto (created 2026-09-17). Live /models: 262,144 / 131,072,
        // text+image input, tools; no reasoning fields advertised.
        Record(id: "unbiased/pareto", displayName: "Unbiased: Pareto",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Unbiased Pareto 26.10 Preview (live /models, created 2026-10-01). The
        // card text is verbatim GPT-6.1 Sol — this slug is the same upstream.
        // 1,048,576 / 131,072, text+image input, tools, structured outputs,
        // reasoning_effort + verbosity. Declared band low..max mirrors the
        // GPT-6.1 Sol record (no `none`/`minimal`).
        Record(id: "unbiased/pareto-26.10-preview", displayName: "Unbiased: Pareto 26.10 Preview",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Apodex 1.1 Mini (live /models, created 2026-10-01): reasoning-first
        // research/forecasting model. Only the `:free` slug has an endpoint.
        // 262,144 / 235,929 per the live gateway, text-only, tools + structured
        // outputs, `reasoning`/`include_reasoning` but no effort parameter → toggle.
        Record(id: "apodex/apodex-1.1-mini:free", displayName: "Apodex: Apodex 1.1 Mini (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 235_929,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // PrismML Ternary Bonsai 2 27B (created 2026-09-18). Live /models:
        // 262,144 / 32,768, text+image input, tools, reasoning fields.
        Record(id: "prism-ml/ternary-bonsai-2-27b", displayName: "PrismML: Ternary Bonsai 2 27B",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "z-ai/glm-5.2", displayName: "Z.ai: GLM 5.2",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1048576,
               maxOutputTokens: 262144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "z-ai/glm-5.1", displayName: "Z.ai: GLM 5.1",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 202752,
               maxOutputTokens: 131072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemma-4-26b-a4b-it:free", displayName: "Google: Gemma 4 26B A4B (Free)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 32768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemma-4-31b-it:free", displayName: "Google: Gemma 4 31B (Free)",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 32768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: false),
        Record(id: "qwen/qwen3.6-plus", displayName: "Qwen: Qwen3.6 Plus",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning],
               contextWindow: 1000000,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "z-ai/glm-5v-turbo", displayName: "Z.ai: GLM 5V Turbo",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput, .reasoning, .promptCaching],
               contextWindow: 202752,
               maxOutputTokens: 131072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: false),
        Record(id: "arcee-ai/trinity-large-thinking", displayName: "Arcee AI: Trinity Large Thinking",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 262144,
               maxOutputTokens: 262144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "kwaipilot/kat-coder-pro-v2", displayName: "Kwaipilot: KAT-Coder-Pro V2",
               capabilities: [.streaming, .toolCalling, .promptCaching],
               contextWindow: 256000,
               maxOutputTokens: 80000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "rekaai/reka-edge", displayName: "Reka AI: Reka Edge",
               capabilities: [.streaming, .toolCalling, .vision, .videoInput],
               contextWindow: 16384,
               maxOutputTokens: 16384,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-5.4-nano", displayName: "OpenAI: GPT-5.4 Nano",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 400000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-5.4-mini", displayName: "OpenAI: GPT-5.4 Mini",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 400000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: false),
        Record(id: "mistralai/mistral-small-2603", displayName: "Mistral: Mistral Small 4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: false),
        Record(id: "z-ai/glm-5-turbo", displayName: "Z.ai: GLM 5 Turbo",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 202752,
               maxOutputTokens: 131072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .low),
               isFullySupported: true, isSeeded: false),
        // MARK: New OpenRouter models (verified against OpenRouter /models + /endpoints, 2026-07-11)
        // Capability ceiling: the OpenRouter adapter text-fallbacks PDFs, so these records
        // never claim .nativePDF/.codeExecution. (.videoInput is no longer capped here —
        // see the note above openRouterRecords for how it is verified per model.)
        // GPT-5.6 Sol/Terra/Luna (created 2026-07-09): 1.05M ctx / 128K out, efforts
        // none..max default medium; the -pro twins are the same models served with
        // OpenAI's reasoning.mode=pro at identical listed pricing.
        Record(id: "openai/gpt-6-astra", displayName: "OpenAI: GPT-6 Astra",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // GPT-6 Sol / Luna on OpenRouter (created 2026-09-22): same 1.05M / 128K
        // envelope as Astra, effort none..max default medium. The `-pro` twins are
        // the same models served with reasoning.mode=pro; `:batch` halves pricing.
        Record(id: "openai/gpt-6-sol", displayName: "OpenAI: GPT-6 Sol",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6-sol-pro", displayName: "OpenAI: GPT-6 Sol Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6-sol:batch", displayName: "OpenAI: GPT-6 Sol (Batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6-sol-pro:batch", displayName: "OpenAI: GPT-6 Sol Pro (Batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6-luna", displayName: "OpenAI: GPT-6 Luna",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6-luna-pro", displayName: "OpenAI: GPT-6 Luna Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6-luna:batch", displayName: "OpenAI: GPT-6 Luna (Batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6-luna-pro:batch", displayName: "OpenAI: GPT-6 Luna Pro (Batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // GPT-6.1 Sol on OpenRouter (live /models, created 2026-09-29): upgrade to
        // GPT-6 Sol, same 1.05M / 128K envelope and text+image+file input. The
        // published effort band is low..max — `none`/`minimal` are not accepted, so
        // reasoning is always-on and the declared band clamps an Off choice to `low`.
        // The `-pro` twin serves the same model with reasoning.mode=pro; reasoning
        // is mandatory there too. No `:batch` twins published yet.
        Record(id: "openai/gpt-6.1-sol", displayName: "OpenAI: GPT-6.1 Sol",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6.1-sol-pro", displayName: "OpenAI: GPT-6.1 Sol Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Command A+ (created 2026-09-22): Cohere's flagship for enterprise agentic
        // work — 192K context per OpenRouter, text+image input, native tool calling
        // with strict schemas, structured outputs, optional reasoning → toggle.
        Record(id: "cohere/command-a-plus", displayName: "Cohere: Command A+",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 192_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Qwen3.8 Omni Flash (created 2026-09-21): omni-modal reasoning model —
        // OpenRouter lists image understanding plus native audio/video
        // understanding. `.vision` is claimed from the documented image input;
        // `.videoInput` is not — it needs a live colour-clip probe (same rule as
        // qwen3.8-flash). No effort values published → toggle.
        Record(id: "qwen/qwen3.8-omni-flash", displayName: "Qwen: Qwen3.8 Omni Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Ming Image 0.1 Design (created 2026-09-22): inclusionAI text-to-image
        // model for graphic design. Prompt-only (no reference images); explicit
        // sizes/aspect ratios are rejected — context window unpublished, so the
        // record carries a conservative prompt budget.
        Record(id: "inclusionai/ming-image-0.1-design", displayName: "inclusionAI: Ming Image 0.1 Design",
               capabilities: [.imageGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "nex-agi/nex-n2.5-pro:free", displayName: "Nex AGI: Nex-N2.5 Pro (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "nex-agi/nex-n2.5-mini:free", displayName: "Nex AGI: Nex-N2.5 Mini (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 65536,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-5.6-sol", displayName: "OpenAI: GPT-5.6 Sol",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-5.6-sol-pro", displayName: "OpenAI: GPT-5.6 Sol Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-5.6-terra", displayName: "OpenAI: GPT-5.6 Terra",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-5.6-terra-pro", displayName: "OpenAI: GPT-5.6 Terra Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-5.6-luna", displayName: "OpenAI: GPT-5.6 Luna",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-5.6-luna-pro", displayName: "OpenAI: GPT-5.6 Luna Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1050000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // Grok 4.7 (openrouter.ai/x-ai/grok-4.7, released 2026-09-21). 500k
        // context, no separate max output. Reasoning is the upstream
        // low/medium/high/xhigh band (default high) and is mandatory.
        // nativePDF stays off on this gateway.
        Record(id: "x-ai/grok-4.7", displayName: "xAI: Grok 4.7",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 500000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Grok 4.6 (created 2026-08-12): 500K ctx, max output unpublished
        // (max_completion_tokens null), reasoning mandatory low/medium/high/xhigh
        // default high (docs.x.ai + OpenRouter /models). nativePDF kept off on
        // OpenRouter (gateway PDF modality is not guaranteed).
        Record(id: "x-ai/grok-4.6", displayName: "xAI: Grok 4.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 500000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Grok 4.5 (created 2026-07-08): 500K ctx, max output unpublished
        // (max_completion_tokens null), reasoning mandatory low/medium/high default high.
        // nativePDF kept off on OpenRouter (gateway PDF modality is not guaranteed).
        Record(id: "x-ai/grok-4.5", displayName: "xAI: Grok 4.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 500000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Claude Sonnet 5 arrived on OpenRouter 2026-06-30 (it was deliberately NOT added
        // when the native record shipped, pending live confirmation — now confirmed).
        // OpenRouter reports efforts low..max with default medium.
        Record(id: "anthropic/claude-sonnet-5", displayName: "Anthropic: Claude Sonnet 5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "anthropic/claude-fable-5", displayName: "Anthropic: Claude Fable 5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // Fable 5.1 (OpenRouter model page, 2026-09-01): exact ID `anthropic/claude-fable-5.1`
        // (dotted, matching the live slug). 1M / 128k. nativePDF kept off on this gateway.
        // Default effort follows the Fable 5 OpenRouter row (medium), not origin high.
        Record(id: "anthropic/claude-fable-5.1", displayName: "Anthropic: Claude Fable 5.1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // Tencent Hy3 (created 2026-07-06): reasoning default-DISABLED with efforts
        // high/low/none; paid route publishes no max output, the free route allows the
        // full 262K. Text-only.
        Record(id: "tencent/hy3", displayName: "Tencent: Hy3",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: false),
        Record(id: "tencent/hy3:free", displayName: "Tencent: Hy3 (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 262144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: ReasoningEffort.none),
               isFullySupported: true, isSeeded: false),
        // Tencent Hy4 preview (OpenRouter live /models, 2026-08-29): 1,048,576 / 64,000,
        // text-only, tools, cached-input. Reasoning default-ENABLED with efforts
        // high/low/none (default high). Distinct from Hy3's 262k window and none default.
        Record(id: "tencent/hy4-preview", displayName: "Tencent: Hy4 preview",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 64_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Poolside Laguna XS 2.1 (created 2026-07-02): reasoning is a plain toggle —
        // no reasoning_effort in supported_parameters.
        Record(id: "poolside/laguna-xs-2.1", displayName: "Poolside: Laguna XS 2.1",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 32768,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "poolside/laguna-xs-2.1:free", displayName: "Poolside: Laguna XS 2.1 (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 32768,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // AionLabs Aion-3.0 (created 2026-07-07): reasoning is mandatory with no effort
        // control, so no reasoningConfig is exposed.
        Record(id: "aion-labs/aion-3.0", displayName: "AionLabs: Aion-3.0",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 131072,
               maxOutputTokens: 32768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Gemini 3.1 Flash Lite Image "Nano Banana 2 Lite" (created 2026-06-30): image
        // OUTPUT, no tools on OpenRouter, efforts minimal/high default minimal.
        Record(id: "google/gemini-3.1-flash-lite-image", displayName: "Google: Gemini 3.1 Flash Lite Image",
               capabilities: [.streaming, .vision, .reasoning, .imageGeneration],
               contextWindow: 65536,
               maxOutputTokens: 66000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal),
               isFullySupported: true, isSeeded: false),
        // Sakana Fugu Ultra (created 2026-06-24): learned multi-agent orchestration
        // system; efforts restricted to high/xhigh/max, default xhigh.
        Record(id: "sakana/fugu-ultra", displayName: "Sakana: Fugu Ultra",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1000000,
               maxOutputTokens: 128000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: false),
        // Nex AGI Nex-N2-Mini (created 2026-06-24): reasoning is a plain toggle.
        Record(id: "nex-agi/nex-n2-mini", displayName: "Nex AGI: Nex-N2-Mini",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262144,
               maxOutputTokens: 262144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "inception/mercury-2", displayName: "Inception: Mercury 2",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 128_000,
               maxOutputTokens: 50_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "inception/mercury-2.5-preview", displayName: "Inception: Mercury 2.5 Preview",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 260_000,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),

        // In-window additions (OpenRouter live /models `created` 2026-09-05..12;
        // metadata below is from the live API payload for each exact ID).
        // Inception Mercury 2.5 GA (created 2026-09-08): text-only, 260,000 /
        // 65,536, tools, cached-input → promptCaching, effort default high.
        Record(id: "inception/mercury-2.5", displayName: "Inception: Mercury 2.5",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 260_000,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // Sakana Fugu Ultra V2 + Fugu Max (created 2026-09-08/09): same 1M / 128k
        // and restricted high/xhigh/max effort band as fugu-ultra (default xhigh).
        Record(id: "sakana/fugu-ultra-v2", displayName: "Sakana: Fugu Ultra V2",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: false),
        Record(id: "sakana/fugu-max", displayName: "Sakana: Fugu Max",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh),
               isFullySupported: true, isSeeded: false),
        // inclusionAI Ling-3.0-Flash-VL (created 2026-09-07): image input claimed;
        // the `video` modality is NOT promoted to .videoInput without a live probe.
        // Reasoning is a plain toggle like ling-3.0-flash/-fin.
        Record(id: "inclusionai/ling-3.0-flash-vl", displayName: "inclusionAI: Ling-3.0-Flash-VL",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 131_072,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "inclusionai/ling-3.0-flash-vl:free", displayName: "inclusionAI: Ling-3.0-Flash-VL (Free)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // inclusionAI Ling-3.0-Flash-Sante free tier (created 2026-09-07): text-only.
        Record(id: "inclusionai/ling-3.0-flash-sante:free", displayName: "inclusionAI: Ling-3.0-Flash-Sante (Free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Inference.net Schematron V2 (created 2026-09-08): text-only, no tools or
        // reasoning parameters on the live API — streaming only.
        Record(id: "inference-net/schematron-v2-turbo", displayName: "Inference.net: Schematron V2 Turbo",
               capabilities: [.streaming],
               contextWindow: 128_000,
               maxOutputTokens: 8_192,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "inference-net/schematron-v2-small", displayName: "Inference.net: Schematron V2 Small",
               capabilities: [.streaming],
               contextWindow: 128_000,
               maxOutputTokens: 4_096,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // OpenAI `~openai/*-latest` aliases (created 2026-09-05): same 1,050,000 /
        // 128,000 metadata as `~openai/gpt-latest` — effort default medium.
        Record(id: "~openai/gpt-astra-latest", displayName: "OpenAI: GPT Astra (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .audio],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "~openai/gpt-sol-latest", displayName: "OpenAI: GPT Sol (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "~openai/gpt-terra-latest", displayName: "OpenAI: GPT Terra (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "~openai/gpt-luna-latest", displayName: "OpenAI: GPT Luna (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // GPT-6 Astra variants (created 2026-09-05/08): `:batch` and `-pro` forms
        // mirror openai/gpt-6-astra metadata.
        Record(id: "openai/gpt-6-astra:batch", displayName: "OpenAI: GPT-6 Astra (Batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6-astra-pro", displayName: "OpenAI: GPT-6 Astra Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6-astra-pro:batch", displayName: "OpenAI: GPT-6 Astra Pro (Batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        // Stealth Union Alpha (created 2026-09-16): OpenRouter's hosted copy of
        // OpenCode Go's `union-alpha` — distinct product, distinct ID. Live /models:
        // 262,144 / 131,072, text+image input, tools, no reasoning fields.
        Record(id: "stealth/union-alpha", displayName: "Stealth: Union Alpha",
               capabilities: [.streaming, .toolCalling, .vision],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // DeepSeek `~deepseek/*-latest` aliases (created 2026-09-14). flash-latest
        // publishes max_completion_tokens 943,718 on the live API — that odd number
        // is what the upstream reports; kept verbatim. Both carry the GA
        // low/high/max effort band (default high) via openRouterDeepSeekV4GA…
        Record(id: "~deepseek/deepseek-flash-latest", displayName: "DeepSeek: Flash (Latest)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "~deepseek/deepseek-pro-latest", displayName: "DeepSeek: Pro (Latest)",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 384_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        // black-forest-labs/flux-video-edit (created 2026-09-10) is deliberately
        // NOT cataloged: it requires a source-video input part, and Jin's
        // OpenRouter video pipeline only forwards images. Blocked-adapter until a
        // video-input payload path exists.

        // --- 2026-09-23…25 OpenRouter additions (live GET /api/v1/models +
        // models.dev `openrouter`, 2026-09-27) ---
        // GLM-5.3 Prime (created 2026-09-24): text-only, 1,000,000 / 131,072,
        // tools + reasoning_effort; low/high/max band per models.dev
        // reasoning_options (glm53LowHighMaxReasoningEffortModelIDs).
        Record(id: "z-ai/glm-5.3-prime", displayName: "Z.ai: GLM 5.3 Prime",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .max,
                                                     supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Qwen3.8 Max Prime (created 2026-09-24): Alibaba Cloud tier above
        // qwen3.8-max. Text+image (architecture also lists video — NOT claimed,
        // no live clip probe run for this slug). 1,000,000 / 131,072, tools +
        // structured outputs + reasoning_effort minimal..xhigh.
        Record(id: "qwen/qwen3.8-max-prime", displayName: "Qwen: Qwen3.8 Max Prime",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .xhigh,
                                                     supportedEfforts: [.minimal, .low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        // Space Bunny Alpha (created 2026-09-24): stealth model. Text+image
        // (architecture lists video — NOT claimed without a live probe).
        // 1,000,000 / 524,288, tools + reasoning_effort low..max; default is
        // unpublished, .high is the conservative middle of the band.
        Record(id: "stealth/space-bunny-alpha", displayName: "Stealth: Space Bunny Alpha",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Aion-3.5 + Mini (created 2026-09-25): text-only, 262,144 / 32,768,
        // tools + reasoning_effort low/high/max (no medium). Default
        // unpublished; .high is the middle of the band.
        Record(id: "aion-labs/aion-3.5", displayName: "AionLabs: Aion-3.5",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "aion-labs/aion-3.5-mini", displayName: "AionLabs: Aion-3.5 Mini",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 32_768,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Solar Mini4 (created 2026-09-25): text-only, 524,288 / 131,072, tools +
        // structured outputs + parallel_tool_calls; full none..max effort band.
        Record(id: "upstage/solar-mini4", displayName: "Upstage: Solar Mini4",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 524_288,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.none, .minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Ember-1 (created 2026-09-23): OpenRouter's hosted copy of Fireworks'
        // Kimi-K3-based reasoning model. Text+image, 1,048,576 / 943,718 (the odd
        // output number is what the live API publishes), tools + structured
        // outputs, reasoning toggle + effort low/high/max (no medium).
        Record(id: "fireworks/ember-1", displayName: "Fireworks: Ember-1",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Typesafe Jev Router (created 2026-09-24): model router exposed as a
        // chat model. No tools/reasoning params on the live API. Input
        // modalities include audio/file/video — only image (.vision) is claimed;
        // the rest are unverified on this gateway.
        Record(id: "typesafe/jev-router", displayName: "Typesafe: Jev Router",
               capabilities: [.streaming, .vision],
               contextWindow: 1_000_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Perceptron Mk1.5 (created 2026-09-25): embodied-reasoning model,
        // 36,864 / 8,192, tools + structured outputs, effort none..high.
        // Architecture lists audio+video input — NOT claimed (no live probe).
        Record(id: "perceptron/perceptron-mk1.5", displayName: "Perceptron: Perceptron Mk1.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 36_864,
               maxOutputTokens: 8_192,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.none, .minimal, .low, .medium, .high]),
               isFullySupported: true, isSeeded: false),

        // --- OpenRouter live /models additions, fetched 2026-09-29 ---
        // Claude Sonnet 5.5 (created 2026-09-28): DOTTED upstream ID like Opus 5.5.
        // Live metadata: 1,000,000 / 128,000, text+image+file in, `reasoning.mandatory`
        // = true with supported_efforts low…max and default `high` (Sonnet 5's own
        // record stays `mandatory: false`). Upstream thinking cannot be disabled, so
        // the ID joins openRouterAlwaysOnReasoningModelIDs and the full-ladder effort
        // set. `temperature` is published, `top_p` is not. `.nativePDF`,
        // `.videoInput` and `.codeExecution` are never claimed on this gateway.
        Record(id: "anthropic/claude-sonnet-5.5", displayName: "Anthropic: Claude Sonnet 5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // The `:batch` twin carries the same limits at half price and publishes no
        // `temperature`. OpenRouter's batch docs describe `:batch` as batch-endpoint
        // variants and never say the slug is callable on the sync API, so — unlike
        // the older `:batch` rows — it is catalog-only until that is verified.
        Record(id: "anthropic/claude-sonnet-5.5:batch", displayName: "Anthropic: Claude Sonnet 5.5 (Batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: false, isSeeded: false),
        // Recraft V4.1 Flash (created 2026-09-23): text→image only, 65,536 context,
        // no supported_parameters. Same OpenRouter image path as Ming Image Design
        // (`modalities: ["image"]` via the Image only response mode). The Vercel copy
        // stays catalog-only because that adapter has no image path.
        Record(id: "recraft/recraft-v4.1-flash", displayName: "Recraft: Recraft V4.1 Flash",
               capabilities: [.imageGeneration],
               contextWindow: 65_536,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Ming Image 0.1 Design Layer (created 2026-09-23): text+image → image
        // sibling of Ming Image Design. Context window is published as 0, so the
        // same conservative prompt budget applies. The RGBA layer-output shape is
        // undocumented on the gateway — only image input (.vision) is claimed.
        Record(id: "inclusionai/ming-image-0.1-design-layer", displayName: "inclusionAI: Ming Image 0.1 Design Layer",
               capabilities: [.vision, .imageGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),

        // --- 2026-09-30…10-06 OpenRouter additions (live GET /api/v1/models
        // `created` stamps + /api/v1/images/models + /api/v1/videos/models) ---
        // Gemini Nano Banana 3 (live /api/v1/models 2026-12-08): 131,072 ctx /
        // 65,536 max output, text+image → text+image, thinking minimal|medium|high.
        Record(id: "google/gemini-nano-banana-3", displayName: "Google: Gemini Nano Banana 3",
               capabilities: [.streaming, .vision, .reasoning, .imageGeneration],
               contextWindow: 131_072,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.minimal, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Gemini Nano Banana 2.1 (created 2026-10-06): text+image → text+image;
        // OR reports 65,536 ctx / 58,982 max output and a minimal|high effort
        // band — narrower than the upstream Google surface (131,072 / minimal|
        // medium|high), so the record carries the gateway values.
        Record(id: "google/gemini-nano-banana-2.1", displayName: "Google: Gemini Nano Banana 2.1",
               capabilities: [.streaming, .vision, .reasoning, .imageGeneration],
               contextWindow: 65_536,
               maxOutputTokens: 58_982,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .minimal,
                                                     supportedEfforts: [.minimal, .high]),
               isFullySupported: true, isSeeded: false),
        // Mistral Large 4 (created 2026-10-06, upstream public preview same day):
        // 524,288 ctx / 262,144 max output on OR — narrower than Mistral's own
        // 1M figure; reasoning_effort none|high.
        Record(id: "mistralai/mistral-large-4-0", displayName: "Mistral: Mistral Large 4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 524_288,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high,
                                                     supportedEfforts: [.none, .high]),
               isFullySupported: true, isSeeded: false),
        // Claude Haiku 5.5 (openrouter.ai/anthropic/claude-haiku-5.5, published
        // 2026-10-07). DOTTED slug, so it does not hit `AnthropicModelLimits`.
        // Page: text and image, 1,000,000 context, maximum output 128,000.
        // Adaptive thinking can be turned off at low, medium, and high. The page
        // does not publish xhigh or max, and `GET /api/v1/models` for this slug
        // 404s, so the band stays at the three named levels rather than copying
        // Anthropic's ladder. No named default — `medium` mirrors Anthropic.
        // Not always-on. Prompt caching is not claimed (the page does not say
        // it). `.nativePDF` stays off on this gateway.
        Record(id: "anthropic/claude-haiku-5.5", displayName: "Anthropic: Claude Haiku 5.5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // The `:batch` twin (openrouter.ai/anthropic/claude-haiku-5.5:batch) repeats
        // the same description at half price ($0.05 / $0.25 per MTok) and the same
        // 1M context. Max output is carried from the sync sibling, the same way as
        // Sonnet 5.5's batch row. OpenRouter's batch docs describe `:batch` as a
        // batch-endpoint variant and never say the slug is callable on the sync
        // API, so it stays catalog-only. The models API 404s for this slug too,
        // so sampling parameters are not added to the deny list.
        Record(id: "anthropic/claude-haiku-5.5:batch", displayName: "Anthropic: Claude Haiku 5.5 (Batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium,
                                                     supportedEfforts: [.low, .medium, .high]),
               isFullySupported: false, isSeeded: false),
        // Hy-Image V3.5 Preview (created 2026-10-01): text+image → image,
        // resolutions 1K/1.5K/2K/4K, up to 20 reference images. Context window is
        // unpublished — same conservative prompt budget as other OR image models.
        Record(id: "tencent/hy-image-v3.5-preview", displayName: "Tencent: Hy-Image V3.5 (Preview)",
               capabilities: [.vision, .imageGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Seedream 5.0 Flash (created 2026-10-02): text+image → image,
        // resolutions 1K/2K, up to 14 reference images.
        Record(id: "bytedance-seed/seedream-5-0-flash", displayName: "ByteDance Seed: Seedream 5.0 Flash",
               capabilities: [.vision, .imageGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // FLUX.3 Image (created 2026-10-06): text+image → image, resolutions
        // 768/1K/1.5K/2K/4K, up to 10 reference images.
        Record(id: "black-forest-labs/flux-3-image", displayName: "Black Forest Labs: FLUX.3 Image",
               capabilities: [.vision, .imageGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // Grok Imagine Video 1.5 Lite (created 2026-10-06): durations 1–15s,
        // 480p/720p/1080p, aspect ratios 16:9/9:16/1:1/4:3/3:4/3:2/2:3.
        Record(id: "x-ai/grok-imagine-video-1.5-lite", displayName: "xAI: Grok Imagine Video 1.5 Lite",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // HeyGen Video 1 (created 2026-09-30): durations 5–15s, 480p/768p/2K,
        // aspect ratios 21:9/16:9/4:3/1:1/3:4/9:16.
        Record(id: "heygen/heygen-video-1", displayName: "HeyGen: HeyGen Video 1",
               capabilities: [.videoGeneration],
               contextWindow: 32_768,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // --- OpenRouter additions, 2026-10-08..2026-10-13 ---
        // Google: Gemini 4 Argon (created 2026-10-08): 1,048,576 / 65,536,
        // text+image+audio+file+video→text, tools, reasoning (low/medium/high),
        // cache read/write pricing. `.videoInput` is withheld unless live-probed
        // on OpenRouter (`openRouterVideoInputVerifiedModelIDs`).
        Record(id: "google/gemini-4-argon", displayName: "Google: Gemini 4 Argon",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Meta: Muse Wonder (created 2026-10-08): 1,048,576 / 943,718 on OpenRouter,
        // text+image+audio+file+video→text, tools, reasoning, cache read pricing.
        Record(id: "meta/muse-wonder", displayName: "Meta: Muse Wonder",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // StepFun: Step 5 Preview (created 2026-10-12): 1,000,000 / 64,000,
        // text+image→text, tools, reasoning, cache read pricing.
        Record(id: "stepfun/step-5-preview", displayName: "StepFun: Step 5 Preview",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 64_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.none, .minimal, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // ScaleDown: Extract (created 2026-10-13): 1,000,000 / 900,000,
        // text+image+file→text, structured outputs, no tool calling or reasoning.
        Record(id: "scaledown/extract", displayName: "ScaleDown: Extract",
               capabilities: [.streaming, .vision],
               contextWindow: 1_000_000,
               maxOutputTokens: 900_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // ScaleDown: Summarize (created 2026-10-13): 1,000,000 / 4,000,
        // text+image+file→text, structured outputs, no tool calling or reasoning.
        Record(id: "scaledown/summarize", displayName: "ScaleDown: Summarize",
               capabilities: [.streaming, .vision],
               contextWindow: 1_000_000,
               maxOutputTokens: 4_000,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),

        // --- OpenRouter additions, 2026-10-14..2026-10-18 (live GET /api/v1/models +
        // models.dev `openrouter`) ---
        // DeepSeek V4.1 Flash 1017 (created 2026-10-17): 1,048,576 / 393,216 on OR,
        // text+image→text, tools + structured outputs, cache read pricing, reasoning
        // effort none/low/high/max (default high).
        Record(id: "deepseek/deepseek-v4.1-flash-1017", displayName: "DeepSeek: DeepSeek V4.1 Flash 1017",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 393_216,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Elorian: Glimpse (created 2026-10-16): 262,144 / 256,000, text+image+video→text
        // (`.videoInput` withheld until live-probed on OR), tools, reasoning toggle,
        // cache read pricing.
        Record(id: "elorian/glimpse", displayName: "Elorian: Glimpse",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 256_000,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // XingChen: Xing4.0 29B A4B (free) (created 2026-10-16): 262,144 / 235,929,
        // text-only, tools + structured outputs, reasoning toggle.
        Record(id: "xingchen-agi/xing4.0-29b-a4b:free", displayName: "XingChen: Xing4.0 29B A4B (free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 235_929,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Reflection: Beam 1.0 501B A23B (created 2026-10-15): 1,048,576 / 943,718 on OR,
        // text-only, tools + structured outputs, cache read pricing, always-on reasoning
        // (`mandatory: true` on OR) with effort low..max (default high).
        Record(id: "reflection/beam-1.0-501b-a23b", displayName: "Reflection: Beam 1.0 501B A23B",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Moondream 3 Preview & Moondream 3.1 (created 2026-10-15): 32,000 / 4,096,
        // text+image→text, structured outputs, reasoning toggle, no tool calling.
        Record(id: "moondream/moondream3-preview", displayName: "Moondream: Moondream 3 Preview",
               capabilities: [.streaming, .vision, .reasoning],
               contextWindow: 32_000,
               maxOutputTokens: 4_096,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "moondream/moondream3.1-9b-a2b", displayName: "Moondream: Moondream 3.1",
               capabilities: [.streaming, .vision, .reasoning],
               contextWindow: 32_000,
               maxOutputTokens: 4_096,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Meta: Muse Spark Open (created 2026-10-15): 1,048,576 / 943,718 on OR,
        // text+image+audio+file+video→text (`.videoInput` and `.nativePDF` withheld on OR),
        // tools, cache read pricing, always-on reasoning (`low..xhigh`, default `xhigh`).
        Record(id: "meta/muse-spark-open", displayName: "Meta: Muse Spark Open",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .xhigh,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        // NVIDIA: Nemotron 3.5 Super VL + (free) (created 2026-10-15):
        // paid is 1,048,576 / 235,929 with cache read pricing; free is 1,000,000 / 131,072.
        // Both accept text+image (`.videoInput` withheld until live-probed on OR), tools,
        // and reasoning toggle.
        Record(id: "nvidia/nemotron-3.5-super-vl", displayName: "NVIDIA: Nemotron 3.5 Super VL",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 235_929,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "nvidia/nemotron-3.5-super-vl:free", displayName: "NVIDIA: Nemotron 3.5 Super VL (free)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Unbiased Pareto 26.10, Latest alias, and 26.9 (created 2026-10-14):
        // text+image→text, tools, cache read pricing, no reasoning parameters.
        Record(id: "unbiased/pareto-26.10", displayName: "Pareto 26.10",
               capabilities: [.streaming, .toolCalling, .vision, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "~unbiased/pareto-latest", displayName: "Pareto Latest",
               capabilities: [.streaming, .toolCalling, .vision, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        Record(id: "unbiased/pareto-26.9", displayName: "Pareto 26.9",
               capabilities: [.streaming, .toolCalling, .vision, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 131_072,
               reasoningConfig: nil,
               isFullySupported: true, isSeeded: false),
        // LiquidAI: LFM2.5-24B-A2B (created 2026-10-14): 128,000 / 8,192,
        // text-only, tools + structured outputs, cache read pricing, reasoning toggle.
        Record(id: "liquid/lfm-2.5-24b-a2b", displayName: "LiquidAI: LFM2.5-24B-A2B",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 128_000,
               maxOutputTokens: 8_192,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Google: Gemini 4 Argon (batch) (created 2026-10-14): `:batch` endpoint variant
        // of `google/gemini-4-argon` — catalog-only (`isFullySupported: false`), matching
        // `anthropic/claude-sonnet-5.5:batch` and `anthropic/claude-haiku-5.5:batch`.
        Record(id: "google/gemini-4-argon:batch", displayName: "Google: Gemini 4 Argon (batch)",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: false, isSeeded: false),
        // MiniMax: MiniMax M3.1 Flash (free) (live /models `created` 2026-10-19):
        // 1,000,000 / 524,288, text+image+video input (`.vision` claimed,
        // `.videoInput` withheld on OpenRouter), tools + structured outputs,
        // always-on reasoning effort low..max (default max).
        Record(id: "minimax/minimax-m3.1-flash:free", displayName: "MiniMax: MiniMax M3.1 Flash (free)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_000_000,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Inception: Mercury 3 (live /models `created` 2026-10-16 +
        // docs.inceptionlabs.ai/capabilities/reasoning-efforts.md): 1,000,000 /
        // 131,072, text-only, tools + structured outputs, cached-input pricing
        // ($0.01/M) → promptCaching, reasoning effort none/low/medium/high
        // (default low per Inception docs).
        Record(id: "inception/mercury-3", displayName: "Inception: Mercury 3",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .low,
                   supportedEfforts: [.none, .low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // MiniMax: MiniMax M3.1 Flash (paid, live /api/v1/models `created` 2026-10-19):
        // 1,048,576 / 524,288, text+image(+video upstream, withheld on OpenRouter),
        // tools + structured outputs, cached-input pricing ($0.015/M) → promptCaching,
        // mandatory reasoning effort low..max (default max).
        Record(id: "minimax/minimax-m3.1-flash", displayName: "MiniMax: MiniMax M3.1 Flash",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Recursive: Flint (free) (live /api/v1/models `created` 2026-10-21):
        // 262,144 / 235,929, text-only, tools + structured outputs, mandatory
        // reasoning (`mandatory: true, default_enabled: true`) with no
        // `reasoning_effort` in `supported_parameters` (toggle locked on).
        Record(id: "recursive/flint-v1.0:free", displayName: "Recursive: Flint (free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 235_929,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // MoonshotAI: Kimi K3.1 Pro (live /api/v1/models `created` 2026-10-23):
        // 1,048,576 / 943,718, text+image(+video upstream, withheld on OpenRouter),
        // tools + structured outputs, cached-input pricing ($0.20/M) → promptCaching,
        // reasoning (`mandatory: false, default_enabled: true,
        // supported_efforts: ["max", "high", "low", "none"], default_effort: "max"`).
        // Omits `temperature`/`top_p` from `supported_parameters`.
        Record(id: "moonshotai/kimi-k3.1-pro", displayName: "MoonshotAI: Kimi K3.1 Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // OpenAI GPT-6.1 Terra, Pro, and Batch variants (live /api/v1/models `created`
        // 2026-10-26): 1,050,000 context / 128,000 max_completion_tokens; text+image+file→text;
        // tool calling, prompt caching, native PDF, structured outputs. Base + `:batch`
        // report `reasoning.mandatory: false` with `supported_efforts: ["max", "xhigh",
        // "high", "medium", "low", "none"]` (default `medium`); Pro + `pro:batch` report
        // `reasoning.mandatory: true` with `supported_efforts: ["max", "xhigh", "high",
        // "medium", "low"]` (no `none`, default `medium`). Omits `temperature`/`top_p`
        // from `supported_parameters` on all four.
        Record(id: "openai/gpt-6.1-terra", displayName: "OpenAI: GPT-6.1 Terra",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.none, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6.1-terra-pro", displayName: "OpenAI: GPT-6.1 Terra Pro",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6.1-terra:batch", displayName: "OpenAI: GPT-6.1 Terra (Batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.none, .low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "openai/gpt-6.1-terra-pro:batch", displayName: "OpenAI: GPT-6.1 Terra Pro (Batch)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF],
               contextWindow: 1_050_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        // Gemini 4 Hydrogen & Carbon (OpenRouter live /api/v1/models + /endpoints + RSC,
        // 2026-11-12): 1,048,576 / 943,718, audio+image+file+text(+video withheld without live probe),
        // mandatory reasoning (`is_mandatory_reasoning: true`), Web Search ($0.014/req),
        // custom sampling omitted via GeminiModelConstants.
        Record(id: "google/gemini-4-hydrogen", displayName: "Google: Gemini 4 Hydrogen",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        Record(id: "google/gemini-4-carbon", displayName: "Google: Gemini 4 Carbon",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Thinking Machines: Inkling 2 Small (paid twin of `:free`; live /api/v1/models):
        // 1,048,576 / 943,718, text+image, tools + structured outputs, cached-input ($0.03/M),
        // mandatory reasoning (`is_mandatory_reasoning: true`, minimal..max, default high).
        Record(id: "thinkingmachines/inkling-2-small", displayName: "Thinking Machines: Inkling 2 Small",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.minimal, .low, .medium, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Nex AGI: Nex-N2.6 (live /api/v1/models + RSC, 2026-11-10): 262,144 / 235,929,
        // text+image, tools + structured outputs, cached-input ($0.024/M),
        // mandatory reasoning (`is_mandatory_reasoning: true`, medium/high, default high).
        Record(id: "nex-agi/nex-n2.6", displayName: "Nex AGI: Nex-N2.6",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 262_144,
               maxOutputTokens: 235_929,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.medium, .high]),
               isFullySupported: true, isSeeded: false),
        // Baidu: ERNIE-Light-DT-1.0 (live /api/v1/models + RSC, 2026-11-10): 1,024,000 / 131,072,
        // text-only, tools + structured outputs, cached-input ($0.113/M),
        // optional reasoning (`is_mandatory_reasoning: false`, none/low/high/max, default max).
        Record(id: "baidu/ernie-light-dt-1.0-intl", displayName: "Baidu: ERNIE-Light-DT-1.0",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_024_000,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Baidu: ERNIE-5.5-Flash-Preview (free) (live /api/v1/models + RSC, 2026-11-10):
        // 1,024,000 / 921,600, text-only, tools + structured outputs, no paid cache,
        // mandatory reasoning (`is_mandatory_reasoning: true`, only `high`).
        Record(id: "baidu/ernie-5.5-flash-preview:free", displayName: "Baidu: ERNIE-5.5-Flash-Preview (free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 1_024_000,
               maxOutputTokens: 921_600,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.high]),
               isFullySupported: true, isSeeded: false),
        // inclusionAI: Ling 3.2 Flash (free) (live /api/v1/models + RSC, 2026-11-13):
        // 1,048,576 / 262,144, text+image, tools + structured outputs, no paid cache,
        // optional toggle reasoning (`is_mandatory_reasoning: false`, `supports_reasoning_effort: false`).
        Record(id: "inclusionai/ling-3.2-flash:free", displayName: "inclusionAI: Ling 3.2 Flash (free)",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning],
               contextWindow: 1_048_576,
               maxOutputTokens: 262_144,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Batch-only twins (`:batch` async pricing/batch queue; catalog-only `isFullySupported: false`).
        Record(id: "google/gemini-4-hydrogen:batch", displayName: "Google: Gemini 4 Hydrogen (batch)",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high, .xhigh]),
               isFullySupported: false, isSeeded: false),
        Record(id: "google/gemini-4-carbon:batch", displayName: "Google: Gemini 4 Carbon (batch)",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .medium,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: false, isSeeded: false),
        Record(id: "anthropic/claude-fable-5.2:batch", displayName: "Anthropic: Claude Fable 5.2 (batch)",
               capabilities: [.streaming, .toolCalling, .reasoning, .vision, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 128_000,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: false, isSeeded: false),

        // --- December 2026 model census additions (live /api/v1/models & /api/v1/images/models) ---
        Record(id: "minimax/minimax-m4", displayName: "MiniMax: MiniMax M4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_000_000,
               maxOutputTokens: 524_288,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.low, .medium, .high, .xhigh, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "z-ai/glm-5.4", displayName: "Z.ai: GLM 5.4",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        Record(id: "amazon/ergo-1.0", displayName: "Amazon Ergo",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "amazon/ergo-1.0:tee", displayName: "Amazon Ergo (TEE)",
               capabilities: [.streaming, .toolCalling, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 131_072,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "stepfun/step-5", displayName: "StepFun: Step 5",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "recursive/flint-v1.1:free", displayName: "Recursive: Flint 1.1 (free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 235_929,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        Record(id: "~recursive/flint-latest:free", displayName: "Recursive: Flint Latest (free)",
               capabilities: [.streaming, .toolCalling, .reasoning],
               contextWindow: 262_144,
               maxOutputTokens: 235_929,
               reasoningConfig: ModelReasoningConfig(type: .toggle),
               isFullySupported: true, isSeeded: false),
        // Catalog-only (blocked-adapter): single-shot tool-call predictor (`supported_parameters`:
        // `tool_choice`/`tools` only) that never emits final assistant text.
        Record(id: "scaledown/toolcall:free", displayName: "ScaleDown: Toolcall (free)",
               capabilities: [.toolCalling],
               contextWindow: 1_000_000,
               maxOutputTokens: 900_000,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "~google/gemini-hydrogen-latest", displayName: "Google: Gemini Hydrogen Latest",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
               isFullySupported: true, isSeeded: false),
        Record(id: "~google/gemini-carbon-latest", displayName: "Google: Gemini Carbon Latest",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .high),
               isFullySupported: true, isSeeded: false),
        Record(id: "~google/gemini-helium-latest", displayName: "Google: Gemini Helium Latest",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.minimal, .low, .medium, .high, .xhigh]),
               isFullySupported: true, isSeeded: false),
        Record(id: "~google/gemini-neon-latest", displayName: "Google: Gemini Neon Latest",
               capabilities: [.streaming, .toolCalling, .vision, .audio, .nativePDF, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 65_536,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .high,
                   supportedEfforts: [.low, .medium, .high]),
               isFullySupported: true, isSeeded: false),
        Record(id: "~moonshotai/kimi-pro-latest", displayName: "MoonshotAI: Kimi Pro Latest",
               capabilities: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching],
               contextWindow: 1_048_576,
               maxOutputTokens: 943_718,
               reasoningConfig: ModelReasoningConfig(
                   type: .effort, defaultEffort: .max,
                   supportedEfforts: [.none, .low, .high, .max]),
               isFullySupported: true, isSeeded: false),
        // Catalog-only (blocked-adapter): OpenRouter Images API (`/api/v1/images/models`),
        // not callable on `/chat/completions`.
        Record(id: "recraft/recraft-v2", displayName: "Recraft: Recraft V2",
               capabilities: [.imageGeneration],
               contextWindow: 65_536,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
        Record(id: "black-forest-labs/flux-3-1-image", displayName: "Black Forest Labs: FLUX 3.1 Image",
               capabilities: [.vision, .imageGeneration],
               contextWindow: 65_536,
               reasoningConfig: nil,
               isFullySupported: false, isSeeded: false),
    ]
}
