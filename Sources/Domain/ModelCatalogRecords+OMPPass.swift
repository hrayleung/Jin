import Foundation

extension ModelCatalog {
    // MARK: omp pass (Stencil Cloud)
    //
    // Stencil Cloud (`https://cloud.stencil.so`, pass.omp.sh) serves each vendor's
    // models over its native wire while retaining the `<vendor>/` model ID prefix:
    //   - `anthropic/*` → `POST /v1/messages` (Anthropic Messages API, Bearer auth)
    //   - `openai/*`    → `POST /v1/responses` (OpenAI Responses API)
    //   - `google/*`, `deepseek/*`, `xai/*`, `zai/*` (and default) → `POST /v1/chat/completions`
    //
    // Source of truth: stencil.so/models, plus `packages/catalog/src/compat/rules/providers/stencil.kdl`,
    // `runtime/behavior.kdl`, and `provider-models/stencil.ts` in can1357/oh-my-pi
    // (verified 2026-12-30). Non-chat `/v1/systemone` judges (`jev-*`) and
    // non-streaming rankers (`stencil/whiskers-*`) are excluded from chat records.
    // Grok Imagine runs through `POST /v1/images/*` and `fal/*` through `POST /v1/media/jobs`.

    private static let ompPassVisionReasoning: ModelCapability = [
        .streaming, .toolCalling, .vision, .reasoning, .promptCaching
    ]
    private static let ompPassAudioVisionReasoning: ModelCapability = [
        .streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching
    ]
    private static let ompPassTextReasoning: ModelCapability = [
        .streaming, .toolCalling, .reasoning, .promptCaching
    ]
    /// Cloud resumes a Gemini 4 reply past Google's 65,536-token request limit, up to 128k.
    private static let ompPassGemini4MaxOutputTokens = 131_072

    static let ompPassRecords: [Record] = [
        // Headline omp pass lineup (pass.omp.sh) & Stencil Cloud default model first.
        Record(
            id: "deepseek/deepseek-v4.1-flash",
            displayName: "DeepSeek V4.1 Flash",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_048_576,
            maxOutputTokens: 384_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .high,
                supportedEfforts: [.low, .high, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "anthropic/claude-opus-5-6",
            displayName: "Claude Opus 5.6",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_000_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .medium,
                supportedEfforts: [.low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "anthropic/claude-opus-5-5",
            displayName: "Claude Opus 5.5",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_000_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .medium,
                supportedEfforts: [.low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "openai/gpt-6.3-astra",
            displayName: "GPT-6.3 Astra",
            capabilities: ompPassAudioVisionReasoning,
            contextWindow: 1_050_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .medium,
                supportedEfforts: [.low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "google/gemini-4-neon",
            displayName: "Gemini 4 Neon",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_048_576,
            maxOutputTokens: ompPassGemini4MaxOutputTokens,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .high,
                supportedEfforts: [.low, .medium, .high, .xhigh]
            ),
            isFullySupported: true,
            isSeeded: true
        ),

        // Additional Stencil Cloud seeded chat models (`providers/stencil.kdl`).
        Record(
            id: "anthropic/claude-fable-5-2",
            displayName: "Claude Fable 5.2",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_000_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .high,
                supportedEfforts: [.low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "anthropic/claude-sonnet-5-6",
            displayName: "Claude Sonnet 5.6",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_000_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .medium,
                supportedEfforts: [.low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "anthropic/claude-sonnet-5-5",
            displayName: "Claude Sonnet 5.5",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_000_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .high,
                supportedEfforts: [.low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "anthropic/claude-haiku-5-5",
            displayName: "Claude Haiku 5.5",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_000_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .medium,
                supportedEfforts: [.low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "google/gemini-4-carbon",
            displayName: "Gemini 4 Carbon",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_048_576,
            maxOutputTokens: ompPassGemini4MaxOutputTokens,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .medium,
                supportedEfforts: [.low, .medium, .high]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "google/gemini-4-hydrogen",
            displayName: "Gemini 4 Hydrogen",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_048_576,
            maxOutputTokens: ompPassGemini4MaxOutputTokens,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .high,
                supportedEfforts: [.low, .medium, .high, .xhigh]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        // Cloud still lists Gemini Helium under its temporary `gemini-4-helium` alias.
        Record(
            id: "google/gemini-4-helium",
            displayName: "Gemini 4 Helium",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_048_576,
            maxOutputTokens: ompPassGemini4MaxOutputTokens,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .high,
                supportedEfforts: [.low, .medium, .high, .xhigh]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "openai/gpt-6.2-astra",
            displayName: "GPT-6.2 Astra",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_050_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .medium,
                supportedEfforts: [.low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "openai/gpt-6-astra",
            displayName: "GPT-6 Astra",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_050_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .medium,
                supportedEfforts: [.low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "openai/gpt-6.2-sol",
            displayName: "GPT-6.2 Sol",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_050_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .medium,
                supportedEfforts: [.low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "openai/gpt-6.1-terra",
            displayName: "GPT-6.1 Terra",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_050_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .medium,
                supportedEfforts: [.none, .low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "openai/gpt-6-luna",
            displayName: "GPT-6 Luna",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_050_000,
            maxOutputTokens: 128_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .medium,
                supportedEfforts: [.none, .low, .medium, .high, .xhigh, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        // Hosted by Stencil, text only, and always reasons.
        Record(
            id: "zai/glm-5.4",
            displayName: "GLM-5.4",
            capabilities: ompPassTextReasoning,
            contextWindow: 1_048_576,
            maxOutputTokens: 131_072,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .max,
                supportedEfforts: [.low, .high, .max]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        // xAI publishes no output limit for either Grok.
        Record(
            id: "xai/grok-4.7",
            displayName: "Grok 4.7",
            capabilities: ompPassVisionReasoning,
            contextWindow: 500_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .high,
                supportedEfforts: [.low, .medium, .high, .xhigh]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "xai/grok-4.3",
            displayName: "Grok 4.3",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_000_000,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .low,
                supportedEfforts: [.low, .medium, .high]
            ),
            isFullySupported: true,
            isSeeded: true
        ),
        // Free on Stencil Cloud, which publishes no output limit for it.
        Record(
            id: "meta/muse-glimmer-1.5",
            displayName: "Muse Glimmer 1.5",
            capabilities: ompPassVisionReasoning,
            contextWindow: 1_048_576,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .xhigh,
                supportedEfforts: [.low, .medium, .high, .xhigh]
            ),
            isFullySupported: true,
            isSeeded: true
        ),

        // Cloud keeps these off its roster, so discovery adds them. xAI publishes no context window for them.
        Record(
            id: "xai/grok-imagine-image-2.0",
            displayName: "Grok Imagine Image 2.0",
            capabilities: [.imageGeneration],
            contextWindow: ompPassMediaContextWindow,
            reasoningConfig: nil,
            isFullySupported: true,
            isSeeded: true
        ),
        Record(
            id: "xai/grok-imagine-image",
            displayName: "Grok Imagine Image",
            capabilities: [.imageGeneration],
            contextWindow: ompPassMediaContextWindow,
            reasoningConfig: nil,
            isFullySupported: true,
            isSeeded: true
        ),

        // The media models omp features, out of the roughly 780 on fal. Runs are billed to a budget of their own, so
        // none is added unasked.
        ompPassMediaRecord("fal/flux/schnell", "FLUX.1 [schnell]", .imageGeneration),
        ompPassMediaRecord("fal/fast-sdxl", "Stable Diffusion XL", .imageGeneration),
        ompPassMediaRecord("fal/nano-banana-pro", "Nano Banana Pro", .imageGeneration),
        ompPassMediaRecord("fal/kling-video/v3/pro/text-to-video", "Kling 3.0 Pro", .videoGeneration),
        ompPassMediaRecord("fal/veo3.1", "Veo 3.1", .videoGeneration),
        ompPassMediaRecord("fal/elevenlabs/tts/turbo-v2.5", "Turbo v2.5", .audioGeneration),
        ompPassMediaRecord("fal/elevenlabs/music", "ElevenLabs Music", .audioGeneration),
        ompPassMediaRecord("fal/meshy/v6/text-to-3d", "Meshy 6", .model3DGeneration),
    ]

    /// Media models have no context window. This one only bounds how far back in a chat Jin looks for a file to work on.
    static let ompPassMediaContextWindow = 32_768

    private static func ompPassMediaRecord(_ id: String, _ displayName: String, _ capabilities: ModelCapability) -> Record {
        Record(
            id: id,
            displayName: displayName,
            capabilities: capabilities,
            contextWindow: ompPassMediaContextWindow,
            reasoningConfig: nil,
            isFullySupported: true,
            isSeeded: false
        )
    }
}
