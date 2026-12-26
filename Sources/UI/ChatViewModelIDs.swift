import Foundation

// MARK: - Static Model ID Sets

/// Model-family identification constants used by ChatView to detect
/// feature-specific capabilities that aren't yet surfaced through ModelInfo.
extension ChatView {

    static let openAIImageGenerationModelIDs: Set<String> = OpenAIImageModelSupport.imageGenerationModelIDs

    static let xAIImageGenerationModelIDs: Set<String> = XAIModelSupport.imageGenerationModelIDs

    static let xAIVideoGenerationModelIDs: Set<String> = [
        "grok-imagine-video",
        "grok-imagine-video-1.5-preview",
        "grok-imagine-video-1.5-2026-05-30",
    ]

    static let geminiImageGenerationModelIDs: Set<String> = [
        "gemini-3-pro-image-preview",
        "gemini-nano-banana-3",
        "gemini-nano-banana-2.1",
        "gemini-3.1-flash-image-preview",
        "gemini-2.5-flash-image",
    ]

    static let googleVideoGenerationModelIDs: Set<String> = [
        "veo-2",
        "veo-3",
        "gemini-omni-1.2-flash",
        "gemini-omni-1.1-flash",
        "gemini-omni-flash-preview",
    ]

    static let openAIAudioInputModelIDs: Set<String> = [
        "gpt-6.3-astra",
        "gpt-6.3-astra-healthcare",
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

    static let mistralAudioInputModelIDs: Set<String> = [
        "voxtral-large-latest",
        "voxtral-small-latest",
    ]

    static let mistralTranscriptionOnlyModelIDs: Set<String> = [
        "voxtral-mini-2602",
        "voxtral-mini-latest",
        "voxtral-mini-transcribe-3-0",
        "voxtral-small-transcribe-3-0",
    ]

    static let geminiAudioInputModelIDs: Set<String> = [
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
        "gemini-3-flash-preview",
        "gemini-3.1-flash-lite-preview",
        "gemini-3.1-flash-lite",
        "gemini-2.5",
        "gemini-2.5-pro",
        "gemini-2.5-flash",
        "gemini-2.5-flash-lite",
        "gemini-2.0-flash",
        "gemini-2.0-flash-lite",
    ]

    static let qwenAudioInputModelIDs: Set<String> = [
        "qwen3-asr-4b",
        "qwen3-asr-0.6b",
        "qwen3-omni-30b-a3b-instruct",
        "qwen3-omni-30b-a3b-thinking",
    ]

    static let fireworksAudioInputModelIDs: Set<String> = [
        "qwen3-asr-4b",
        "qwen3-asr-0.6b",
        "qwen3-omni-30b-a3b-instruct",
        "qwen3-omni-30b-a3b-thinking",
        "fireworks/qwen3-asr-4b",
        "fireworks/qwen3-asr-0.6b",
        "fireworks/qwen3-omni-30b-a3b-instruct",
        "fireworks/qwen3-omni-30b-a3b-thinking",
        "accounts/fireworks/models/qwen3-asr-4b",
        "accounts/fireworks/models/qwen3-asr-0.6b",
        "accounts/fireworks/models/qwen3-omni-30b-a3b-instruct",
        "accounts/fireworks/models/qwen3-omni-30b-a3b-thinking",
    ]

    static let compatibleAudioInputModelIDs: Set<String> = {
        openAIAudioInputModelIDs
            .union(mistralAudioInputModelIDs)
            .union(qwenAudioInputModelIDs)
            .union(geminiAudioInputModelIDs)
    }()

    static let vertexGemini25TextModelIDs: Set<String> = [
        "gemini-2.5",
        "gemini-2.5-pro",
        "gemini-2.5-flash",
        "gemini-2.5-flash-lite",
    ]

    static let geminiPreferredModelOrder: [String] = [
        "gemini-helium",
        "gemini-4-argon",
        "gemini-4-carbon",
        "gemini-4-hydrogen",
        "gemini-3.1-pro-preview",
        "gemini-3-pro-preview",
        "gemini-3-pro",
        "gemini-3.8-flash",
        "gemini-3.7-flash",
        "gemini-3-flash-preview",
    ]
}
