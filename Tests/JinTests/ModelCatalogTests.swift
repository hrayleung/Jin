import XCTest
@testable import Jin

final class ModelCatalogTests: XCTestCase {

    /// The exact OpenRouter slugs whose upstream was observed decoding a base64
    /// `video_url` data URL into real frames on 2026-08-22 (four-segment
    /// red/yellow/blue/black clip; each model named the colours back).
    ///
    /// `architecture.input_modalities` is NOT the source of truth here — it lists `video`
    /// for `stealth/ox-alpha`, which answers `400 Provider returned error` for one. Adding
    /// a slug to this set without a probe re-creates the bug where a video attachment is
    /// accepted by the composer and then discarded on the wire.
    static let openRouterVideoInputVerifiedModelIDs: Set<String> = [
        "google/gemini-3.1-flash-lite",
        "google/gemini-3.1-flash-lite-preview",
        "google/gemini-3.1-pro-preview",
        "google/gemini-3.5-flash",
        "google/gemini-3.5-flash-lite",
        "google/gemini-3.6-flash",
        "google/gemini-3.7-flash",
        "google/gemini-3.8-flash",
        "google/gemma-4-26b-a4b-it",
        "google/gemma-4-26b-a4b-it:free",
        "google/gemma-4-31b-it",
        "google/gemma-4-31b-it:free",
        "meta/muse-spark-1.1",
        "meta/muse-spark-1.2",
        "meta/muse-spark-1.3",
        "minimax/minimax-m3",
        "moonshotai/kimi-k3",
        "nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free",
        "perceptron/perceptron-mk1",
        "qwen/qwen3.5-plus-20260420",
        "qwen/qwen3.6-27b",
        "qwen/qwen3.6-35b-a3b",
        "qwen/qwen3.6-flash",
        "qwen/qwen3.6-plus",
        "qwen/qwen3.8-27b",
        "qwen/qwen3.8-max",
        "rekaai/reka-edge",
        "stepfun/step-3.7-flash",
        "xiaomi/mimo-v2.5",
        "z-ai/glm-5v-turbo",
        "~google/gemini-flash-latest",
        "~google/gemini-pro-latest",
        "~moonshotai/kimi-latest",
    ]

    /// Guards the OpenRouter `.videoInput` surface in both directions: nothing may be added
    /// without a live probe, and nothing already verified may silently regress.
    func testOpenRouterVideoInputClaimsMatchLiveProbedModels() {
        let claimed = Set(
            (ModelCatalog.orderedRecords[.openrouter] ?? [])
                .filter { $0.capabilities.contains(.videoInput) }
                .map(\.id)
        )
        XCTAssertEqual(
            claimed,
            Self.openRouterVideoInputVerifiedModelIDs,
            "unexpected: \(claimed.subtracting(Self.openRouterVideoInputVerifiedModelIDs).sorted()); "
                + "missing: \(Self.openRouterVideoInputVerifiedModelIDs.subtracting(claimed).sorted())"
        )
        XCTAssertFalse(claimed.contains("stealth/ox-alpha"))
    }

    /// Same guard for OpenCode Go. `/messages`-routed IDs (qwen*, minimax*) are excluded on
    /// purpose: Anthropic's schema has no video block, so the payload would be dropped even
    /// though those models read video fine on `/chat/completions`.
    func testOpenCodeGoVideoInputClaimsMatchLiveProbedModels() {
        let claimed = Set(
            (ModelCatalog.orderedRecords[.opencodeGo] ?? [])
                .filter { $0.capabilities.contains(.videoInput) }
                .map(\.id)
        )
        XCTAssertEqual(claimed, ["kimi-k3", "kimi-k2.7-code", "mimo-v2.5"])

        for rejected in ["ox-alpha-free", "kimi-k2.5", "kimi-k2.6", "glm-5.3", "deepseek-v4-flash-vision-exp", "longcat-2.0", "qwen3.8-flash"] {
            XCTAssertFalse(
                ModelCatalog.modelInfo(for: rejected, provider: .opencodeGo).capabilities.contains(.videoInput),
                "\(rejected) rejects video upstream"
            )
        }
        for messagesRouted in ["qwen3.8-max", "qwen3.8-flash", "qwen3.7-plus", "qwen3.5-plus", "minimax-m3"] {
            XCTAssertTrue(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint(messagesRouted), messagesRouted)
            XCTAssertFalse(
                ModelCatalog.modelInfo(for: messagesRouted, provider: .opencodeGo).capabilities.contains(.videoInput),
                "\(messagesRouted) is routed to /messages, which silently ignores video"
            )
        }
    }

    /// Google's own gateways carry `.video` through as `inlineData`, so every text model
    /// there takes video. Only the image-generation records are excluded. The Gemini 3.8
    /// Live records are excluded too — they are Live API (WebSocket realtime) models that
    /// never pass through `generateContent`/`inlineData` at all — and so are the 3.8 TTS
    /// records, which are text-to-speech endpoints, not chat models.
    func testGeminiAndVertexTextModelsClaimVideoInput() {
        let liveAPIModelIDs: Set<String> = [
            "gemini-3.8-live",
            "gemini-3.8-live-extended-thinking",
            "gemini-3.8-flash-tts",
            "gemini-3.8-flash-lite-tts",
        ]
        for provider in [ProviderType.gemini, .vertexai] {
            for record in ModelCatalog.orderedRecords[provider] ?? [] {
                guard !liveAPIModelIDs.contains(record.id) else { continue }
                guard !record.capabilities.contains(.imageGeneration),
                      !record.capabilities.contains(.videoGeneration) else {
                    XCTAssertFalse(record.capabilities.contains(.videoInput), "\(provider) \(record.id)")
                    continue
                }
                XCTAssertTrue(
                    record.capabilities.contains(.videoInput),
                    "\(provider) \(record.id) should accept video input"
                )
            }
        }
    }

    func testMistralMedium35CatalogUsesExactOfficialID() {
        let model = ModelCatalog.modelInfo(
            for: "mistral-medium-3.5",
            provider: .mistral
        )

        XCTAssertEqual(model.name, "Mistral Medium 3.5")
        XCTAssertEqual(model.contextWindow, 262_144)
        XCTAssertNil(model.maxOutputTokens)
        XCTAssertEqual(model.capabilities, [.streaming, .toolCalling, .vision, .reasoning])
        XCTAssertEqual(model.reasoningConfig?.type, .effort)
        XCTAssertEqual(model.reasoningConfig?.defaultEffort, .high)
        XCTAssertTrue(JinModelSupport.isFullySupported(providerType: .mistral, modelID: "mistral-medium-3.5"))

        let seeded = ModelCatalog.seededModels(for: .mistral)
        XCTAssertTrue(seeded.contains(where: { $0.id == "mistral-medium-3.5" }))
    }

    func testMistralMedium35SimilarIDsUseConservativeFallback() {
        let custom = ModelCatalog.modelInfo(
            for: "mistral-medium-3.5-custom",
            provider: .mistral
        )

        XCTAssertEqual(custom.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(custom.contextWindow, 128_000)
        XCTAssertNil(custom.maxOutputTokens)
        XCTAssertNil(custom.reasoningConfig)
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .mistral, modelID: "mistral-medium-3.5-custom"))
    }

    func testUnknownGeminiAndVertexIDsUseConservativeFallback() {
        let gemini = ModelCatalog.modelInfo(
            for: "gemini-3-pro-preview-custom",
            provider: .gemini,
            name: "Custom Gemini"
        )
        XCTAssertEqual(gemini.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(gemini.contextWindow, 128_000)
        XCTAssertNil(gemini.reasoningConfig)

        let vertex = ModelCatalog.modelInfo(
            for: "gemini-2.5-pro-experimental",
            provider: .vertexai,
            name: "Custom Vertex"
        )
        XCTAssertEqual(vertex.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(vertex.contextWindow, 128_000)
        XCTAssertNil(vertex.reasoningConfig)
    }

    func testCloudflareRequiresExactCompoundIDMatches() {
        let known = ModelCatalog.modelInfo(
            for: "openai/gpt-5.2",
            provider: .cloudflareAIGateway
        )
        XCTAssertTrue(known.capabilities.contains(.vision))
        XCTAssertFalse(known.capabilities.contains(.nativePDF))

        let unknown = ModelCatalog.modelInfo(
            for: "openai/gpt-5.2-custom",
            provider: .cloudflareAIGateway
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testVercelAIGatewayRequiresExactIDMatches() {
        let known = ModelCatalog.modelInfo(
            for: "anthropic/claude-sonnet-4.6",
            provider: .vercelAIGateway
        )
        XCTAssertTrue(known.capabilities.contains(.reasoning))
        XCTAssertTrue(known.capabilities.contains(.vision))

        let unknown = ModelCatalog.modelInfo(
            for: "anthropic/claude-sonnet-4.6-custom",
            provider: .vercelAIGateway
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testVercelAIGatewayCatalogUsesExactProviderPrefixedIDs() {
        let gpt = ModelCatalog.modelInfo(
            for: "openai/gpt-5.3-codex",
            provider: .vercelAIGateway
        )
        XCTAssertEqual(gpt.contextWindow, 400_000)
        XCTAssertTrue(gpt.capabilities.contains(.reasoning))
        XCTAssertTrue(gpt.capabilities.contains(.promptCaching))

        let gemini = ModelCatalog.modelInfo(
            for: "google/gemini-3.1-pro-preview",
            provider: .vercelAIGateway
        )
        XCTAssertEqual(gemini.contextWindow, 1_048_576)
        XCTAssertTrue(gemini.capabilities.contains(.vision))
        XCTAssertTrue(gemini.capabilities.contains(.reasoning))

        let gemma4 = ModelCatalog.modelInfo(
            for: "google/gemma-4-31b-it",
            provider: .vercelAIGateway
        )
        XCTAssertEqual(gemma4.contextWindow, 262_144)
        XCTAssertEqual(gemma4.maxOutputTokens, 131_072)
        XCTAssertTrue(gemma4.capabilities.contains(.toolCalling))
        XCTAssertTrue(gemma4.capabilities.contains(.vision))
        XCTAssertTrue(gemma4.capabilities.contains(.reasoning))
        XCTAssertFalse(gemma4.capabilities.contains(.nativePDF))
    }

    func testOpenRouterGemma4CatalogUsesExactProviderPrefixedIDs() {
        let gemma31 = ModelCatalog.modelInfo(
            for: "google/gemma-4-31b-it",
            provider: .openrouter
        )
        XCTAssertEqual(gemma31.contextWindow, 262_144)
        XCTAssertEqual(gemma31.maxOutputTokens, 131_072)
        XCTAssertTrue(gemma31.capabilities.contains(.toolCalling))
        XCTAssertTrue(gemma31.capabilities.contains(.vision))
        XCTAssertTrue(gemma31.capabilities.contains(.reasoning))

        let gemma26 = ModelCatalog.modelInfo(
            for: "google/gemma-4-26b-a4b-it",
            provider: .openrouter
        )
        XCTAssertEqual(gemma26.contextWindow, 262_144)
        XCTAssertEqual(gemma26.maxOutputTokens, 262_144)
        XCTAssertTrue(gemma26.capabilities.contains(.toolCalling))
        XCTAssertTrue(gemma26.capabilities.contains(.vision))
        XCTAssertTrue(gemma26.capabilities.contains(.reasoning))
    }

    func testOpenRouterGPT54Image2CatalogUsesExactProviderPrefixedID() {
        let model = ModelCatalog.modelInfo(
            for: "openai/gpt-5.4-image-2",
            provider: .openrouter
        )

        XCTAssertEqual(model.contextWindow, 272_000)
        XCTAssertEqual(model.maxOutputTokens, 128_000)
        XCTAssertTrue(model.capabilities.contains(.streaming))
        XCTAssertTrue(model.capabilities.contains(.vision))
        XCTAssertTrue(model.capabilities.contains(.reasoning))
        XCTAssertTrue(model.capabilities.contains(.promptCaching))
        XCTAssertTrue(model.capabilities.contains(.imageGeneration))
        XCTAssertFalse(model.capabilities.contains(.toolCalling))
        XCTAssertFalse(model.capabilities.contains(.nativePDF))
        XCTAssertEqual(model.reasoningConfig?.type, .effort)
        XCTAssertEqual(model.reasoningConfig?.defaultEffort, ReasoningEffort.none)
    }

    func testOpenRouterDeepSeekV4CatalogUsesExactProviderPrefixedIDs() {
        let flash = ModelCatalog.modelInfo(
            for: "deepseek/deepseek-v4-flash",
            provider: .openrouter
        )
        XCTAssertEqual(flash.name, "DeepSeek V4 Flash")
        XCTAssertEqual(flash.contextWindow, 1_048_576)
        XCTAssertEqual(flash.maxOutputTokens, 384_000)
        XCTAssertEqual(flash.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(flash.reasoningConfig?.type, .effort)
        XCTAssertEqual(flash.reasoningConfig?.defaultEffort, .high)

        let pro = ModelCatalog.modelInfo(
            for: "deepseek/deepseek-v4-pro",
            provider: .openrouter
        )
        XCTAssertEqual(pro.name, "DeepSeek V4 Pro")
        XCTAssertEqual(pro.contextWindow, 1_048_576)
        XCTAssertEqual(pro.maxOutputTokens, 384_000)
        XCTAssertEqual(pro.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(pro.reasoningConfig?.type, .effort)
        XCTAssertEqual(pro.reasoningConfig?.defaultEffort, .high)

        let unknown = ModelCatalog.modelInfo(
            for: "deepseek/deepseek-v4-pro-custom",
            provider: .openrouter
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.maxOutputTokens)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testTogetherDeepSeekV4ProCatalogUsesExactProviderID() {
        let pro = ModelCatalog.modelInfo(
            for: "deepseek-ai/DeepSeek-V4-Pro",
            provider: .together
        )
        XCTAssertEqual(pro.name, "DeepSeek V4 Pro")
        XCTAssertEqual(pro.contextWindow, 524_288)
        XCTAssertNil(pro.maxOutputTokens)
        XCTAssertEqual(pro.capabilities, [.streaming, .toolCalling, .reasoning])
        XCTAssertEqual(pro.reasoningConfig?.type, .effort)
        XCTAssertEqual(pro.reasoningConfig?.defaultEffort, .high)

        let flash = ModelCatalog.modelInfo(
            for: "deepseek-ai/DeepSeek-V4-Flash",
            provider: .together
        )
        XCTAssertEqual(flash.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(flash.contextWindow, 128_000)
        XCTAssertNil(flash.maxOutputTokens)
        XCTAssertNil(flash.reasoningConfig)

        XCTAssertFalse(ModelCatalog.seededModels(for: .together).contains(where: { $0.id == "deepseek-ai/DeepSeek-V4-Pro" }))
    }

    func testTogetherDeepSeekV4GAAndQwen38CatalogUsesExactProviderIDs() {
        let pro = ModelCatalog.modelInfo(
            for: "deepseek-ai/DeepSeek-V4-Pro-0813",
            provider: .together
        )
        XCTAssertEqual(pro.name, "DeepSeek V4 Pro 0813")
        XCTAssertEqual(pro.contextWindow, 1_048_576)
        XCTAssertEqual(pro.maxOutputTokens, 384_000)
        XCTAssertEqual(pro.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(pro.reasoningConfig?.defaultEffort, .high)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .together,
                modelID: "deepseek-ai/DeepSeek-V4-Pro-0813"
            ),
            [.low, .high, .max]
        )
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .together,
            modelID: "deepseek-ai/DeepSeek-V4-Pro-0813"
        ))

        let flash = ModelCatalog.modelInfo(
            for: "deepseek-ai/DeepSeek-V4-Flash-0731",
            provider: .together
        )
        XCTAssertEqual(flash.contextWindow, 1_000_000)
        XCTAssertEqual(flash.maxOutputTokens, 384_000)
        XCTAssertEqual(flash.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])

        let qwen = ModelCatalog.modelInfo(
            for: "Qwen/Qwen3.8-2.4T-A95B",
            provider: .together
        )
        XCTAssertEqual(qwen.name, "Qwen3.8 Max")
        XCTAssertEqual(qwen.contextWindow, 256_000)
        XCTAssertEqual(qwen.maxOutputTokens, 131_072)
        XCTAssertEqual(qwen.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertFalse(qwen.capabilities.contains(.vision))
        XCTAssertEqual(qwen.reasoningConfig?.defaultEffort, .xhigh)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .together,
                modelID: "Qwen/Qwen3.8-2.4T-A95B"
            ),
            [.low, .high, .xhigh]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .together,
            modelID: "Qwen/Qwen3.8-2.4T-A95B"
        ))

        for id in ["deepseek-ai/DeepSeek-V4-Pro-0813-custom", "Qwen/Qwen3.8-2.4T-A95B-custom"] {
            let unknown = ModelCatalog.modelInfo(for: id, provider: .together)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], id)
            XCTAssertEqual(unknown.contextWindow, 128_000, id)
            XCTAssertNil(unknown.reasoningConfig, id)
        }
    }

    func testOpenRouterSeedanceCatalogUsesExactVideoModelIDs() {
        let seedance20 = ModelCatalog.modelInfo(
            for: "bytedance/seedance-2.0",
            provider: .openrouter
        )
        XCTAssertTrue(seedance20.capabilities.contains(.videoGeneration))
        XCTAssertFalse(seedance20.capabilities.contains(.streaming))
        XCTAssertEqual(seedance20.contextWindow, 32_768)
        XCTAssertNil(seedance20.maxOutputTokens)
        XCTAssertNil(seedance20.reasoningConfig)

        let seedance25 = ModelCatalog.modelInfo(
            for: "bytedance/seedance-2.5",
            provider: .openrouter
        )
        XCTAssertEqual(seedance25.name, "Seedance 2.5")
        XCTAssertTrue(seedance25.capabilities.contains(.videoGeneration))
        XCTAssertFalse(seedance25.capabilities.contains(.streaming))
        XCTAssertEqual(seedance25.contextWindow, 32_768)
        XCTAssertNil(seedance25.maxOutputTokens)
        XCTAssertNil(seedance25.reasoningConfig)

        let unknown = ModelCatalog.modelInfo(
            for: "bytedance/seedance-2.0-custom",
            provider: .openrouter
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testOpenRouterSeedance25ModelSupportMatchesVideosModelsAPI() {
        let modelID = "bytedance/seedance-2.5"

        XCTAssertEqual(
            OpenRouterVideoModelSupport.supportedDurations(for: modelID),
            [4, 6, 8, 10, 12, 15, 20, 25, 30]
        )
        XCTAssertEqual(
            OpenRouterVideoModelSupport.supportedResolutions(for: modelID),
            [.res480p, .res720p]
        )
        XCTAssertEqual(
            OpenRouterVideoModelSupport.supportedAspectRatios(for: modelID),
            [
                .ratio1x1, .ratio16x9, .ratio9x16, .ratio4x3, .ratio3x4, .ratio21x9,
            ]
        )
        XCTAssertFalse(
            OpenRouterVideoModelSupport.supportedAspectRatios(for: modelID).contains(.ratio9x21)
        )
        XCTAssertTrue(OpenRouterVideoModelSupport.supportsAudio(for: modelID))
        XCTAssertTrue(OpenRouterVideoModelSupport.supportsWatermark(for: modelID))
        XCTAssertEqual(OpenRouterVideoModelSupport.providerPassthroughSlug(for: modelID), "seed")
    }

    func testVerifiedKimiK26CatalogMetadataUsesExactProviderIDs() {
        let opencode = ModelCatalog.modelInfo(
            for: "kimi-k2.6",
            provider: .opencodeGo
        )
        XCTAssertEqual(opencode.contextWindow, 262_144)
        XCTAssertNil(opencode.maxOutputTokens)
        XCTAssertTrue(opencode.capabilities.contains(.vision))
        XCTAssertTrue(opencode.capabilities.contains(.reasoning))
        XCTAssertEqual(opencode.reasoningConfig?.defaultEffort, .medium)

        let openRouter = ModelCatalog.modelInfo(
            for: "moonshotai/kimi-k2.6",
            provider: .openrouter
        )
        XCTAssertEqual(openRouter.contextWindow, 262_144)
        XCTAssertEqual(openRouter.maxOutputTokens, 262_144)
        XCTAssertTrue(openRouter.capabilities.contains(.vision))
        XCTAssertTrue(openRouter.capabilities.contains(.reasoning))
        XCTAssertTrue(openRouter.capabilities.contains(.promptCaching))
        XCTAssertEqual(openRouter.reasoningConfig?.defaultEffort, .medium)

        let fireworks = ModelCatalog.modelInfo(
            for: "fireworks/kimi-k2p6",
            provider: .fireworks
        )
        XCTAssertEqual(fireworks.contextWindow, 262_100)
        XCTAssertNil(fireworks.maxOutputTokens)
        XCTAssertTrue(fireworks.capabilities.contains(.vision))
        XCTAssertTrue(fireworks.capabilities.contains(.reasoning))
        XCTAssertFalse(fireworks.capabilities.contains(.promptCaching))
        XCTAssertEqual(fireworks.reasoningConfig?.defaultEffort, .medium)

        let fireworksAccount = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/kimi-k2p6",
            provider: .fireworks
        )
        XCTAssertEqual(fireworksAccount.contextWindow, 262_100)
        XCTAssertTrue(fireworksAccount.capabilities.contains(.vision))
        XCTAssertTrue(fireworksAccount.capabilities.contains(.reasoning))

        let vercel = ModelCatalog.modelInfo(
            for: "moonshotai/kimi-k2.6",
            provider: .vercelAIGateway
        )
        XCTAssertEqual(vercel.contextWindow, 262_144)
        XCTAssertEqual(vercel.maxOutputTokens, 262_144)
        XCTAssertTrue(vercel.capabilities.contains(.vision))
        XCTAssertTrue(vercel.capabilities.contains(.reasoning))
        XCTAssertTrue(vercel.capabilities.contains(.promptCaching))

        let cloudflare = ModelCatalog.modelInfo(
            for: "@cf/moonshotai/kimi-k2.6",
            provider: .cloudflareAIGateway
        )
        XCTAssertEqual(cloudflare.contextWindow, 262_144)
        XCTAssertNil(cloudflare.maxOutputTokens)
        XCTAssertTrue(cloudflare.capabilities.contains(.vision))
        XCTAssertTrue(cloudflare.capabilities.contains(.reasoning))
        XCTAssertTrue(cloudflare.capabilities.contains(.promptCaching))
    }

    func testOpenCodeGoMiMoV25CatalogUsesExactProviderIDs() {
        let mimoV25Pro = ModelCatalog.modelInfo(
            for: "mimo-v2.5-pro",
            provider: .opencodeGo
        )
        XCTAssertEqual(mimoV25Pro.contextWindow, 1_048_576)
        XCTAssertEqual(mimoV25Pro.maxOutputTokens, 131_072)
        XCTAssertFalse(mimoV25Pro.capabilities.contains(.vision))
        XCTAssertFalse(mimoV25Pro.capabilities.contains(.audio))
        XCTAssertTrue(mimoV25Pro.capabilities.contains(.toolCalling))
        XCTAssertTrue(mimoV25Pro.capabilities.contains(.reasoning))
        XCTAssertEqual(mimoV25Pro.reasoningConfig?.defaultEffort, .medium)

        let mimoV25 = ModelCatalog.modelInfo(
            for: "mimo-v2.5",
            provider: .opencodeGo
        )
        XCTAssertEqual(mimoV25.contextWindow, 1_048_576)
        XCTAssertEqual(mimoV25.maxOutputTokens, 131_072)
        XCTAssertTrue(mimoV25.capabilities.contains(.vision))
        XCTAssertTrue(mimoV25.capabilities.contains(.audio))
        XCTAssertTrue(mimoV25.capabilities.contains(.toolCalling))
        XCTAssertTrue(mimoV25.capabilities.contains(.reasoning))
        XCTAssertEqual(mimoV25.reasoningConfig?.defaultEffort, .medium)
    }

    func testOpenCodeGoAugust2026ModelsUseVerifiedMetadata() {
        // The three models opencode.ai/docs/go added to the Go plan (page updated 2026-08-02).
        let luna = ModelCatalog.modelInfo(for: "gpt-5.6-luna", provider: .opencodeGo)
        XCTAssertEqual(luna.contextWindow, 1_050_000)
        XCTAssertEqual(luna.maxOutputTokens, 128_000)
        XCTAssertEqual(luna.reasoningConfig?.type, .effort)
        XCTAssertEqual(luna.reasoningConfig?.defaultEffort, .medium)
        XCTAssertTrue(luna.capabilities.contains(.vision))
        XCTAssertTrue(luna.capabilities.contains(.promptCaching))
        // Not claimed: .opencodeGo is in the native-PDF deny arm and the gateway hosts no
        // code-interpreter, so claiming these would light up controls that do nothing.
        XCTAssertFalse(luna.capabilities.contains(.nativePDF))
        XCTAssertFalse(luna.capabilities.contains(.codeExecution))
        XCTAssertFalse(luna.capabilities.contains(.videoInput))

        let grok46 = ModelCatalog.modelInfo(for: "grok-4.6", provider: .opencodeGo)
        XCTAssertEqual(grok46.contextWindow, 500_000)
        XCTAssertNil(grok46.maxOutputTokens)
        XCTAssertEqual(grok46.reasoningConfig?.type, .effort)
        XCTAssertEqual(grok46.reasoningConfig?.defaultEffort, .high)
        XCTAssertTrue(grok46.capabilities.contains(.vision))
        XCTAssertTrue(grok46.capabilities.contains(.promptCaching))
        XCTAssertFalse(grok46.capabilities.contains(.nativePDF))
        XCTAssertFalse(grok46.capabilities.contains(.codeExecution))
        XCTAssertFalse(grok46.capabilities.contains(.videoInput))

        let grok = ModelCatalog.modelInfo(for: "grok-4.5", provider: .opencodeGo)
        XCTAssertEqual(grok.contextWindow, 500_000)
        // xAI publishes no separate output cap; recording one would default max_tokens to the
        // whole context window.
        XCTAssertNil(grok.maxOutputTokens)
        XCTAssertEqual(grok.reasoningConfig?.type, .effort)
        XCTAssertEqual(grok.reasoningConfig?.defaultEffort, .high)
        XCTAssertTrue(grok.capabilities.contains(.vision))
        XCTAssertFalse(grok.capabilities.contains(.nativePDF))
        XCTAssertFalse(grok.capabilities.contains(.codeExecution))

        let hy3 = ModelCatalog.modelInfo(for: "hy3", provider: .opencodeGo)
        XCTAssertEqual(hy3.contextWindow, 256_000)
        XCTAssertEqual(hy3.maxOutputTokens, 64_000)
        XCTAssertEqual(hy3.reasoningConfig?.type, .effort)
        XCTAssertEqual(hy3.reasoningConfig?.defaultEffort, .high)
        XCTAssertFalse(hy3.capabilities.contains(.vision))  // text-only input

        // hy3-preview shares Hy3's low/high-only band, so it must not default to `medium`.
        let hy3Preview = ModelCatalog.modelInfo(for: "hy3-preview", provider: .opencodeGo)
        XCTAssertEqual(hy3Preview.reasoningConfig?.defaultEffort, .high)

        let hy4 = ModelCatalog.modelInfo(for: "hy4-preview", provider: .opencodeGo)
        XCTAssertEqual(hy4.name, "Hy4 Preview")
        XCTAssertEqual(hy4.contextWindow, 1_000_000)
        XCTAssertEqual(hy4.maxOutputTokens, 64_000)
        XCTAssertEqual(hy4.capabilities, [.streaming, .toolCalling, .reasoning])
        XCTAssertEqual(hy4.reasoningConfig?.type, .effort)
        XCTAssertEqual(hy4.reasoningConfig?.defaultEffort, .high)
        XCTAssertFalse(hy4.capabilities.contains(.vision))
        XCTAssertFalse(hy4.capabilities.contains(.nativePDF))
        XCTAssertFalse(hy4.capabilities.contains(.videoInput))

        // All three are seeded, and glm-5.3 is OpenCode Go's first-launch default.
        let seeded = ModelCatalog.seededModels(for: .opencodeGo)
        XCTAssertEqual(seeded.first?.id, "glm-5.3")
        for id in ["gpt-5.6-luna", "grok-4.6", "grok-4.5", "hy3", "hy4-preview"] {
            XCTAssertTrue(seeded.contains(where: { $0.id == id }), "\(id) should be seeded")
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .opencodeGo), id)
        }

        // Near-miss IDs must fall back to the conservative default entry, not prefix-match.
        for id in ["gpt-5.6-luna-pro", "grok-4.6-custom", "grok-4.6-fast", "grok-4.5-fast", "hy3-custom", "hy4-preview-custom", "hy4-custom"] {
            let unknown = ModelCatalog.modelInfo(for: id, provider: .opencodeGo)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], id)
            XCTAssertEqual(unknown.contextWindow, 128_000, id)
            XCTAssertNil(unknown.reasoningConfig, id)
        }
    }

    func testOpenCodeGoQwen38MaxUsesVerifiedMetadata() {
        // Alibaba's 2026-08-03 flagship, live on the Go /models list the same day.
        // 1M context / 131,072 output per models.dev `opencode-go`, Alibaba Cloud's launch
        // note and Qwen Cloud's model page — the output cap is the Max line's first move off
        // qwen3.7-max's 65,536, so it must not be mirrored from the predecessor.
        let qwen38 = ModelCatalog.modelInfo(for: "qwen3.8-max", provider: .opencodeGo)
        XCTAssertEqual(qwen38.contextWindow, 1_000_000)
        XCTAssertEqual(qwen38.maxOutputTokens, 131_072)
        XCTAssertNotEqual(qwen38.maxOutputTokens, 65_536, "must not inherit qwen3.7-max's cap")
        XCTAssertTrue(qwen38.capabilities.contains(.toolCalling))
        XCTAssertTrue(qwen38.capabilities.contains(.vision))
        XCTAssertTrue(qwen38.capabilities.contains(.reasoning))

        // Reasoning is the Anthropic thinking-budget shape (it routes through /messages),
        // not an OpenAI effort — a `.effort` config here would serialize the wrong field.
        XCTAssertEqual(qwen38.reasoningConfig?.type, .budget)
        XCTAssertEqual(qwen38.reasoningConfig?.defaultBudget, 10_000)
        XCTAssertNil(qwen38.reasoningConfig?.defaultEffort)

        // models.dev lists video input, but /messages translation swaps .video parts for a
        // text notice — same policy as qwen3.7-plus / qwen3.5-plus. The gateway hosts no
        // PDF/code-execution tooling and .opencodeGo has no context-cache controls.
        XCTAssertFalse(qwen38.capabilities.contains(.videoInput))
        XCTAssertFalse(qwen38.capabilities.contains(.nativePDF))
        XCTAssertFalse(qwen38.capabilities.contains(.codeExecution))
        XCTAssertFalse(qwen38.capabilities.contains(.promptCaching))

        // Its thinking is toggleable (models.dev reasoning_options include a toggle), unlike
        // grok-4.6 / grok-4.5 on the same provider.
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(for: .opencodeGo, modelID: "qwen3.8-max"))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .opencodeGo, modelID: "grok-4.6"))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .opencodeGo, modelID: "grok-4.5"))

        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "qwen3.8-max", provider: .opencodeGo))
        let seeded = ModelCatalog.seededModels(for: .opencodeGo)
        XCTAssertTrue(seeded.contains(where: { $0.id == "qwen3.8-max" }))
        // Seeded, but not first: glm-5.3 stays OpenCode Go's first-launch default
        // (preferredModelID = models.first).
        XCTAssertEqual(seeded.first?.id, "glm-5.3")

        // Near-miss IDs must fall back to the conservative default entry, not prefix-match.
        for id in ["qwen3.8-max-preview", "qwen3.8-plus"] {
            let unknown = ModelCatalog.modelInfo(for: id, provider: .opencodeGo)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], id)
            XCTAssertEqual(unknown.contextWindow, 128_000, id)
            XCTAssertNil(unknown.reasoningConfig, id)
        }
    }

    func testOpenCodeGoMuseSpark12ContributorUsesVerifiedMetadata() {
        // Live `/zen/go/v1/models` serves Standard + Contributor. Both share Meta
        // limits and the always-on minimal..xhigh effort band so the composer
        // thinking-intensity control appears.
        for id in ["muse-spark-1.2", "muse-spark-1.2-contributor"] {
            let model = ModelCatalog.modelInfo(for: id, provider: .opencodeGo)
            XCTAssertEqual(model.contextWindow, 1_048_576, id)
            XCTAssertEqual(model.maxOutputTokens, 131_072, id)
            XCTAssertEqual(model.reasoningConfig?.type, .effort, id)
            XCTAssertEqual(model.reasoningConfig?.defaultEffort, .medium, id)
            XCTAssertTrue(model.capabilities.contains(.streaming), id)
            XCTAssertTrue(model.capabilities.contains(.toolCalling), id)
            XCTAssertTrue(model.capabilities.contains(.vision), id)
            XCTAssertTrue(model.capabilities.contains(.nativePDF), id)
            XCTAssertTrue(model.capabilities.contains(.reasoning), id)
            XCTAssertTrue(model.capabilities.contains(.promptCaching), id)
            XCTAssertFalse(model.capabilities.contains(.videoInput), id)
            XCTAssertFalse(model.capabilities.contains(.audio), id)
            XCTAssertFalse(model.capabilities.contains(.codeExecution), id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .opencodeGo), id)
            XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .opencodeGo, modelID: id), id)
            XCTAssertFalse(ModelCapabilityRegistry.supportsWebSearch(for: .opencodeGo, modelID: id), id)
        }

        XCTAssertEqual(ModelCatalog.modelInfo(for: "muse-spark-1.2", provider: .opencodeGo).name, "Muse Spark 1.2")
        XCTAssertEqual(
            ModelCatalog.modelInfo(for: "muse-spark-1.2-contributor", provider: .opencodeGo).name,
            "Muse Spark 1.2 Contributor"
        )

        let seeded = ModelCatalog.seededModels(for: .opencodeGo)
        XCTAssertTrue(seeded.contains(where: { $0.id == "muse-spark-1.2" }))
        XCTAssertTrue(seeded.contains(where: { $0.id == "muse-spark-1.2-contributor" }))
        XCTAssertEqual(seeded.first?.id, "glm-5.3")

        // Persisted fetch leftovers often have no reasoningConfig. Catalog overlay
        // must still light the composer thinking control for the live Standard ID.
        let persisted = ModelInfo(
            id: "muse-spark-1.2",
            name: "muse-spark-1.2",
            capabilities: [.streaming, .toolCalling],
            contextWindow: 128_000
        )
        let resolved = ModelSettingsResolver.resolve(model: persisted, providerType: .opencodeGo)
        XCTAssertEqual(resolved.reasoningConfig?.type, .effort)
        XCTAssertEqual(resolved.reasoningConfig?.defaultEffort, .medium)
        XCTAssertFalse(resolved.reasoningCanDisable)
        XCTAssertTrue(resolved.capabilities.contains(.reasoning))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "muse-spark-1.2"),
            [.minimal, .low, .medium, .high, .xhigh]
        )

        for id in ["muse-spark-1.1", "muse-spark-1.2-custom"] {
            let unknown = ModelCatalog.modelInfo(for: id, provider: .opencodeGo)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], id)
            XCTAssertEqual(unknown.contextWindow, 128_000, id)
            XCTAssertNil(unknown.reasoningConfig, id)
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: id, provider: .opencodeGo), id)
        }
    }

    func testOpenCodeGoQwen35PlusDoesNotClaimVideoInput() {
        // qwen3.5-plus routes through the Anthropic /messages endpoint, whose translation
        // replaces a .video part with an "unsupported video input" text notice — claiming
        // .videoInput only made the attachment picker accept videos that were silently
        // swapped for a sentence. Same policy the qwen3.7-plus record documents.
        let model = ModelCatalog.modelInfo(for: "qwen3.5-plus", provider: .opencodeGo)
        XCTAssertFalse(model.capabilities.contains(.videoInput))
        XCTAssertTrue(model.capabilities.contains(.vision))
    }

    func testOpenCodeGoGLM52CatalogUsesExactProviderIDs() {
        let glm52 = ModelCatalog.modelInfo(
            for: "glm-5.2",
            provider: .opencodeGo
        )
        XCTAssertEqual(glm52.contextWindow, 1_000_000)
        XCTAssertEqual(glm52.maxOutputTokens, 131_072)
        XCTAssertFalse(glm52.capabilities.contains(.vision))
        XCTAssertFalse(glm52.capabilities.contains(.audio))
        XCTAssertTrue(glm52.capabilities.contains(.toolCalling))
        XCTAssertTrue(glm52.capabilities.contains(.reasoning))
        XCTAssertEqual(glm52.reasoningConfig?.type, .effort)
        XCTAssertEqual(glm52.reasoningConfig?.defaultEffort, .high)

        // GLM-5.2's reasoning_effort only accepts high/max (Z.AI docs), so the selectable
        // efforts must be restricted — Low/Medium would be invalid values for the model.
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "glm-5.2"),
            [.high, .max]
        )

        // GLM-5.3 is the seeded flagship and therefore OpenCode Go's first-launch default
        // (ChatModelSelectionSupport.preferredModelID returns models.first for .opencodeGo).
        let seeded = ModelCatalog.seededModels(for: .opencodeGo)
        XCTAssertEqual(seeded.first?.id, "glm-5.3")

        let unknown = ModelCatalog.modelInfo(
            for: "glm-5.2-custom",
            provider: .opencodeGo
        )
        XCTAssertNil(unknown.maxOutputTokens)
    }

    func testMiMoTokenPlanCatalogUsesExactProviderIDs() {
        let openAIV25Pro = ModelCatalog.modelInfo(
            for: "mimo-v2.5-pro",
            provider: .mimoTokenPlanOpenAI
        )
        XCTAssertEqual(openAIV25Pro.contextWindow, 1_048_576)
        XCTAssertEqual(openAIV25Pro.maxOutputTokens, 131_072)
        XCTAssertFalse(openAIV25Pro.capabilities.contains(.vision))
        XCTAssertFalse(openAIV25Pro.capabilities.contains(.audio))
        XCTAssertFalse(openAIV25Pro.capabilities.contains(.videoInput))
        XCTAssertTrue(openAIV25Pro.capabilities.contains(.toolCalling))
        XCTAssertTrue(openAIV25Pro.capabilities.contains(.reasoning))
        XCTAssertEqual(openAIV25Pro.reasoningConfig?.type, .toggle)

        let openAIV25 = ModelCatalog.modelInfo(
            for: "mimo-v2.5",
            provider: .mimoTokenPlanOpenAI
        )
        XCTAssertEqual(openAIV25.contextWindow, 1_048_576)
        XCTAssertEqual(openAIV25.maxOutputTokens, 131_072)
        XCTAssertTrue(openAIV25.capabilities.contains(.vision))
        XCTAssertTrue(openAIV25.capabilities.contains(.audio))
        XCTAssertTrue(openAIV25.capabilities.contains(.videoInput))
        XCTAssertTrue(openAIV25.capabilities.contains(.toolCalling))
        XCTAssertTrue(openAIV25.capabilities.contains(.reasoning))
        XCTAssertEqual(openAIV25.reasoningConfig?.type, .toggle)

        let openAIFlash = ModelCatalog.modelInfo(
            for: "mimo-v2-flash",
            provider: .mimoTokenPlanOpenAI
        )
        XCTAssertEqual(openAIFlash.contextWindow, 262_144)
        XCTAssertEqual(openAIFlash.maxOutputTokens, 65_536)
        XCTAssertTrue(openAIFlash.capabilities.contains(.reasoning))

        let anthropicOmni = ModelCatalog.modelInfo(
            for: "mimo-v2-omni",
            provider: .mimoTokenPlanAnthropic
        )
        XCTAssertEqual(anthropicOmni.contextWindow, 262_144)
        XCTAssertEqual(anthropicOmni.maxOutputTokens, 131_072)
        XCTAssertTrue(anthropicOmni.capabilities.contains(.vision))
        XCTAssertFalse(anthropicOmni.capabilities.contains(.audio))
        XCTAssertFalse(anthropicOmni.capabilities.contains(.videoInput))
        XCTAssertTrue(anthropicOmni.capabilities.contains(.toolCalling))
        XCTAssertTrue(anthropicOmni.capabilities.contains(.reasoning))
        XCTAssertEqual(anthropicOmni.reasoningConfig?.type, .toggle)
    }

    func testOpenCodeGoDeepSeekV4CatalogUsesExactProviderIDs() {
        let pro = ModelCatalog.modelInfo(
            for: "deepseek-v4-pro",
            provider: .opencodeGo
        )
        XCTAssertEqual(pro.name, "DeepSeek V4 Pro")
        XCTAssertEqual(pro.contextWindow, 1_000_000)
        XCTAssertEqual(pro.maxOutputTokens, 384_000)
        XCTAssertEqual(pro.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(pro.reasoningConfig?.type, .effort)
        XCTAssertEqual(pro.reasoningConfig?.defaultEffort, .high)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "deepseek-v4-pro"),
            [.high, .max]
        )

        let flash = ModelCatalog.modelInfo(
            for: "deepseek-v4-flash",
            provider: .opencodeGo
        )
        XCTAssertEqual(flash.name, "DeepSeek V4 Flash")
        XCTAssertEqual(flash.contextWindow, 1_000_000)
        XCTAssertEqual(flash.maxOutputTokens, 384_000)
        XCTAssertEqual(flash.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(flash.reasoningConfig?.type, .effort)
        XCTAssertEqual(flash.reasoningConfig?.defaultEffort, .high)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "deepseek-v4-flash"),
            [.high, .max]
        )

        let vision = ModelCatalog.modelInfo(
            for: "deepseek-v4-flash-vision-exp",
            provider: .opencodeGo
        )
        XCTAssertEqual(vision.name, "DeepSeek V4 Flash Vision Exp")
        XCTAssertEqual(vision.contextWindow, 1_000_000)
        XCTAssertEqual(vision.maxOutputTokens, 384_000)
        XCTAssertEqual(vision.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching])
        XCTAssertEqual(vision.reasoningConfig?.type, .effort)
        XCTAssertEqual(vision.reasoningConfig?.defaultEffort, .high)
        XCTAssertFalse(vision.capabilities.contains(.videoInput))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "deepseek-v4-flash-vision-exp"),
            [.high, .max]
        )
        XCTAssertTrue(ModelCatalog.seededModels(for: .opencodeGo).contains(where: { $0.id == "deepseek-v4-flash-vision-exp" }))
        XCTAssertEqual(ModelCatalog.seededModels(for: .opencodeGo).first?.id, "glm-5.3")
    }

    func testOpenCodeGoLongCat20CatalogUsesExactProviderID() {
        let model = ModelCatalog.modelInfo(for: "longcat-2.0", provider: .opencodeGo)
        XCTAssertEqual(model.name, "LongCat-2.0")
        XCTAssertEqual(model.contextWindow, 1_000_000)
        XCTAssertEqual(model.maxOutputTokens, 131_072)
        XCTAssertEqual(model.capabilities, [.streaming, .toolCalling, .reasoning])
        XCTAssertNil(model.reasoningConfig)
        XCTAssertFalse(model.capabilities.contains(.vision))
        XCTAssertFalse(model.capabilities.contains(.videoInput))
        XCTAssertFalse(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint("longcat-2.0"))
        XCTAssertFalse(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint("longcat-2.0"))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "longcat-2.0", provider: .opencodeGo))
        XCTAssertTrue(ModelCatalog.seededModels(for: .opencodeGo).contains(where: { $0.id == "longcat-2.0" }))
        XCTAssertEqual(ModelCatalog.seededModels(for: .opencodeGo).first?.id, "glm-5.3")

        let unknown = ModelCatalog.modelInfo(for: "longcat-2.0-custom", provider: .opencodeGo)
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.maxOutputTokens)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testOpenCodeGoQwen38FlashUsesVerifiedMetadata() {
        let model = ModelCatalog.modelInfo(for: "qwen3.8-flash", provider: .opencodeGo)
        XCTAssertEqual(model.name, "Qwen3.8 Flash")
        XCTAssertEqual(model.contextWindow, 1_000_000)
        XCTAssertEqual(model.maxOutputTokens, 131_072)
        XCTAssertEqual(model.capabilities, [.streaming, .toolCalling, .reasoning])
        XCTAssertEqual(model.reasoningConfig?.type, .budget)
        XCTAssertEqual(model.reasoningConfig?.defaultBudget, 10_000)
        XCTAssertNil(model.reasoningConfig?.defaultEffort)
        XCTAssertFalse(model.capabilities.contains(.vision))
        XCTAssertFalse(model.capabilities.contains(.videoInput))
        XCTAssertFalse(model.capabilities.contains(.promptCaching))
        XCTAssertTrue(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint("qwen3.8-flash"))
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(for: .opencodeGo, modelID: "qwen3.8-flash"))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "qwen3.8-flash", provider: .opencodeGo))
        XCTAssertTrue(ModelCatalog.seededModels(for: .opencodeGo).contains(where: { $0.id == "qwen3.8-flash" }))
        XCTAssertEqual(ModelCatalog.seededModels(for: .opencodeGo).first?.id, "glm-5.3")

        for id in ["qwen3.8-flash-preview", "qwen3.8-flash-custom"] {
            let unknown = ModelCatalog.modelInfo(for: id, provider: .opencodeGo)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], id)
            XCTAssertEqual(unknown.contextWindow, 128_000, id)
            XCTAssertNil(unknown.reasoningConfig, id)
        }
    }

    func testVerifiedKimiK26CatalogRequiresExactIDs() {
        let opencode = ModelCatalog.modelInfo(
            for: "kimi-k2.6-custom",
            provider: .opencodeGo
        )
        XCTAssertEqual(opencode.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(opencode.contextWindow, 128_000)

        let openRouter = ModelCatalog.modelInfo(
            for: "moonshotai/kimi-k2.6-custom",
            provider: .openrouter
        )
        XCTAssertEqual(openRouter.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(openRouter.contextWindow, 128_000)

        let fireworks = ModelCatalog.modelInfo(
            for: "fireworks/kimi-k2p6-custom",
            provider: .fireworks
        )
        XCTAssertEqual(fireworks.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(fireworks.contextWindow, 128_000)

        let vercel = ModelCatalog.modelInfo(
            for: "moonshotai/kimi-k2.6-custom",
            provider: .vercelAIGateway
        )
        XCTAssertEqual(vercel.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(vercel.contextWindow, 128_000)

        let cloudflare = ModelCatalog.modelInfo(
            for: "@cf/moonshotai/kimi-k2.6-custom",
            provider: .cloudflareAIGateway
        )
        XCTAssertEqual(cloudflare.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(cloudflare.contextWindow, 128_000)
    }

    func testOpenCodeGoMiMoV25CatalogRequiresExactIDs() {
        let mimoV25Pro = ModelCatalog.modelInfo(
            for: "mimo-v2.5-pro-preview",
            provider: .opencodeGo
        )
        XCTAssertEqual(mimoV25Pro.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(mimoV25Pro.contextWindow, 128_000)

        let mimoV25 = ModelCatalog.modelInfo(
            for: "mimo-v2.5-experimental",
            provider: .opencodeGo
        )
        XCTAssertEqual(mimoV25.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(mimoV25.contextWindow, 128_000)
    }

    func testMiMoTokenPlanCatalogRequiresExactIDs() {
        let openAIPreview = ModelCatalog.modelInfo(
            for: "mimo-v2.5-pro-preview",
            provider: .mimoTokenPlanOpenAI
        )
        XCTAssertEqual(openAIPreview.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(openAIPreview.contextWindow, 128_000)
        XCTAssertNil(openAIPreview.maxOutputTokens)

        let anthropicPreview = ModelCatalog.modelInfo(
            for: "mimo-v2.5-experimental",
            provider: .mimoTokenPlanAnthropic
        )
        XCTAssertEqual(anthropicPreview.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(anthropicPreview.contextWindow, 128_000)
        XCTAssertNil(anthropicPreview.maxOutputTokens)
    }

    func testOpenCodeGoDeepSeekV4CatalogRequiresExactIDs() {
        let pro = ModelCatalog.modelInfo(
            for: "deepseek-v4-pro-custom",
            provider: .opencodeGo
        )
        XCTAssertEqual(pro.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(pro.contextWindow, 128_000)
        XCTAssertNil(pro.maxOutputTokens)

        let flash = ModelCatalog.modelInfo(
            for: "deepseek-v4-flash-preview",
            provider: .opencodeGo
        )
        XCTAssertEqual(flash.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(flash.contextWindow, 128_000)
        XCTAssertNil(flash.maxOutputTokens)

        let vision = ModelCatalog.modelInfo(
            for: "deepseek-v4-flash-vision-exp-custom",
            provider: .opencodeGo
        )
        XCTAssertEqual(vision.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(vision.contextWindow, 128_000)
        XCTAssertNil(vision.maxOutputTokens)
        XCTAssertNil(vision.reasoningConfig)
    }

    func testDeepSeekV41FlashCatalogUsesExactProviderIDs() {
        // Origin: deepseek-flash is the V4.1-Flash primary ID (api-docs.deepseek.com,
        // 2026-09-10). Native multimodal + thinking toggle; low/high/max band.
        let origin = ModelCatalog.modelInfo(for: "deepseek-flash", provider: .deepseek)
        XCTAssertEqual(origin.name, "DeepSeek Flash")
        XCTAssertEqual(origin.contextWindow, 1_000_000)
        XCTAssertEqual(origin.maxOutputTokens, 384_000)
        XCTAssertEqual(origin.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching])
        XCTAssertEqual(origin.reasoningConfig?.type, .effort)
        XCTAssertEqual(origin.reasoningConfig?.defaultEffort, .high)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .deepseek, modelID: "deepseek-flash"),
            [.low, .high, .max]
        )
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "deepseek-flash", provider: .deepseek))
        XCTAssertEqual(ModelCatalog.seededModels(for: .deepseek).first?.id, "deepseek-flash")

        // DeepInfra hosted copy: widest V4.1 band (none/low/high/xhigh/max).
        let deepInfra = ModelCatalog.modelInfo(for: "deepseek-ai/DeepSeek-V4.1-Flash", provider: .deepinfra)
        XCTAssertEqual(deepInfra.contextWindow, 1_048_576)
        XCTAssertEqual(deepInfra.maxOutputTokens, 384_000)
        XCTAssertEqual(deepInfra.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching])
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .deepinfra, modelID: "deepseek-ai/DeepSeek-V4.1-Flash"),
            [.none, .low, .high, .xhigh, .max]
        )
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "deepseek-ai/DeepSeek-V4.1-Flash", provider: .deepinfra))

        // Baseten hosted copy: same ID, Baseten's 32K serving cap, none/low/high/max.
        let baseten = ModelCatalog.modelInfo(for: "deepseek-ai/DeepSeek-V4.1-Flash", provider: .baseten)
        XCTAssertEqual(baseten.contextWindow, 1_048_576)
        XCTAssertEqual(baseten.maxOutputTokens, 32_768)
        XCTAssertEqual(baseten.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching])
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .baseten, modelID: "deepseek-ai/DeepSeek-V4.1-Flash"),
            [.none, .low, .high, .max]
        )

        // Fireworks hosted copy: both account and short-prefix forms, GA band.
        for id in ["accounts/fireworks/models/deepseek-v4p1-flash", "fireworks/deepseek-v4p1-flash"] {
            let info = ModelCatalog.modelInfo(for: id, provider: .fireworks)
            XCTAssertEqual(info.name, "DeepSeek V4.1 Flash", id)
            XCTAssertEqual(info.contextWindow, 1_040_000, id)
            XCTAssertEqual(info.maxOutputTokens, 384_000, id)
            XCTAssertEqual(info.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching], id)
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: .fireworks, modelID: id),
                [.low, .high, .max],
                id
            )
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .fireworks), id)
        }

        // OpenRouter hosted copy: GA low/high/max band.
        let openRouter = ModelCatalog.modelInfo(for: "deepseek/deepseek-v4.1-flash", provider: .openrouter)
        XCTAssertEqual(openRouter.contextWindow, 1_048_576)
        XCTAssertEqual(openRouter.maxOutputTokens, 384_000)
        XCTAssertEqual(openRouter.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching])
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: "deepseek/deepseek-v4.1-flash"),
            [.low, .high, .max]
        )

        // Vercel AI Gateway copy: toggle + high/xhigh only — narrower than the rest.
        let vercel = ModelCatalog.modelInfo(for: "deepseek/deepseek-v4.1-flash", provider: .vercelAIGateway)
        XCTAssertEqual(vercel.contextWindow, 1_048_576)
        XCTAssertEqual(vercel.maxOutputTokens, 393_216)
        XCTAssertEqual(vercel.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching])
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .vercelAIGateway, modelID: "deepseek/deepseek-v4.1-flash"),
            [.high, .xhigh]
        )

        // OpenCode Go copy: /chat/completions shape, always-on high/max band.
        let go = ModelCatalog.modelInfo(for: "deepseek-v4.1-flash", provider: .opencodeGo)
        XCTAssertEqual(go.name, "DeepSeek V4.1 Flash")
        XCTAssertEqual(go.contextWindow, 1_000_000)
        XCTAssertEqual(go.maxOutputTokens, 384_000)
        XCTAssertEqual(go.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching])
        XCTAssertFalse(go.capabilities.contains(.videoInput))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "deepseek-v4.1-flash"),
            [.high, .max]
        )
        XCTAssertTrue(ModelCatalog.seededModels(for: .opencodeGo).contains(where: { $0.id == "deepseek-v4.1-flash" }))

        // Ramp Router copy: full none…xhigh band per docs.router.com.
        let router = ModelCatalog.modelInfo(for: "accounts/fireworks/models/deepseek-v4p1-flash", provider: .router)
        XCTAssertEqual(router.contextWindow, 1_048_576)
        XCTAssertEqual(router.maxOutputTokens, 1_048_576)
        XCTAssertEqual(router.capabilities, [.streaming, .toolCalling, .reasoning])
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .router, modelID: "accounts/fireworks/models/deepseek-v4p1-flash"),
            [.none, .minimal, .low, .medium, .high, .xhigh]
        )

        // Databricks endpoint: text+image, adjustable effort; output cap unpublished.
        let databricks = ModelCatalog.modelInfo(for: "databricks-deepseek-v4-1-flash", provider: .databricks)
        XCTAssertEqual(databricks.contextWindow, 1_048_576)
        XCTAssertNil(databricks.maxOutputTokens)
        XCTAssertEqual(databricks.capabilities, [.streaming, .toolCalling, .vision, .reasoning])
        XCTAssertEqual(databricks.reasoningConfig?.type, .effort)

        // Morph hosted copy: streaming-only like every morph-* record.
        let morph = ModelCatalog.modelInfo(for: "morph-dsv41flash", provider: .morphllm)
        XCTAssertEqual(morph.capabilities, [.streaming])
        XCTAssertEqual(morph.contextWindow, 1_048_576)
        XCTAssertNil(morph.reasoningConfig)

        // Near-miss IDs must not prefix-match into full support.
        for (provider, nearMiss) in [
            (ProviderType.deepseek, "deepseek-flash-pro"),
            (ProviderType.opencodeGo, "deepseek-v4.1-flash-pro"),
            (ProviderType.deepinfra, "deepseek-ai/DeepSeek-V4.1-Flash-Custom"),
        ] {
            let unknown = ModelCatalog.modelInfo(for: nearMiss, provider: provider)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], "\(provider) \(nearMiss)")
            XCTAssertEqual(unknown.contextWindow, 128_000, "\(provider) \(nearMiss)")
            XCTAssertNil(unknown.reasoningConfig, "\(provider) \(nearMiss)")
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: nearMiss, provider: provider), "\(provider) \(nearMiss)")
        }
    }

    func testOpenRouterSeptember2026CatalogUsesExactProviderIDs() {
        // In-window OpenRouter additions (live /models `created` 2026-09-05..12).
        let mercury = ModelCatalog.modelInfo(for: "inception/mercury-2.5", provider: .openrouter)
        XCTAssertEqual(mercury.contextWindow, 260_000)
        XCTAssertEqual(mercury.maxOutputTokens, 65_536)
        XCTAssertEqual(mercury.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])

        for id in ["sakana/fugu-ultra-v2", "sakana/fugu-max"] {
            let info = ModelCatalog.modelInfo(for: id, provider: .openrouter)
            XCTAssertEqual(info.contextWindow, 1_000_000, id)
            XCTAssertEqual(info.maxOutputTokens, 128_000, id)
            XCTAssertEqual(info.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching], id)
            XCTAssertEqual(info.reasoningConfig?.defaultEffort, .xhigh, id)
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: id),
                [.high, .xhigh, .max],
                id
            )
        }

        // Ling VL claims image input only — live `video` modality is not promoted.
        let lingVL = ModelCatalog.modelInfo(for: "inclusionai/ling-3.0-flash-vl", provider: .openrouter)
        XCTAssertEqual(lingVL.contextWindow, 131_072)
        XCTAssertEqual(lingVL.maxOutputTokens, 32_768)
        XCTAssertEqual(lingVL.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching])
        XCTAssertFalse(lingVL.capabilities.contains(.videoInput))
        XCTAssertEqual(lingVL.reasoningConfig?.type, .toggle)

        let lingVLFree = ModelCatalog.modelInfo(for: "inclusionai/ling-3.0-flash-vl:free", provider: .openrouter)
        XCTAssertEqual(lingVLFree.contextWindow, 262_144)
        XCTAssertEqual(lingVLFree.capabilities, [.streaming, .toolCalling, .vision, .reasoning])

        let sante = ModelCatalog.modelInfo(for: "inclusionai/ling-3.0-flash-sante:free", provider: .openrouter)
        XCTAssertEqual(sante.capabilities, [.streaming, .toolCalling, .reasoning])
        XCTAssertEqual(sante.reasoningConfig?.type, .toggle)

        // Schematron V2: no tools/reasoning parameters on the live API.
        for (id, maxOut) in [("inference-net/schematron-v2-turbo", 8_192), ("inference-net/schematron-v2-small", 4_096)] {
            let info = ModelCatalog.modelInfo(for: id, provider: .openrouter)
            XCTAssertEqual(info.contextWindow, 128_000, id)
            XCTAssertEqual(info.maxOutputTokens, maxOut, id)
            XCTAssertEqual(info.capabilities, [.streaming], id)
            XCTAssertNil(info.reasoningConfig, id)
        }

        // The Astra latest alias now tracks 6.3, including audio and PDF input.
        let astra = ModelCatalog.modelInfo(for: "~openai/gpt-astra-latest", provider: .openrouter)
        XCTAssertEqual(astra.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .audio, .nativePDF])
        XCTAssertEqual(astra.reasoningConfig?.defaultEffort, .medium)
        for id in ["~openai/gpt-sol-latest", "~openai/gpt-terra-latest", "~openai/gpt-luna-latest",
                   "openai/gpt-6-astra:batch", "openai/gpt-6-astra-pro", "openai/gpt-6-astra-pro:batch"] {
            let info = ModelCatalog.modelInfo(for: id, provider: .openrouter)
            XCTAssertEqual(info.contextWindow, 1_050_000, id)
            XCTAssertEqual(info.maxOutputTokens, 128_000, id)
            XCTAssertEqual(info.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching], id)
            XCTAssertEqual(info.reasoningConfig?.defaultEffort, .medium, id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .openrouter), id)
        }

        // Near-miss variants must not inherit full support.
        let unknown = ModelCatalog.modelInfo(for: "sakana/fugu-ultra-v3", provider: .openrouter)
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testGeminiGemma431CatalogUsesExactMetadata() {
        let model = ModelCatalog.modelInfo(
            for: "gemma-4-31b-it",
            provider: .gemini
        )
        XCTAssertEqual(model.contextWindow, 262_144)
        XCTAssertNil(model.maxOutputTokens)
        XCTAssertTrue(model.capabilities.contains(.streaming))
        XCTAssertTrue(model.capabilities.contains(.toolCalling))
        XCTAssertTrue(model.capabilities.contains(.vision))
        XCTAssertTrue(model.capabilities.contains(.reasoning))
        XCTAssertFalse(model.capabilities.contains(.audio))
        XCTAssertFalse(model.capabilities.contains(.nativePDF))
        XCTAssertFalse(model.capabilities.contains(.promptCaching))
        XCTAssertEqual(model.reasoningConfig?.type, .effort)
        XCTAssertEqual(model.reasoningConfig?.defaultEffort, .medium)
    }

    func testGeminiGemma426CatalogUsesExactMetadata() {
        let model = ModelCatalog.modelInfo(
            for: "gemma-4-26b-a4b-it",
            provider: .gemini
        )
        XCTAssertEqual(model.contextWindow, 262_144)
        XCTAssertNil(model.maxOutputTokens)
        XCTAssertTrue(model.capabilities.contains(.streaming))
        XCTAssertTrue(model.capabilities.contains(.toolCalling))
        XCTAssertTrue(model.capabilities.contains(.vision))
        XCTAssertTrue(model.capabilities.contains(.reasoning))
        XCTAssertFalse(model.capabilities.contains(.audio))
        XCTAssertFalse(model.capabilities.contains(.nativePDF))
        XCTAssertFalse(model.capabilities.contains(.promptCaching))
        XCTAssertEqual(model.reasoningConfig?.type, .effort)
        XCTAssertEqual(model.reasoningConfig?.defaultEffort, .medium)
    }

    func testOpenAIAudioModelsAreCatalogBackedByExactIDs() {
        let audioPreview = ModelCatalog.modelInfo(
            for: "gpt-4o-audio-preview",
            provider: .openai
        )
        XCTAssertTrue(audioPreview.capabilities.contains(.audio))

        let realtime = ModelCatalog.modelInfo(
            for: "gpt-realtime-mini",
            provider: .openai
        )
        XCTAssertTrue(realtime.capabilities.contains(.audio))
    }

    func testOpenAIGPT53ChatLatestUsesExactCatalogMetadata() {
        let model = ModelCatalog.modelInfo(
            for: "gpt-5.3-chat-latest",
            provider: .openai
        )
        XCTAssertEqual(model.contextWindow, 128_000)
        XCTAssertTrue(model.capabilities.contains(.streaming))
        XCTAssertTrue(model.capabilities.contains(.toolCalling))
        XCTAssertTrue(model.capabilities.contains(.vision))
        XCTAssertTrue(model.capabilities.contains(.promptCaching))
        XCTAssertFalse(model.capabilities.contains(.reasoning))
        XCTAssertFalse(model.capabilities.contains(.nativePDF))
        XCTAssertNil(model.reasoningConfig)

        let cloudflareModel = ModelCatalog.modelInfo(
            for: "openai/gpt-5.3-chat-latest",
            provider: .cloudflareAIGateway
        )
        XCTAssertEqual(cloudflareModel.contextWindow, 128_000)
        XCTAssertTrue(cloudflareModel.capabilities.contains(.vision))
        XCTAssertTrue(cloudflareModel.capabilities.contains(.promptCaching))
        XCTAssertFalse(cloudflareModel.capabilities.contains(.reasoning))
        XCTAssertFalse(cloudflareModel.capabilities.contains(.nativePDF))
        XCTAssertNil(cloudflareModel.reasoningConfig)
    }

    func testOpenAIGPT55UsesExactCatalogMetadata() {
        let gpt55 = ModelCatalog.modelInfo(for: "gpt-5.5", provider: .openai)
        XCTAssertEqual(gpt55.contextWindow, 1_050_000)
        XCTAssertEqual(gpt55.maxOutputTokens, 128_000)
        XCTAssertTrue(gpt55.capabilities.contains(.streaming))
        XCTAssertTrue(gpt55.capabilities.contains(.toolCalling))
        XCTAssertTrue(gpt55.capabilities.contains(.vision))
        XCTAssertTrue(gpt55.capabilities.contains(.reasoning))
        XCTAssertTrue(gpt55.capabilities.contains(.promptCaching))
        XCTAssertTrue(gpt55.capabilities.contains(.nativePDF))
        XCTAssertTrue(gpt55.capabilities.contains(.codeExecution))
        XCTAssertEqual(gpt55.reasoningConfig?.defaultEffort, .medium)

        let gpt55Pro = ModelCatalog.modelInfo(for: "gpt-5.5-pro", provider: .openai)
        XCTAssertEqual(gpt55Pro.contextWindow, 1_050_000)
        XCTAssertEqual(gpt55Pro.maxOutputTokens, 128_000)
        XCTAssertFalse(gpt55Pro.capabilities.contains(.streaming))
        XCTAssertTrue(gpt55Pro.capabilities.contains(.toolCalling))
        XCTAssertTrue(gpt55Pro.capabilities.contains(.vision))
        XCTAssertTrue(gpt55Pro.capabilities.contains(.reasoning))
        XCTAssertFalse(gpt55Pro.capabilities.contains(.promptCaching))
        XCTAssertTrue(gpt55Pro.capabilities.contains(.nativePDF))
        XCTAssertTrue(gpt55Pro.capabilities.contains(.codeExecution))
        XCTAssertEqual(gpt55Pro.reasoningConfig?.defaultEffort, .high)
    }

    func testOpenAIWebSocketExcludesKnownNonStreamingGPT55ProFromSupportedSeeds() {
        let pro = ModelCatalog.modelInfo(for: "gpt-5.5-pro", provider: .openaiWebSocket)
        XCTAssertEqual(pro.contextWindow, 1_050_000)
        XCTAssertEqual(pro.maxOutputTokens, 128_000)
        XCTAssertFalse(pro.capabilities.contains(.streaming))
        XCTAssertTrue(pro.capabilities.contains(.reasoning))

        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "gpt-5.5-pro", provider: .openaiWebSocket))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "gpt-5.5-pro-2026-04-23", provider: .openaiWebSocket))

        let seeded = Set(ModelCatalog.seededModels(for: .openaiWebSocket).map(\.id))
        XCTAssertTrue(seeded.contains("gpt-5.5"))
        XCTAssertTrue(seeded.contains("gpt-image-2"))
        XCTAssertFalse(seeded.contains("gpt-5.5-pro"))
        XCTAssertFalse(seeded.contains("gpt-5.5-pro-2026-04-23"))
    }

    func testOpenAIGPT5FamilyCatalogUsesDocsVerifiedReasoningDefaults() {
        let gpt55 = ModelCatalog.modelInfo(for: "gpt-5.5", provider: .openai)
        XCTAssertEqual(gpt55.reasoningConfig?.type, .effort)
        XCTAssertEqual(gpt55.reasoningConfig?.defaultEffort, .medium)

        let gpt55Pro = ModelCatalog.modelInfo(for: "gpt-5.5-pro", provider: .openai)
        XCTAssertEqual(gpt55Pro.reasoningConfig?.type, .effort)
        XCTAssertEqual(gpt55Pro.reasoningConfig?.defaultEffort, .high)

        let gpt54 = ModelCatalog.modelInfo(for: "gpt-5.4", provider: .openai)
        XCTAssertEqual(gpt54.reasoningConfig?.type, .effort)
        XCTAssertEqual(gpt54.reasoningConfig?.defaultEffort, ReasoningEffort.none)

        let gpt52 = ModelCatalog.modelInfo(for: "gpt-5.2", provider: .openai)
        XCTAssertEqual(gpt52.reasoningConfig?.defaultEffort, ReasoningEffort.none)

        let gpt54Mini = ModelCatalog.modelInfo(for: "gpt-5.4-mini", provider: .openaiWebSocket)
        XCTAssertEqual(gpt54Mini.reasoningConfig?.defaultEffort, ReasoningEffort.none)

        let cloudflareMini = ModelCatalog.modelInfo(for: "openai/gpt-5.4-mini", provider: .cloudflareAIGateway)
        XCTAssertEqual(cloudflareMini.reasoningConfig?.defaultEffort, ReasoningEffort.none)

        let vercelNano = ModelCatalog.modelInfo(for: "openai/gpt-5.4-nano", provider: .vercelAIGateway)
        XCTAssertEqual(vercelNano.reasoningConfig?.defaultEffort, ReasoningEffort.none)
    }

    func testZhipuCodingPlanGLM53UsesOfficialTwoIDScheme() {
        // Official Coding Plan docs (docs.z.ai/devpack/latest-model, 2026-08-14) keep the
        // two-ID 200K / 1M scheme. BigModel lists 1M / 128K as the model ceiling.
        let glm53max = ModelCatalog.modelInfo(for: "glm-5.3[1m]", provider: .zhipuCodingPlan)
        XCTAssertEqual(glm53max.name, "GLM-5.3 (1M)")
        XCTAssertEqual(glm53max.contextWindow, 1_000_000)
        XCTAssertEqual(glm53max.maxOutputTokens, 131_072)
        XCTAssertTrue(glm53max.capabilities.contains(.streaming))
        XCTAssertTrue(glm53max.capabilities.contains(.toolCalling))
        XCTAssertTrue(glm53max.capabilities.contains(.reasoning))
        XCTAssertTrue(glm53max.capabilities.contains(.promptCaching))
        XCTAssertFalse(glm53max.capabilities.contains(.vision))
        XCTAssertEqual(glm53max.reasoningConfig?.type, .effort)
        XCTAssertEqual(glm53max.reasoningConfig?.defaultEffort, .max)

        let glm53 = ModelCatalog.modelInfo(for: "glm-5.3", provider: .zhipuCodingPlan)
        XCTAssertEqual(glm53.name, "GLM-5.3")
        XCTAssertEqual(glm53.contextWindow, 200_000)
        XCTAssertEqual(glm53.maxOutputTokens, 131_072)
        XCTAssertEqual(glm53.reasoningConfig?.defaultEffort, .max)

        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .zhipuCodingPlan, modelID: "glm-5.3"),
            [.low, .high, .max]
        )
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .zhipuCodingPlan, modelID: "glm-5.3[1m]"),
            [.low, .high, .max]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .zhipuCodingPlan, modelID: "glm-5.3"))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .zhipuCodingPlan, modelID: "glm-5.3[1m]"))
        // Older GLM IDs stay toggleable.
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(for: .zhipuCodingPlan, modelID: "glm-5.2"))
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(for: .zhipuCodingPlan, modelID: "glm-5"))

        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "glm-5.3", provider: .zhipuCodingPlan))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "glm-5.3[1m]", provider: .zhipuCodingPlan))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "glm-5.3-flash", provider: .zhipuCodingPlan))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "glm-5.3-custom", provider: .zhipuCodingPlan))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "glm-5.3-preview", provider: .zhipuCodingPlan))

        let seeded = ModelCatalog.seededModels(for: .zhipuCodingPlan)
        XCTAssertEqual(seeded.first?.id, "glm-5.3[1m]")
        XCTAssertTrue(seeded.contains(where: { $0.id == "glm-5.3" }))
        XCTAssertTrue(seeded.contains(where: { $0.id == "glm-5.3-flash" }))

        let unknown = ModelCatalog.modelInfo(for: "glm-5.3-custom", provider: .zhipuCodingPlan)
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testOpenCodeGoGLM53CatalogUsesExactProviderIDs() {
        // models.dev `opencode-go` + opencode.ai/docs/go (2026-08-14): glm-5.3,
        // 1M context / 131K output, /chat/completions, low/high/max effort.
        let glm53 = ModelCatalog.modelInfo(for: "glm-5.3", provider: .opencodeGo)
        XCTAssertEqual(glm53.name, "GLM-5.3")
        XCTAssertEqual(glm53.contextWindow, 1_000_000)
        XCTAssertEqual(glm53.maxOutputTokens, 131_072)
        XCTAssertTrue(glm53.capabilities.contains(.streaming))
        XCTAssertTrue(glm53.capabilities.contains(.toolCalling))
        XCTAssertTrue(glm53.capabilities.contains(.reasoning))
        XCTAssertFalse(glm53.capabilities.contains(.vision))
        XCTAssertFalse(glm53.capabilities.contains(.promptCaching))
        XCTAssertEqual(glm53.reasoningConfig?.type, .effort)
        XCTAssertEqual(glm53.reasoningConfig?.defaultEffort, .max)

        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "glm-5.3"),
            [.low, .high, .max]
        )
        // GLM-5.2 keeps its high/max-only band.
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "glm-5.2"),
            [.high, .max]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .opencodeGo, modelID: "glm-5.3"))

        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "glm-5.3", provider: .opencodeGo))
        XCTAssertEqual(ModelCatalog.seededModels(for: .opencodeGo).first?.id, "glm-5.3")

        let unknown = ModelCatalog.modelInfo(for: "glm-5.3-custom", provider: .opencodeGo)
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "glm-5.3-custom", provider: .opencodeGo))
    }

    func testZhipuCodingPlanExactModelMetadataAndUnknownFallback() {
        let glm5 = ModelCatalog.modelInfo(
            for: "glm-5",
            provider: .zhipuCodingPlan
        )
        XCTAssertEqual(glm5.contextWindow, 200_000)
        XCTAssertTrue(glm5.capabilities.contains(.streaming))
        XCTAssertTrue(glm5.capabilities.contains(.toolCalling))
        XCTAssertTrue(glm5.capabilities.contains(.reasoning))
        XCTAssertTrue(glm5.capabilities.contains(.promptCaching))
        XCTAssertEqual(glm5.reasoningConfig?.type, .toggle)

        let glm47 = ModelCatalog.modelInfo(
            for: "GLM-4.7",
            provider: .zhipuCodingPlan
        )
        XCTAssertEqual(glm47.contextWindow, 200_000)
        XCTAssertEqual(glm47.reasoningConfig?.type, .toggle)

        let unknown = ModelCatalog.modelInfo(
            for: "glm-4.7-custom",
            provider: .zhipuCodingPlan
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testNanoBanana2CatalogMetadataUsesExactIDs() {
        // Stable GA IDs (seeded)
        let proImage = ModelCatalog.modelInfo(
            for: "gemini-3-pro-image",
            provider: .gemini
        )
        XCTAssertEqual(proImage.contextWindow, 65_536)
        XCTAssertTrue(proImage.capabilities.contains(.imageGeneration))
        XCTAssertTrue(proImage.capabilities.contains(.reasoning))
        XCTAssertNil(proImage.reasoningConfig)

        let gemini = ModelCatalog.modelInfo(
            for: "gemini-3.1-flash-image",
            provider: .gemini
        )
        XCTAssertEqual(gemini.contextWindow, 131_072)
        XCTAssertTrue(gemini.capabilities.contains(.imageGeneration))
        XCTAssertTrue(gemini.capabilities.contains(.nativePDF))
        XCTAssertTrue(gemini.capabilities.contains(.reasoning))
        XCTAssertFalse(gemini.capabilities.contains(.toolCalling))
        XCTAssertEqual(gemini.reasoningConfig?.defaultEffort, .minimal)

        let vertex = ModelCatalog.modelInfo(
            for: "gemini-3.1-flash-image",
            provider: .vertexai
        )
        XCTAssertEqual(vertex.contextWindow, 131_072)
        XCTAssertTrue(vertex.capabilities.contains(.imageGeneration))
        XCTAssertTrue(vertex.capabilities.contains(.nativePDF))
        XCTAssertTrue(vertex.capabilities.contains(.reasoning))
        XCTAssertFalse(vertex.capabilities.contains(.toolCalling))
        XCTAssertEqual(vertex.reasoningConfig?.defaultEffort, .minimal)

        // Retired preview IDs remain catalog-only for persisted chats.
        XCTAssertNotNil(ModelCatalog.entry(for: "gemini-3.1-flash-image-preview", provider: .gemini))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "gemini-3.1-flash-image-preview", provider: .gemini))
    }

    func testOpenAIImage2CatalogUsesExactIDs() {
        let alias = ModelCatalog.modelInfo(
            for: "gpt-image-2",
            provider: .openai
        )
        XCTAssertEqual(alias.contextWindow, 32_000)
        XCTAssertEqual(alias.capabilities, [.imageGeneration])
        XCTAssertNil(alias.reasoningConfig)

        let snapshot = ModelCatalog.modelInfo(
            for: "gpt-image-2-2026-04-21",
            provider: .openai
        )
        XCTAssertEqual(snapshot.contextWindow, 32_000)
        XCTAssertEqual(snapshot.capabilities, [.imageGeneration])
        XCTAssertNil(snapshot.reasoningConfig)

        let unknown = ModelCatalog.modelInfo(
            for: "gpt-image-2-custom",
            provider: .openai
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)

        let seeded = Set(ModelCatalog.seededModels(for: .openai).map(\.id))
        XCTAssertTrue(seeded.contains("gpt-image-2"))
        XCTAssertFalse(seeded.contains("gpt-image-2-2026-04-21"))
    }

    func testGemini31FlashLiteCatalogMetadata() {
        let gemini = ModelCatalog.modelInfo(
            for: "gemini-3.1-flash-lite-preview",
            provider: .gemini
        )
        XCTAssertEqual(gemini.contextWindow, 1_048_576)
        XCTAssertTrue(gemini.capabilities.contains(.streaming))
        XCTAssertTrue(gemini.capabilities.contains(.toolCalling))
        XCTAssertTrue(gemini.capabilities.contains(.vision))
        XCTAssertTrue(gemini.capabilities.contains(.audio))
        XCTAssertTrue(gemini.capabilities.contains(.reasoning))
        XCTAssertTrue(gemini.capabilities.contains(.promptCaching))
        XCTAssertTrue(gemini.capabilities.contains(.nativePDF))
        XCTAssertFalse(gemini.capabilities.contains(.imageGeneration))
        XCTAssertEqual(gemini.reasoningConfig?.type, .effort)
        XCTAssertEqual(gemini.reasoningConfig?.defaultEffort, .minimal)

        let vertex = ModelCatalog.modelInfo(
            for: "gemini-3.1-flash-lite-preview",
            provider: .vertexai
        )
        XCTAssertEqual(vertex.contextWindow, 1_048_576)
        XCTAssertTrue(vertex.capabilities.contains(.streaming))
        XCTAssertTrue(vertex.capabilities.contains(.toolCalling))
        XCTAssertTrue(vertex.capabilities.contains(.vision))
        XCTAssertTrue(vertex.capabilities.contains(.audio))
        XCTAssertTrue(vertex.capabilities.contains(.reasoning))
        XCTAssertTrue(vertex.capabilities.contains(.promptCaching))
        XCTAssertTrue(vertex.capabilities.contains(.nativePDF))
        XCTAssertFalse(vertex.capabilities.contains(.imageGeneration))
        XCTAssertEqual(vertex.reasoningConfig?.type, .effort)
        XCTAssertEqual(vertex.reasoningConfig?.defaultEffort, .minimal)
    }

    func testGemini31FlashLiteGACatalogMetadata() {
        let gemini = ModelCatalog.modelInfo(
            for: "gemini-3.1-flash-lite",
            provider: .gemini
        )
        XCTAssertEqual(gemini.contextWindow, 1_048_576)
        XCTAssertTrue(gemini.capabilities.contains(.streaming))
        XCTAssertTrue(gemini.capabilities.contains(.toolCalling))
        XCTAssertTrue(gemini.capabilities.contains(.vision))
        XCTAssertTrue(gemini.capabilities.contains(.audio))
        XCTAssertTrue(gemini.capabilities.contains(.reasoning))
        XCTAssertTrue(gemini.capabilities.contains(.promptCaching))
        XCTAssertTrue(gemini.capabilities.contains(.nativePDF))
        XCTAssertTrue(gemini.capabilities.contains(.codeExecution))
        XCTAssertFalse(gemini.capabilities.contains(.imageGeneration))
        XCTAssertEqual(gemini.reasoningConfig?.type, .effort)
        XCTAssertEqual(gemini.reasoningConfig?.defaultEffort, .minimal)

        XCTAssertNotNil(ModelCatalog.entry(for: "gemini-3.1-flash-lite", provider: .vertexai))

        let geminiSeeded = Set(ModelCatalog.seededModels(for: .gemini).map(\.id))
        XCTAssertTrue(geminiSeeded.contains("gemini-3.1-flash-lite"))
        XCTAssertFalse(geminiSeeded.contains("gemini-3.1-flash-lite-preview"))
        XCTAssertFalse(geminiSeeded.contains("gemini-3-pro-preview"))
        XCTAssertTrue(geminiSeeded.contains("gemini-3.1-flash-image"))
        XCTAssertTrue(geminiSeeded.contains("gemini-3-pro-image"))
        let vertexSeeded = Set(ModelCatalog.seededModels(for: .vertexai).map(\.id))
        XCTAssertTrue(vertexSeeded.contains("gemini-3.1-flash-lite"))
        XCTAssertFalse(vertexSeeded.contains("gemini-3.1-flash-lite-preview"))
        XCTAssertFalse(vertexSeeded.contains("gemini-3-pro-preview"))
        XCTAssertTrue(vertexSeeded.contains("gemini-3.1-flash-image"))
        XCTAssertTrue(vertexSeeded.contains("gemini-3-pro-image"))
    }

    func testGemini31FlashLiteGAGatewayCatalogMetadata() {
        let openRouter = ModelCatalog.modelInfo(
            for: "google/gemini-3.1-flash-lite",
            provider: .openrouter
        )
        XCTAssertEqual(openRouter.contextWindow, 1_048_576)
        XCTAssertTrue(openRouter.capabilities.contains(.toolCalling))
        XCTAssertTrue(openRouter.capabilities.contains(.audio))
        XCTAssertEqual(openRouter.reasoningConfig?.defaultEffort, .minimal)

        let cloudflareVertex = ModelCatalog.modelInfo(
            for: "google-vertex-ai/google/gemini-3.1-flash-lite-preview",
            provider: .cloudflareAIGateway
        )
        XCTAssertEqual(cloudflareVertex.contextWindow, 1_048_576)
        XCTAssertTrue(cloudflareVertex.capabilities.contains(.toolCalling))
        XCTAssertEqual(cloudflareVertex.reasoningConfig?.defaultEffort, .minimal)
        XCTAssertNil(
            ModelCatalog.entry(
                for: "google-vertex-ai/google/gemini-3.1-flash-lite",
                provider: .cloudflareAIGateway
            )
        )

        let cloudflareAIStudio = ModelCatalog.modelInfo(
            for: "google-ai-studio/gemini-3.1-flash-lite",
            provider: .cloudflareAIGateway
        )
        XCTAssertEqual(cloudflareAIStudio.contextWindow, 1_048_576)
        XCTAssertTrue(cloudflareAIStudio.capabilities.contains(.nativePDF))
        XCTAssertEqual(cloudflareAIStudio.reasoningConfig?.defaultEffort, .minimal)

        let vercel = ModelCatalog.modelInfo(
            for: "google/gemini-3.1-flash-lite",
            provider: .vercelAIGateway
        )
        XCTAssertEqual(vercel.contextWindow, 1_048_576)
        XCTAssertTrue(vercel.capabilities.contains(.toolCalling))
        XCTAssertEqual(vercel.reasoningConfig?.defaultEffort, .minimal)
    }

    func testTogetherCatalogMetadataUsesExactIDs() {
        let kimi = ModelCatalog.modelInfo(
            for: "moonshotai/Kimi-K2.5",
            provider: .together
        )
        XCTAssertEqual(kimi.contextWindow, 262_144)
        XCTAssertTrue(kimi.capabilities.contains(.vision))
        XCTAssertTrue(kimi.capabilities.contains(.reasoning))
        XCTAssertEqual(kimi.reasoningConfig?.type, .toggle)

        let glm5 = ModelCatalog.modelInfo(
            for: "zai-org/GLM-5",
            provider: .together
        )
        XCTAssertEqual(glm5.contextWindow, 202_752)
        XCTAssertEqual(glm5.maxOutputTokens, 128_000)
        XCTAssertTrue(glm5.capabilities.contains(.reasoning))
        XCTAssertEqual(glm5.reasoningConfig?.type, .toggle)

        let deepSeek = ModelCatalog.modelInfo(
            for: "deepseek-ai/DeepSeek-V3.1",
            provider: .together
        )
        XCTAssertEqual(deepSeek.contextWindow, 128_000)
        XCTAssertTrue(deepSeek.capabilities.contains(.reasoning))
        XCTAssertEqual(deepSeek.reasoningConfig?.type, .toggle)

        let qwen397 = ModelCatalog.modelInfo(
            for: "Qwen/Qwen3.5-397B-A17B",
            provider: .together
        )
        XCTAssertEqual(qwen397.contextWindow, 262_144)
        XCTAssertTrue(qwen397.capabilities.contains(.toolCalling))
        XCTAssertFalse(qwen397.capabilities.contains(.vision))
        XCTAssertFalse(qwen397.capabilities.contains(.reasoning))
        XCTAssertNil(qwen397.reasoningConfig)

        let qwen36Plus = ModelCatalog.modelInfo(for: "Qwen/Qwen3.6-Plus", provider: .together)
        XCTAssertEqual(qwen36Plus.contextWindow, 1_000_000)
        XCTAssertEqual(qwen36Plus.capabilities, [.streaming, .toolCalling])
        XCTAssertNil(qwen36Plus.reasoningConfig)
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .together, modelID: "Qwen/Qwen3.6-Plus-custom"))

        let qwen37Plus = ModelCatalog.modelInfo(for: "Qwen/Qwen3.7-Plus", provider: .together)
        XCTAssertEqual(qwen37Plus.contextWindow, 1_000_000)
        XCTAssertEqual(qwen37Plus.capabilities, [.streaming, .toolCalling])

        let inklingSmall = ModelCatalog.modelInfo(for: "thinkingmachines/Inkling-Small", provider: .together)
        XCTAssertEqual(inklingSmall.contextWindow, 524_288)
        XCTAssertEqual(inklingSmall.capabilities, [.streaming, .toolCalling])
        XCTAssertFalse(inklingSmall.capabilities.contains(.vision))

        let qwen235 = ModelCatalog.modelInfo(
            for: "Qwen/Qwen3-235B-A22B-Instruct-2507-tput",
            provider: .together
        )
        XCTAssertEqual(qwen235.contextWindow, 262_144)
        XCTAssertTrue(qwen235.capabilities.contains(.toolCalling))
        XCTAssertFalse(qwen235.capabilities.contains(.reasoning))
        XCTAssertNil(qwen235.reasoningConfig)

        let qwenCoderNext = ModelCatalog.modelInfo(
            for: "Qwen/Qwen3-Coder-Next-FP8",
            provider: .together
        )
        XCTAssertEqual(qwenCoderNext.contextWindow, 262_144)
        XCTAssertTrue(qwenCoderNext.capabilities.contains(.toolCalling))
        XCTAssertFalse(qwenCoderNext.capabilities.contains(.reasoning))
        XCTAssertNil(qwenCoderNext.reasoningConfig)

        let gptOSS = ModelCatalog.modelInfo(
            for: "openai/gpt-oss-20b",
            provider: .together
        )
        XCTAssertEqual(gptOSS.contextWindow, 128_000)
        XCTAssertTrue(gptOSS.capabilities.contains(.reasoning))
        XCTAssertEqual(gptOSS.reasoningConfig?.type, .effort)
        XCTAssertEqual(gptOSS.reasoningConfig?.defaultEffort, .medium)
    }

    func testDeepInfraCatalogMetadataUsesExactIDsAndConservativeFallback() {
        let glm51 = ModelCatalog.modelInfo(
            for: "zai-org/GLM-5.1",
            provider: .deepinfra
        )
        XCTAssertEqual(glm51.name, "GLM-5.1")
        XCTAssertEqual(glm51.contextWindow, 202_752)
        XCTAssertTrue(glm51.capabilities.contains(.streaming))
        XCTAssertTrue(glm51.capabilities.contains(.toolCalling))
        XCTAssertTrue(glm51.capabilities.contains(.reasoning))
        XCTAssertFalse(glm51.capabilities.contains(.vision))
        XCTAssertNil(glm51.reasoningConfig)

        let qwen36 = ModelCatalog.modelInfo(
            for: "Qwen/Qwen3.6-35B-A3B",
            provider: .deepinfra
        )
        XCTAssertEqual(qwen36.name, "Qwen3.6 35B A3B")
        XCTAssertEqual(qwen36.contextWindow, 262_144)
        XCTAssertTrue(qwen36.capabilities.contains(.toolCalling))
        XCTAssertTrue(qwen36.capabilities.contains(.vision))
        XCTAssertTrue(qwen36.capabilities.contains(.reasoning))
        XCTAssertNil(qwen36.reasoningConfig)

        let nemotronOmni = ModelCatalog.modelInfo(
            for: "nvidia/Nemotron-3-Nano-Omni-30B-A3B-Reasoning",
            provider: .deepinfra
        )
        XCTAssertEqual(nemotronOmni.contextWindow, 262_144)
        XCTAssertTrue(nemotronOmni.capabilities.contains(.toolCalling))
        XCTAssertTrue(nemotronOmni.capabilities.contains(.vision))
        XCTAssertTrue(nemotronOmni.capabilities.contains(.audio))
        XCTAssertTrue(nemotronOmni.capabilities.contains(.videoInput))
        XCTAssertTrue(nemotronOmni.capabilities.contains(.reasoning))
        XCTAssertNil(nemotronOmni.reasoningConfig)

        let glm5 = ModelCatalog.modelInfo(
            for: "zai-org/GLM-5",
            provider: .deepinfra
        )
        XCTAssertEqual(glm5.contextWindow, 202_752)
        XCTAssertTrue(glm5.capabilities.contains(.streaming))
        XCTAssertTrue(glm5.capabilities.contains(.toolCalling))
        XCTAssertTrue(glm5.capabilities.contains(.reasoning))
        XCTAssertFalse(glm5.capabilities.contains(.vision))
        XCTAssertNil(glm5.reasoningConfig)

        let qwen397 = ModelCatalog.modelInfo(
            for: "Qwen/Qwen3.5-397B-A17B",
            provider: .deepinfra
        )
        XCTAssertEqual(qwen397.contextWindow, 262_144)
        XCTAssertTrue(qwen397.capabilities.contains(.toolCalling))
        XCTAssertTrue(qwen397.capabilities.contains(.vision))
        XCTAssertFalse(qwen397.capabilities.contains(.reasoning))
        XCTAssertNil(qwen397.reasoningConfig)

        let qwen122 = ModelCatalog.modelInfo(
            for: "Qwen/Qwen3.5-122B-A10B",
            provider: .deepinfra
        )
        XCTAssertEqual(qwen122.contextWindow, 262_144)
        XCTAssertTrue(qwen122.capabilities.contains(.toolCalling))
        XCTAssertTrue(qwen122.capabilities.contains(.vision))
        XCTAssertFalse(qwen122.capabilities.contains(.reasoning))
        XCTAssertNil(qwen122.reasoningConfig)

        let kimiVision = ModelCatalog.modelInfo(
            for: "moonshotai/Kimi-K2.5",
            provider: .deepinfra
        )
        XCTAssertEqual(kimiVision.contextWindow, 262_144)
        XCTAssertTrue(kimiVision.capabilities.contains(.toolCalling))
        XCTAssertTrue(kimiVision.capabilities.contains(.reasoning))
        XCTAssertTrue(kimiVision.capabilities.contains(.vision))
        XCTAssertNil(kimiVision.reasoningConfig)

        let deepSeekV4Flash = ModelCatalog.modelInfo(
            for: "deepseek-ai/DeepSeek-V4-Flash",
            provider: .deepinfra
        )
        XCTAssertEqual(deepSeekV4Flash.name, "DeepSeek V4 Flash")
        XCTAssertEqual(deepSeekV4Flash.contextWindow, 1_048_576)
        XCTAssertNil(deepSeekV4Flash.maxOutputTokens)
        XCTAssertEqual(deepSeekV4Flash.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(deepSeekV4Flash.reasoningConfig?.type, .effort)
        XCTAssertEqual(deepSeekV4Flash.reasoningConfig?.defaultEffort, .high)

        let deepSeekV4Pro = ModelCatalog.modelInfo(
            for: "deepseek-ai/DeepSeek-V4-Pro",
            provider: .deepinfra
        )
        XCTAssertEqual(deepSeekV4Pro.name, "DeepSeek V4 Pro")
        XCTAssertEqual(deepSeekV4Pro.contextWindow, 65_536)
        XCTAssertNil(deepSeekV4Pro.maxOutputTokens)
        XCTAssertEqual(deepSeekV4Pro.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(deepSeekV4Pro.reasoningConfig?.type, .effort)
        XCTAssertEqual(deepSeekV4Pro.reasoningConfig?.defaultEffort, .high)

        let nemotronSuper = ModelCatalog.modelInfo(
            for: "nvidia/NVIDIA-Nemotron-3-Super-120B-A12B",
            provider: .deepinfra
        )
        XCTAssertEqual(nemotronSuper.contextWindow, 262_144)
        XCTAssertTrue(nemotronSuper.capabilities.contains(.toolCalling))
        XCTAssertTrue(nemotronSuper.capabilities.contains(.reasoning))

        let qwenMax = ModelCatalog.modelInfo(
            for: "Qwen/Qwen3-Max",
            provider: .deepinfra
        )
        XCTAssertEqual(qwenMax.contextWindow, 256_000)
        XCTAssertTrue(qwenMax.capabilities.contains(.toolCalling))
        XCTAssertFalse(qwenMax.capabilities.contains(.reasoning))

        let unknown = ModelCatalog.modelInfo(
            for: "zai-org/GLM-5-custom",
            provider: .deepinfra
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testDeepInfraSeededModelsUseCuratedExactIDs() {
        let seeded = Set(ModelCatalog.seededModels(for: .deepinfra).map(\.id))
        XCTAssertEqual(
            seeded,
            [
                "moonshotai/Kimi-K3",
                "moonshotai/Kimi-K2.7-Code",
                "deepseek-ai/DeepSeek-V4-Pro-0813",
                "deepseek-ai/DeepSeek-V4-Flash-0731",
                "deepseek-ai/DeepSeek-V4.1-Flash",
                "deepseek-ai/DeepSeek-V4.1-Flash-1017",
                "deepseek-ai/DeepSeek-V4.1-Flash-1214",
                "Qwen/Qwen3.8-2.4T-A95B",
                "Qwen/Qwen3.8-27B",
                "MiniMaxAI/MiniMax-M3",
                "MiniMaxAI/MiniMax-M2.7",
                "nvidia/NVIDIA-Nemotron-3.5-Lightning",
                "zai-org/GLM-5.3",
                "zai-org/GLM-5.3-Flash",
                "zai-org/GLM-5.2",
                "zai-org/GLM-5.1",
                "Qwen/Qwen3.6-35B-A3B",
                "nvidia/Nemotron-3-Nano-Omni-30B-A3B-Reasoning",
                "zai-org/GLM-5",
                "Qwen/Qwen3.5-397B-A17B",
                "Qwen/Qwen3.5-122B-A10B",
                "Qwen/Qwen3.5-35B-A3B",
                "Qwen/Qwen3.5-27B",
                "Qwen/Qwen3.5-9B",
            ]
        )
        XCTAssertFalse(seeded.contains("moonshotai/Kimi-K2-Instruct-0905"))
        XCTAssertFalse(seeded.contains("deepseek-ai/DeepSeek-V4-Flash"))
        XCTAssertFalse(seeded.contains("deepseek-ai/DeepSeek-V4-Pro"))

        let kimiK3 = ModelCatalog.modelInfo(for: "moonshotai/Kimi-K3", provider: .deepinfra)
        XCTAssertEqual(kimiK3.contextWindow, 1_048_576)
        XCTAssertEqual(kimiK3.maxOutputTokens, 131_072)
        XCTAssertTrue(kimiK3.capabilities.contains(.vision))
        XCTAssertEqual(kimiK3.reasoningConfig?.defaultEffort, .max)

        let ds1017 = ModelCatalog.modelInfo(for: "deepseek-ai/DeepSeek-V4.1-Flash-1017", provider: .deepinfra)
        XCTAssertEqual(ds1017.contextWindow, 1_048_576)
        XCTAssertEqual(ds1017.maxOutputTokens, 384_000)
        XCTAssertTrue(ds1017.capabilities.contains(.vision))
        XCTAssertTrue(ds1017.capabilities.contains(.reasoning))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .deepinfra, modelID: "deepseek-ai/DeepSeek-V4.1-Flash-1017"),
            [.none, .low, .high, .max]
        )

        let nemotronVL = ModelCatalog.modelInfo(for: "nvidia/NVIDIA-Nemotron-3.5-Super-VL", provider: .deepinfra)
        XCTAssertEqual(nemotronVL.contextWindow, 262_144)
        XCTAssertTrue(nemotronVL.capabilities.contains(.vision))
        XCTAssertTrue(nemotronVL.capabilities.contains(.reasoning))
        XCTAssertEqual(nemotronVL.reasoningConfig?.type, .toggle)

        let step5 = ModelCatalog.modelInfo(for: "stepfun-ai/Step-5-Preview", provider: .deepinfra)
        XCTAssertEqual(step5.contextWindow, 1_048_576)
        XCTAssertTrue(step5.capabilities.contains(.vision))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .deepinfra, modelID: "stepfun-ai/Step-5-Preview"),
            [.low, .medium, .high]
        )

        let ling31 = ModelCatalog.modelInfo(for: "inclusionAI/Ling-3.1-flash", provider: .deepinfra)
        XCTAssertEqual(ling31.contextWindow, 262_144)
        XCTAssertFalse(ling31.capabilities.contains(.vision))
        XCTAssertEqual(ling31.reasoningConfig?.type, .toggle)
    }

    func testDeepInfraLastWeekOpenModelsUseExactProviderIDs() {
        let pro = ModelCatalog.modelInfo(
            for: "deepseek-ai/DeepSeek-V4-Pro-0813",
            provider: .deepinfra
        )
        XCTAssertEqual(pro.contextWindow, 1_048_576)
        XCTAssertEqual(pro.maxOutputTokens, 384_000)
        XCTAssertEqual(pro.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .deepinfra,
                modelID: "deepseek-ai/DeepSeek-V4-Pro-0813"
            ),
            [.low, .high, .max]
        )

        let qwen = ModelCatalog.modelInfo(
            for: "Qwen/Qwen3.8-2.4T-A95B",
            provider: .deepinfra
        )
        XCTAssertEqual(qwen.contextWindow, 262_144)
        XCTAssertEqual(qwen.maxOutputTokens, 262_144)
        XCTAssertFalse(qwen.capabilities.contains(.vision))
        XCTAssertEqual(qwen.reasoningConfig?.defaultEffort, .xhigh)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .deepinfra,
                modelID: "Qwen/Qwen3.8-2.4T-A95B"
            ),
            [.low, .medium, .xhigh]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .deepinfra,
            modelID: "Qwen/Qwen3.8-2.4T-A95B"
        ))

        let lightning = ModelCatalog.modelInfo(
            for: "nvidia/NVIDIA-Nemotron-3.5-Lightning",
            provider: .deepinfra
        )
        XCTAssertEqual(lightning.contextWindow, 262_144)
        XCTAssertEqual(lightning.capabilities, [.streaming, .toolCalling, .promptCaching])
        XCTAssertNil(lightning.reasoningConfig)

        for id in [
            "deepseek-ai/DeepSeek-V4-Pro-0813-custom",
            "Qwen/Qwen3.8-2.4T-A95B-custom",
            "nvidia/NVIDIA-Nemotron-3.5-Lightning-custom"
        ] {
            let unknown = ModelCatalog.modelInfo(for: id, provider: .deepinfra)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], id)
            XCTAssertEqual(unknown.contextWindow, 128_000, id)
        }
    }

    func testUnknownTogetherModelUsesConservativeFallback() {
        let unknown = ModelCatalog.modelInfo(
            for: "Qwen/Qwen3.5-397B-A17B-custom",
            provider: .together
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testXAIGrok43CatalogUsesDocsVerifiedExactMetadata() {
        let grok43 = ModelCatalog.modelInfo(
            for: "grok-4.3",
            provider: .xai
        )

        XCTAssertEqual(grok43.name, "Grok 4.3")
        XCTAssertEqual(grok43.contextWindow, 1_000_000)
        XCTAssertTrue(grok43.capabilities.contains(.streaming))
        XCTAssertTrue(grok43.capabilities.contains(.toolCalling))
        XCTAssertTrue(grok43.capabilities.contains(.vision))
        XCTAssertTrue(grok43.capabilities.contains(.reasoning))
        XCTAssertTrue(grok43.capabilities.contains(.promptCaching))
        XCTAssertTrue(grok43.capabilities.contains(.nativePDF))
        XCTAssertTrue(grok43.capabilities.contains(.codeExecution))
        XCTAssertEqual(grok43.reasoningConfig?.type, .effort)
        XCTAssertEqual(grok43.reasoningConfig?.defaultEffort, ReasoningEffort.none)

        let multiAgent = ModelCatalog.modelInfo(
            for: "grok-4.20-multi-agent",
            provider: .xai
        )

        XCTAssertEqual(multiAgent.name, "Grok 4.20 Multi-Agent")
        XCTAssertEqual(multiAgent.contextWindow, 1_000_000)
        XCTAssertTrue(multiAgent.capabilities.contains(.streaming))
        XCTAssertFalse(multiAgent.capabilities.contains(.toolCalling))
        XCTAssertTrue(multiAgent.capabilities.contains(.vision))
        XCTAssertTrue(multiAgent.capabilities.contains(.reasoning))
        XCTAssertTrue(multiAgent.capabilities.contains(.promptCaching))
        XCTAssertTrue(multiAgent.capabilities.contains(.nativePDF))
        XCTAssertTrue(multiAgent.capabilities.contains(.codeExecution))
        XCTAssertEqual(multiAgent.reasoningConfig?.type, .effort)
        XCTAssertEqual(multiAgent.reasoningConfig?.defaultEffort, .low)

        let multiAgentSnapshot = ModelCatalog.modelInfo(
            for: "grok-4.20-multi-agent-0309",
            provider: .xai
        )

        XCTAssertEqual(multiAgentSnapshot.name, "Grok 4.20 Multi-Agent 0309")
        XCTAssertEqual(multiAgentSnapshot.contextWindow, 1_000_000)
        XCTAssertTrue(multiAgentSnapshot.capabilities.contains(.streaming))
        XCTAssertFalse(multiAgentSnapshot.capabilities.contains(.toolCalling))
        XCTAssertTrue(multiAgentSnapshot.capabilities.contains(.vision))
        XCTAssertTrue(multiAgentSnapshot.capabilities.contains(.reasoning))
        XCTAssertTrue(multiAgentSnapshot.capabilities.contains(.promptCaching))
        XCTAssertTrue(multiAgentSnapshot.capabilities.contains(.nativePDF))
        XCTAssertTrue(multiAgentSnapshot.capabilities.contains(.codeExecution))
        XCTAssertEqual(multiAgentSnapshot.reasoningConfig?.type, .effort)
        XCTAssertEqual(multiAgentSnapshot.reasoningConfig?.defaultEffort, .low)

        let grok420 = ModelCatalog.modelInfo(
            for: "grok-4.20",
            provider: .xai
        )

        XCTAssertEqual(grok420.name, "Grok 4.20")
        XCTAssertEqual(grok420.contextWindow, 1_000_000)
        XCTAssertTrue(grok420.capabilities.contains(.streaming))
        XCTAssertTrue(grok420.capabilities.contains(.toolCalling))
        XCTAssertTrue(grok420.capabilities.contains(.vision))
        XCTAssertTrue(grok420.capabilities.contains(.reasoning))
        XCTAssertTrue(grok420.capabilities.contains(.promptCaching))
        XCTAssertTrue(grok420.capabilities.contains(.nativePDF))
        XCTAssertTrue(grok420.capabilities.contains(.codeExecution))
        XCTAssertNil(grok420.reasoningConfig)

        let build = ModelCatalog.modelInfo(for: "grok-build-0.1", provider: .xai)
        XCTAssertEqual(build.contextWindow, 256_000)
        XCTAssertTrue(build.capabilities.contains(.toolCalling))
        XCTAssertTrue(build.capabilities.contains(.codeExecution))
        XCTAssertTrue(build.capabilities.contains(.reasoning))
        // Build reasoning is always-on and non-configurable — no effort UI/API.
        XCTAssertNil(build.reasoningConfig)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "grok-build-0.1", provider: .xai))

        let video15 = ModelCatalog.modelInfo(for: "grok-imagine-video-1.5", provider: .xai)
        XCTAssertTrue(video15.capabilities.contains(.videoGeneration))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "grok-imagine-video-1.5", provider: .xai))

        let unknown = ModelCatalog.modelInfo(
            for: "grok-4.3-custom",
            provider: .xai
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testOpenRouterXAIGrokCatalogUsesExactProviderPrefixedIDs() {
        let grok43 = ModelCatalog.modelInfo(
            for: "x-ai/grok-4.3",
            provider: .openrouter
        )
        XCTAssertEqual(grok43.name, "xAI: Grok 4.3")
        XCTAssertEqual(grok43.contextWindow, 1_000_000)
        XCTAssertTrue(grok43.capabilities.contains(.streaming))
        XCTAssertTrue(grok43.capabilities.contains(.toolCalling))
        XCTAssertTrue(grok43.capabilities.contains(.vision))
        XCTAssertTrue(grok43.capabilities.contains(.reasoning))
        XCTAssertTrue(grok43.capabilities.contains(.promptCaching))
        XCTAssertFalse(grok43.capabilities.contains(.nativePDF))
        XCTAssertEqual(grok43.reasoningConfig?.defaultEffort, .low)

        let grok420 = ModelCatalog.modelInfo(
            for: "x-ai/grok-4.20",
            provider: .openrouter
        )
        XCTAssertEqual(grok420.name, "xAI: Grok 4.20")
        XCTAssertEqual(grok420.contextWindow, 2_000_000)
        XCTAssertTrue(grok420.capabilities.contains(.toolCalling))
        XCTAssertTrue(grok420.capabilities.contains(.vision))
        XCTAssertTrue(grok420.capabilities.contains(.reasoning))
        XCTAssertTrue(grok420.capabilities.contains(.promptCaching))
        XCTAssertFalse(grok420.capabilities.contains(.nativePDF))
        XCTAssertEqual(grok420.reasoningConfig?.defaultEffort, .medium)

        let multiAgent = ModelCatalog.modelInfo(
            for: "x-ai/grok-4.20-multi-agent",
            provider: .openrouter
        )
        XCTAssertEqual(multiAgent.name, "xAI: Grok 4.20 Multi-Agent")
        XCTAssertEqual(multiAgent.contextWindow, 2_000_000)
        XCTAssertTrue(multiAgent.capabilities.contains(.streaming))
        XCTAssertFalse(multiAgent.capabilities.contains(.toolCalling))
        XCTAssertTrue(multiAgent.capabilities.contains(.vision))
        XCTAssertTrue(multiAgent.capabilities.contains(.reasoning))
        XCTAssertTrue(multiAgent.capabilities.contains(.promptCaching))
        XCTAssertFalse(multiAgent.capabilities.contains(.nativePDF))
        XCTAssertEqual(multiAgent.reasoningConfig?.type, .effort)
        XCTAssertEqual(multiAgent.reasoningConfig?.defaultEffort, .low)

        let unknown = ModelCatalog.modelInfo(
            for: "x-ai/grok-4.20-multi-agent-0309",
            provider: .openrouter
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testFireworksSeededModelsPreferExactKimiK3Default() throws {
        let seeded = ModelCatalog.seededModels(for: .fireworks).map(\.id)

        XCTAssertEqual(seeded.first, "accounts/fireworks/models/kimi-k3")
        XCTAssertTrue(seeded.contains("fireworks/kimi-k2p6"))
        XCTAssertTrue(seeded.contains("fireworks/qwen3p6-plus"))
        XCTAssertTrue(seeded.contains("accounts/fireworks/models/deepseek-v4-pro-0813"))
        XCTAssertTrue(seeded.contains("accounts/fireworks/models/qwen3p8-2p4t-a95b"))
        XCTAssertFalse(seeded.contains("accounts/fireworks/models/deepseek-v4-pro"))
        XCTAssertTrue(seeded.contains("fireworks/deepseek-v3p2"))
        XCTAssertTrue(seeded.contains("fireworks/kimi-k2-instruct-0905"))
        XCTAssertTrue(seeded.contains("fireworks/glm-5"))
        XCTAssertTrue(seeded.contains("fireworks/minimax-m2p5"))
        XCTAssertFalse(seeded.contains("accounts/fireworks/models/kimi-k2p6"))
        // Short alias and fast router stay catalog-only (not seeded).
        XCTAssertFalse(seeded.contains("fireworks/kimi-k3"))
        XCTAssertFalse(seeded.contains("accounts/fireworks/routers/kimi-k3-fast"))

        let v4ProIndex = try XCTUnwrap(seeded.firstIndex(of: "accounts/fireworks/models/deepseek-v4-pro-0813"))
        let v32Index = try XCTUnwrap(seeded.firstIndex(of: "fireworks/deepseek-v3p2"))
        XCTAssertLessThan(v4ProIndex, v32Index)

        let kimiK3 = ModelCatalog.modelInfo(for: "accounts/fireworks/models/kimi-k3", provider: .fireworks)
        XCTAssertEqual(kimiK3.contextWindow, 1_048_576)
        XCTAssertEqual(kimiK3.maxOutputTokens, 131_072)
        XCTAssertTrue(kimiK3.capabilities.contains(.vision))
        XCTAssertEqual(kimiK3.reasoningConfig?.defaultEffort, .max)
    }

    func testFireworksLastWeekOpenModelsUseExactProviderIDs() {
        let pro = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/deepseek-v4-pro-0813",
            provider: .fireworks
        )
        XCTAssertEqual(pro.contextWindow, 1_040_000)
        XCTAssertEqual(pro.maxOutputTokens, 384_000)
        XCTAssertEqual(pro.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .fireworks,
                modelID: "accounts/fireworks/models/deepseek-v4-pro-0813"
            ),
            [.low, .high, .max]
        )

        let qwen = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/qwen3p8-2p4t-a95b",
            provider: .fireworks
        )
        XCTAssertEqual(qwen.contextWindow, 262_144)
        XCTAssertFalse(qwen.capabilities.contains(.vision))
        XCTAssertEqual(qwen.reasoningConfig?.defaultEffort, .xhigh)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .fireworks,
                modelID: "fireworks/qwen3p8-max"
            ),
            [.low, .medium, .xhigh]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .fireworks,
            modelID: "accounts/fireworks/models/qwen3p8-2p4t-a95b"
        ))
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .fireworks,
            modelID: "accounts/fireworks/models/deepseek-v4-pro-0813"
        ))
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .fireworks,
            modelID: "accounts/fireworks/models/deepseek-v4-flash-0731"
        ))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .fireworks,
            modelID: "accounts/fireworks/models/glm-5p3"
        ))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .fireworks,
            modelID: "accounts/fireworks/routers/glm-5p3-fast"
        ))

        let flash = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/glm-5p3-flash",
            provider: .fireworks
        )
        XCTAssertEqual(flash.contextWindow, 1_040_000)
        XCTAssertEqual(flash.maxOutputTokens, 131_072)
        XCTAssertEqual(
            flash.capabilities,
            [.streaming, .toolCalling, .vision, .reasoning, .promptCaching]
        )
        XCTAssertFalse(flash.capabilities.contains(.videoInput))
        XCTAssertEqual(flash.reasoningConfig?.type, .effort)
        XCTAssertEqual(flash.reasoningConfig?.defaultEffort, .max)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .fireworks,
                modelID: "fireworks/glm-5p3-flash"
            ),
            [.low, .high, .max]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .fireworks,
            modelID: "accounts/fireworks/models/glm-5p3-flash"
        ))
        XCTAssertTrue(ModelCatalog.seededModels(for: .fireworks).map(\.id).contains(
            "accounts/fireworks/models/glm-5p3-flash"
        ))
        XCTAssertFalse(ModelCatalog.seededModels(for: .fireworks).map(\.id).contains(
            "fireworks/glm-5p3-flash"
        ))
    }

    func testOpenRouterLastWeekOpenModelsUseExactProviderIDs() {
        let qwen27 = ModelCatalog.modelInfo(for: "qwen/qwen3.8-27b", provider: .openrouter)
        XCTAssertEqual(qwen27.contextWindow, 262_144)
        XCTAssertEqual(qwen27.maxOutputTokens, 131_072)
        XCTAssertTrue(qwen27.capabilities.contains(.vision))
        XCTAssertTrue(qwen27.capabilities.contains(.videoInput))
        XCTAssertEqual(qwen27.reasoningConfig?.defaultEffort, .xhigh)
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(for: .openrouter, modelID: "qwen/qwen3.8-27b"))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: "qwen/qwen3.8-27b"),
            [.low, .medium, .xhigh]
        )

        let qwen24t = ModelCatalog.modelInfo(for: "qwen/qwen3.8-2.4t-a95b", provider: .openrouter)
        XCTAssertEqual(qwen24t.contextWindow, 1_048_576)
        XCTAssertEqual(qwen24t.maxOutputTokens, 262_144)
        XCTAssertFalse(qwen24t.capabilities.contains(.vision))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .openrouter,
            modelID: "qwen/qwen3.8-2.4t-a95b"
        ))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: "qwen/qwen3.8-2.4t-a95b"),
            [.low, .medium, .xhigh]
        )

        let cloudMax = ModelCatalog.modelInfo(for: "qwen/qwen3.8-max", provider: .openrouter)
        XCTAssertEqual(cloudMax.contextWindow, 1_000_000)
        XCTAssertEqual(cloudMax.maxOutputTokens, 131_072)
        XCTAssertTrue(cloudMax.capabilities.contains(.vision))
        XCTAssertTrue(cloudMax.capabilities.contains(.videoInput))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .openrouter,
            modelID: "qwen/qwen3.8-max"
        ))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: "qwen/qwen3.8-max"),
            [.minimal, .low, .medium, .high, .xhigh]
        )

        let pro = ModelCatalog.modelInfo(for: "deepseek/deepseek-v4-pro-0813", provider: .openrouter)
        XCTAssertEqual(pro.contextWindow, 1_048_576)
        XCTAssertEqual(pro.maxOutputTokens, 384_000)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .openrouter,
                modelID: "deepseek/deepseek-v4-pro-0813"
            ),
            [.low, .high, .max]
        )
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .openrouter,
            modelID: "deepseek/deepseek-v4-pro-0813"
        ))

        let lightning = ModelCatalog.modelInfo(for: "nvidia/nemotron-3.5-lightning", provider: .openrouter)
        XCTAssertEqual(lightning.contextWindow, 1_000_000)
        XCTAssertEqual(lightning.maxOutputTokens, 131_072)
        XCTAssertEqual(lightning.reasoningConfig?.type, .toggle)
        XCTAssertTrue(lightning.capabilities.contains(.promptCaching))

        let lightningFree = ModelCatalog.modelInfo(
            for: "nvidia/nemotron-3.5-lightning:free",
            provider: .openrouter
        )
        XCTAssertEqual(lightningFree.maxOutputTokens, 65_536)
        XCTAssertFalse(lightningFree.capabilities.contains(.promptCaching))

        for id in ["qwen/qwen3.8-27b-preview", "qwen/qwen3.8-max-preview", "deepseek/deepseek-v4-pro-0813-custom"] {
            let unknown = ModelCatalog.modelInfo(for: id, provider: .openrouter)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], id)
            XCTAssertEqual(unknown.contextWindow, 128_000, id)
        }
    }

    func testFireworksCatalogMetadataUsesExactIDsAndConservativeFallback() {
        let qwen36 = ModelCatalog.modelInfo(
            for: "fireworks/qwen3p6-plus",
            provider: .fireworks
        )
        XCTAssertEqual(qwen36.contextWindow, 128_000)
        XCTAssertTrue(qwen36.capabilities.contains(.toolCalling))
        XCTAssertTrue(qwen36.capabilities.contains(.vision))
        XCTAssertFalse(qwen36.capabilities.contains(.reasoning))
        XCTAssertNil(qwen36.reasoningConfig)

        let deepSeek = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/deepseek-v3p2",
            provider: .fireworks
        )
        XCTAssertEqual(deepSeek.contextWindow, 163_800)
        XCTAssertTrue(deepSeek.capabilities.contains(.toolCalling))
        XCTAssertFalse(deepSeek.capabilities.contains(.vision))
        XCTAssertFalse(deepSeek.capabilities.contains(.reasoning))
        XCTAssertNil(deepSeek.reasoningConfig)

        let kimiInstruct = ModelCatalog.modelInfo(
            for: "fireworks/kimi-k2-instruct-0905",
            provider: .fireworks
        )
        XCTAssertEqual(kimiInstruct.contextWindow, 262_100)
        XCTAssertTrue(kimiInstruct.capabilities.contains(.toolCalling))
        XCTAssertFalse(kimiInstruct.capabilities.contains(.vision))
        XCTAssertFalse(kimiInstruct.capabilities.contains(.reasoning))
        XCTAssertNil(kimiInstruct.reasoningConfig)

        let qwen235 = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/qwen3-235b-a22b",
            provider: .fireworks
        )
        XCTAssertEqual(qwen235.contextWindow, 131_100)
        XCTAssertTrue(qwen235.capabilities.contains(.toolCalling))
        XCTAssertFalse(qwen235.capabilities.contains(.reasoning))
        XCTAssertNil(qwen235.reasoningConfig)

        let kimiThinking = ModelCatalog.modelInfo(
            for: "fireworks/kimi-k2-thinking",
            provider: .fireworks
        )
        XCTAssertEqual(kimiThinking.name, "Kimi K2 Thinking")
        XCTAssertEqual(kimiThinking.contextWindow, 262_100)
        XCTAssertTrue(kimiThinking.capabilities.contains(.toolCalling))
        XCTAssertTrue(kimiThinking.capabilities.contains(.reasoning))
        XCTAssertFalse(kimiThinking.capabilities.contains(.vision))
        XCTAssertNil(kimiThinking.reasoningConfig)
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .fireworks, modelID: "fireworks/kimi-k2-thinking"))

        let kimiThinkingAccount = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/kimi-k2-thinking",
            provider: .fireworks
        )
        XCTAssertEqual(kimiThinkingAccount.name, "Kimi K2 Thinking")
        XCTAssertEqual(kimiThinkingAccount.contextWindow, 262_100)
        XCTAssertTrue(kimiThinkingAccount.capabilities.contains(.reasoning))
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .fireworks, modelID: "accounts/fireworks/models/kimi-k2-thinking"))

        let deepSeekV4Pro = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/deepseek-v4-pro",
            provider: .fireworks
        )
        XCTAssertEqual(deepSeekV4Pro.name, "DeepSeek V4 Pro")
        XCTAssertEqual(deepSeekV4Pro.contextWindow, 1_048_600)
        XCTAssertNil(deepSeekV4Pro.maxOutputTokens)
        XCTAssertEqual(deepSeekV4Pro.capabilities, [.streaming, .toolCalling, .reasoning])
        XCTAssertEqual(deepSeekV4Pro.reasoningConfig?.type, .effort)
        XCTAssertEqual(deepSeekV4Pro.reasoningConfig?.defaultEffort, .high)

        let deepSeekV4ProAlias = ModelCatalog.modelInfo(
            for: "deepseek-ai/deepseek-v4-pro",
            provider: .fireworks
        )
        XCTAssertEqual(deepSeekV4ProAlias.contextWindow, 1_048_600)
        XCTAssertEqual(deepSeekV4ProAlias.capabilities, [.streaming, .toolCalling, .reasoning])
        XCTAssertEqual(deepSeekV4ProAlias.reasoningConfig?.defaultEffort, .high)

        let undocumentedV4Pro = ModelCatalog.modelInfo(
            for: "fireworks/deepseek-v4-pro",
            provider: .fireworks
        )
        XCTAssertEqual(undocumentedV4Pro.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(undocumentedV4Pro.contextWindow, 128_000)
        XCTAssertNil(undocumentedV4Pro.reasoningConfig)

        let unknown = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/qwen3p6-plus-custom",
            provider: .fireworks
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testSambaNovaCatalogMetadataUsesExactIDs() {
        let miniMax = ModelCatalog.modelInfo(
            for: "MiniMax-M2.5",
            provider: .sambanova
        )
        XCTAssertEqual(miniMax.contextWindow, 160_000)
        XCTAssertTrue(miniMax.capabilities.contains(.vision))
        XCTAssertFalse(miniMax.capabilities.contains(.reasoning))

        let deepSeekV32 = ModelCatalog.modelInfo(
            for: "DeepSeek-V3.2",
            provider: .sambanova
        )
        XCTAssertEqual(deepSeekV32.contextWindow, 8_192)
        XCTAssertEqual(deepSeekV32.capabilities, [.streaming])
        XCTAssertNil(deepSeekV32.reasoningConfig)

        let qwen235 = ModelCatalog.modelInfo(
            for: "Qwen3-235B-A22B-Instruct-2507",
            provider: .sambanova
        )
        XCTAssertEqual(qwen235.contextWindow, 64_000)
        XCTAssertTrue(qwen235.capabilities.contains(.toolCalling))
        XCTAssertTrue(qwen235.capabilities.contains(.reasoning))
        XCTAssertEqual(qwen235.reasoningConfig?.type, .toggle)

        let gptOSS = ModelCatalog.modelInfo(
            for: "gpt-oss-120b",
            provider: .sambanova
        )
        XCTAssertEqual(gptOSS.contextWindow, 128_000)
        XCTAssertEqual(gptOSS.reasoningConfig?.type, .effort)
    }

    func testCerebrasCatalogMetadataUsesExactIDsAndConservativeFallback() {
        let qwen235 = ModelCatalog.modelInfo(
            for: "qwen-3-235b-a22b-instruct-2507",
            provider: .cerebras
        )
        XCTAssertEqual(qwen235.contextWindow, 65_000)
        XCTAssertEqual(qwen235.maxOutputTokens, 32_000)
        XCTAssertTrue(qwen235.capabilities.contains(.toolCalling))
        XCTAssertFalse(qwen235.capabilities.contains(.reasoning))
        XCTAssertNil(qwen235.reasoningConfig)

        let glm47 = ModelCatalog.modelInfo(
            for: "zai-glm-4.7",
            provider: .cerebras
        )
        XCTAssertEqual(glm47.contextWindow, 64_000)
        XCTAssertEqual(glm47.maxOutputTokens, 40_000)
        XCTAssertTrue(glm47.capabilities.contains(.reasoning))
        XCTAssertEqual(glm47.reasoningConfig?.type, .toggle)

        let gptOSS = ModelCatalog.modelInfo(
            for: "gpt-oss-120b",
            provider: .cerebras
        )
        XCTAssertEqual(gptOSS.contextWindow, 128_000)
        XCTAssertTrue(gptOSS.capabilities.contains(.reasoning))
        XCTAssertEqual(gptOSS.reasoningConfig?.type, .effort)

        let unknown = ModelCatalog.modelInfo(
            for: "qwen-3-235b-a22b-instruct-2507-custom",
            provider: .cerebras
        )
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testDeepSeekV4CatalogCarriesDocsVerifiedMetadataAndExactIDs() {
        let flash = ModelCatalog.modelInfo(for: "deepseek-v4-flash", provider: .deepseek)
        XCTAssertEqual(flash.name, "DeepSeek V4 Flash")
        XCTAssertEqual(flash.contextWindow, 1_000_000)
        XCTAssertEqual(flash.maxOutputTokens, 384_000)
        XCTAssertTrue(flash.capabilities.contains(.streaming))
        XCTAssertTrue(flash.capabilities.contains(.toolCalling))
        XCTAssertTrue(flash.capabilities.contains(.reasoning))
        XCTAssertTrue(flash.capabilities.contains(.promptCaching))
        XCTAssertEqual(flash.reasoningConfig?.type, .effort)
        XCTAssertEqual(flash.reasoningConfig?.defaultEffort, .high)

        let pro = ModelCatalog.modelInfo(for: "deepseek-v4-pro", provider: .deepseek)
        XCTAssertEqual(pro.name, "DeepSeek V4 Pro")
        XCTAssertEqual(pro.contextWindow, 1_000_000)
        XCTAssertEqual(pro.maxOutputTokens, 384_000)
        XCTAssertEqual(pro.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(pro.reasoningConfig?.type, .effort)
        XCTAssertEqual(pro.reasoningConfig?.defaultEffort, .high)

        let unknown = ModelCatalog.modelInfo(for: "deepseek-v4-pro-custom", provider: .deepseek)
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.maxOutputTokens)
        XCTAssertNil(unknown.reasoningConfig)

        let vision = ModelCatalog.modelInfo(for: "deepseek-v4-flash-vision-exp", provider: .deepseek)
        XCTAssertEqual(vision.name, "DeepSeek V4 Flash Vision (Exp)")
        XCTAssertEqual(vision.contextWindow, 1_000_000)
        XCTAssertEqual(vision.maxOutputTokens, 384_000)
        XCTAssertEqual(
            vision.capabilities,
            [.streaming, .toolCalling, .vision, .reasoning, .promptCaching]
        )
        XCTAssertEqual(vision.reasoningConfig?.type, .effort)
        XCTAssertEqual(vision.reasoningConfig?.defaultEffort, .high)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "deepseek-v4-flash-vision-exp", provider: .deepseek))
        XCTAssertFalse(
            ModelCatalog.seededModels(for: .deepseek).contains { $0.id == "deepseek-v4-flash-vision-exp" }
        )

        let visionCustom = ModelCatalog.modelInfo(
            for: "deepseek-v4-flash-vision-exp-custom",
            provider: .deepseek
        )
        XCTAssertEqual(visionCustom.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(visionCustom.contextWindow, 128_000)
        XCTAssertNil(visionCustom.maxOutputTokens)
        XCTAssertNil(visionCustom.reasoningConfig)
        XCTAssertFalse(
            ModelCatalog.isFullySupported(
                modelID: "deepseek-v4-flash-vision-exp-custom",
                provider: .deepseek
            )
        )
    }

    func testXAIGrokImagineImage20CatalogUsesDocsVerifiedExactMetadata() {
        let image20 = ModelCatalog.modelInfo(for: "grok-imagine-image-2.0", provider: .xai)
        XCTAssertEqual(image20.name, "Grok Imagine Image 2.0")
        XCTAssertEqual(image20.contextWindow, 32_768)
        XCTAssertNil(image20.maxOutputTokens)
        XCTAssertEqual(image20.capabilities, [.imageGeneration])
        XCTAssertNil(image20.reasoningConfig)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "grok-imagine-image-2.0", provider: .xai))
        XCTAssertTrue(ModelCatalog.seededModels(for: .xai).contains { $0.id == "grok-imagine-image-2.0" })

        let custom = ModelCatalog.modelInfo(for: "grok-imagine-image-2.0-custom", provider: .xai)
        XCTAssertEqual(custom.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(custom.contextWindow, 128_000)
        XCTAssertNil(custom.maxOutputTokens)
        XCTAssertNil(custom.reasoningConfig)
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "grok-imagine-image-2.0-custom", provider: .xai))
    }

    func testDeepSeekV4FlashVisionExpCatalogIsExactIDOnly() {
        let vision = ModelCatalog.modelInfo(for: "deepseek-v4-flash-vision-exp", provider: .deepseek)
        XCTAssertEqual(vision.name, "DeepSeek V4 Flash Vision (Exp)")
        XCTAssertEqual(vision.contextWindow, 1_000_000)
        XCTAssertEqual(vision.maxOutputTokens, 384_000)
        XCTAssertEqual(
            vision.capabilities,
            [.streaming, .toolCalling, .vision, .reasoning, .promptCaching]
        )
        XCTAssertEqual(vision.reasoningConfig?.type, .effort)
        XCTAssertEqual(vision.reasoningConfig?.defaultEffort, .high)
        XCTAssertFalse(ModelCatalog.seededModels(for: .deepseek).contains { $0.id == "deepseek-v4-flash-vision-exp" })

        let custom = ModelCatalog.modelInfo(for: "deepseek-v4-flash-vision-exp-custom", provider: .deepseek)
        XCTAssertEqual(custom.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(custom.contextWindow, 128_000)
        XCTAssertNil(custom.maxOutputTokens)
        XCTAssertNil(custom.reasoningConfig)
        XCTAssertFalse(custom.capabilities.contains(.vision))
    }

    func testGeminiOmniFlashCatalogIsGeminiAPIOnly() {
        let omni = ModelCatalog.modelInfo(for: "gemini-omni-1.1-flash", provider: .gemini)
        XCTAssertEqual(omni.name, "Gemini Omni Flash")
        XCTAssertEqual(omni.contextWindow, 1_048_576)
        XCTAssertNil(omni.maxOutputTokens)
        XCTAssertEqual(omni.capabilities, [.videoGeneration])
        XCTAssertNil(omni.reasoningConfig)
        XCTAssertFalse(omni.capabilities.contains(.videoInput))
        XCTAssertFalse(ModelCatalog.seededModels(for: .gemini).contains { $0.id == "gemini-omni-1.1-flash" })

        let preview = ModelCatalog.modelInfo(for: "gemini-omni-flash-preview", provider: .gemini)
        XCTAssertEqual(preview.capabilities, [.videoGeneration])
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .gemini, modelID: "gemini-omni-flash-preview"))

        let custom = ModelCatalog.modelInfo(for: "gemini-omni-1.1-flash-custom", provider: .gemini)
        XCTAssertEqual(custom.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(custom.contextWindow, 128_000)
        XCTAssertNil(custom.maxOutputTokens)
        XCTAssertNil(custom.reasoningConfig)

        let vertex = ModelCatalog.modelInfo(for: "gemini-omni-1.1-flash", provider: .vertexai)
        XCTAssertEqual(vertex.capabilities, [.streaming, .toolCalling])
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .vertexai, modelID: "gemini-omni-1.1-flash"))
    }

    func testNewOpenRouterModelsExposeVerifiedCatalogMetadata() {
        struct Case {
            let id: String
            let contextWindow: Int
            let maxOutputTokens: Int?
            let required: ModelCapability
            let hasReasoning: Bool
            let effort: ReasoningEffort?
        }

        // Representative slice of the newly curated OpenRouter records, including `~` family
        // aliases, free variants, a router, and hybrid (reasoning-off-by-default) models.
        let cases: [Case] = [
            Case(id: "qwen/qwen3.7-plus", contextWindow: 1_000_000, maxOutputTokens: 65_536,
                 required: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching], hasReasoning: true, effort: .medium),
            Case(id: "minimax/minimax-m3", contextWindow: 1_048_576, maxOutputTokens: 512_000,
                 required: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching], hasReasoning: true, effort: .high),
            Case(id: "anthropic/claude-opus-4.8", contextWindow: 1_000_000, maxOutputTokens: 128_000,
                 required: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching], hasReasoning: true, effort: .high),
            Case(id: "openai/gpt-5.5", contextWindow: 1_050_000, maxOutputTokens: 128_000,
                 required: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching], hasReasoning: true, effort: .medium),
            Case(id: "openai/gpt-5.4-mini", contextWindow: 400_000, maxOutputTokens: 128_000,
                 required: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching], hasReasoning: true, effort: ReasoningEffort.none),
            Case(id: "openai/gpt-chat-latest", contextWindow: 400_000, maxOutputTokens: 128_000,
                 required: [.streaming, .toolCalling, .vision, .promptCaching], hasReasoning: false, effort: nil),
            Case(id: "~openai/gpt-latest", contextWindow: 1_050_000, maxOutputTokens: 128_000,
                 required: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching], hasReasoning: true, effort: .medium),
            Case(id: "~anthropic/claude-opus-latest", contextWindow: 1_000_000, maxOutputTokens: 128_000,
                 required: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching], hasReasoning: true, effort: .medium),
            Case(id: "~google/gemini-pro-latest", contextWindow: 1_048_576, maxOutputTokens: 65_536,
                 required: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching], hasReasoning: true, effort: .high),
            Case(id: "google/gemma-4-31b-it:free", contextWindow: 262_144, maxOutputTokens: 32_768,
                 required: [.streaming, .toolCalling, .vision, .reasoning], hasReasoning: true, effort: ReasoningEffort.none),
            Case(id: "nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free", contextWindow: 256_000, maxOutputTokens: 65_536,
                 required: [.streaming, .toolCalling, .vision, .audio, .reasoning], hasReasoning: true, effort: .low),
            Case(id: "openrouter/pareto-code", contextWindow: 2_000_000, maxOutputTokens: nil,
                 required: [.streaming], hasReasoning: false, effort: nil),
            Case(id: "z-ai/glm-5.2", contextWindow: 1_048_576, maxOutputTokens: 262_144,
                 required: [.streaming, .toolCalling, .reasoning, .promptCaching], hasReasoning: true, effort: .high),
            Case(id: "z-ai/glm-5.1", contextWindow: 202_752, maxOutputTokens: 131_072,
                 required: [.streaming, .toolCalling, .reasoning, .promptCaching], hasReasoning: true, effort: .high),
            Case(id: "xiaomi/mimo-v2.5", contextWindow: 1_048_576, maxOutputTokens: 131_072,
                 required: [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching], hasReasoning: true, effort: .medium),
        ]

        // Native PDF and provider-native code execution are still text-fallback /
        // unrouted on this adapter. `.videoInput` is no longer blanket-forbidden — it is
        // pinned per model against the live-probe list (see
        // `openRouterVideoInputVerifiedModelIDs`).
        let forbidden: ModelCapability = [.nativePDF, .codeExecution]

        for c in cases {
            let model = ModelCatalog.modelInfo(for: c.id, provider: .openrouter)
            XCTAssertEqual(model.contextWindow, c.contextWindow, c.id)
            XCTAssertEqual(model.maxOutputTokens, c.maxOutputTokens, c.id)
            XCTAssertTrue(model.capabilities.isSuperset(of: c.required), "\(c.id) missing expected capabilities")
            XCTAssertTrue(model.capabilities.isDisjoint(with: forbidden), "\(c.id) must not claim PDF/code-exec on OpenRouter")
            XCTAssertEqual(
                model.capabilities.contains(.videoInput),
                Self.openRouterVideoInputVerifiedModelIDs.contains(c.id),
                "\(c.id) .videoInput must match the live-probe list"
            )
            if c.hasReasoning {
                XCTAssertEqual(model.reasoningConfig?.type, .effort, c.id)
                XCTAssertEqual(model.reasoningConfig?.defaultEffort, c.effort, c.id)
            } else {
                XCTAssertNil(model.reasoningConfig, c.id)
            }
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: c.id, provider: .openrouter), c.id)
        }

        // Reka Edge name was normalized to the catalog-wide "Vendor: Model" convention and is non-reasoning.
        let reka = ModelCatalog.modelInfo(for: "rekaai/reka-edge", provider: .openrouter)
        XCTAssertEqual(reka.name, "Reka AI: Reka Edge")
        XCTAssertTrue(reka.capabilities.contains(.vision))
        XCTAssertFalse(reka.capabilities.contains(.reasoning))
        XCTAssertNil(reka.reasoningConfig)
    }

    func testNewOpenRouterModelsRequireExactIDs() {
        // Near-miss ids (including `~` aliases) must fall back to conservative defaults.
        for id in ["~openai/gpt-latest-custom", "minimax/minimax-m3-preview", "z-ai/glm-5.2-custom", "z-ai/glm-5.1-custom"] {
            let unknown = ModelCatalog.modelInfo(for: id, provider: .openrouter)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], id)
            XCTAssertEqual(unknown.contextWindow, 128_000, id)
            XCTAssertNil(unknown.maxOutputTokens, id)
            XCTAssertNil(unknown.reasoningConfig, id)
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: id, provider: .openrouter), id)
        }
    }

    // MARK: - July 2026 additions (GPT-5.6, Grok 4.5, OpenCode Go, OpenRouter)

    func testOpenAIGPT56FamilyCatalogUsesDocsVerifiedExactMetadata() {
        // GPT-5.6 ships as Sol/Terra/Luna (no mini/nano naming, no dated snapshots yet),
        // all 1,050,000 context / 128,000 output with default medium effort.
        for id in ["gpt-5.6-sol", "gpt-5.6-terra", "gpt-5.6-luna"] {
            let model = ModelCatalog.modelInfo(for: id, provider: .openai)
            XCTAssertEqual(model.contextWindow, 1_050_000, id)
            XCTAssertEqual(model.maxOutputTokens, 128_000, id)
            XCTAssertTrue(model.capabilities.contains(.streaming), id)
            XCTAssertTrue(model.capabilities.contains(.toolCalling), id)
            XCTAssertTrue(model.capabilities.contains(.vision), id)
            XCTAssertTrue(model.capabilities.contains(.reasoning), id)
            XCTAssertTrue(model.capabilities.contains(.promptCaching), id)
            XCTAssertTrue(model.capabilities.contains(.nativePDF), id)
            XCTAssertTrue(model.capabilities.contains(.codeExecution), id)
            XCTAssertEqual(model.reasoningConfig?.type, .effort, id)
            XCTAssertEqual(model.reasoningConfig?.defaultEffort, .medium, id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .openai), id)

            // Gateway twins mirror the verified limits under compound IDs.
            for gateway in [ProviderType.cloudflareAIGateway, .vercelAIGateway] {
                let gatewayModel = ModelCatalog.modelInfo(for: "openai/\(id)", provider: gateway)
                XCTAssertEqual(gatewayModel.contextWindow, 1_050_000, "openai/\(id) via \(gateway)")
                XCTAssertEqual(gatewayModel.maxOutputTokens, 128_000, "openai/\(id) via \(gateway)")
                XCTAssertEqual(gatewayModel.reasoningConfig?.defaultEffort, .medium, "openai/\(id) via \(gateway)")
                XCTAssertFalse(gatewayModel.capabilities.contains(.nativePDF), "openai/\(id) via \(gateway)")
            }
        }

        // No dated snapshots are published for 5.6 — a guessed dated twin must miss.
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "gpt-5.6-sol-2026-07-09", provider: .openai))
        // Official `gpt-5.6` alias routes to Sol and is catalog-recognized.
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "gpt-5.6", provider: .openai))
    }

    func testOpenAIDaybreakCatalogUsesDocsVerifiedExactMetadata() {
        let expected: ModelCapability = [
            .streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution,
        ]

        let cyber = ModelCatalog.modelInfo(for: "gpt-5.6-cyber", provider: .openai)
        XCTAssertEqual(cyber.name, "GPT-5.6 Cyber")
        XCTAssertEqual(cyber.capabilities, expected)
        XCTAssertEqual(cyber.contextWindow, 400_000)
        XCTAssertEqual(cyber.maxOutputTokens, 128_000)
        XCTAssertEqual(cyber.reasoningConfig?.type, .effort)
        XCTAssertEqual(cyber.reasoningConfig?.defaultEffort, .medium)
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "gpt-5.6-cyber", provider: .openai))

        let red = ModelCatalog.modelInfo(for: "gpt-daybreak-red-latest", provider: .openai)
        XCTAssertEqual(red.name, "Daybreak Red")
        XCTAssertEqual(red.capabilities, expected)
        XCTAssertEqual(red.contextWindow, 400_000)
        XCTAssertEqual(red.maxOutputTokens, 128_000)
        XCTAssertEqual(red.reasoningConfig?.type, .effort)
        XCTAssertEqual(red.reasoningConfig?.defaultEffort, .medium)
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "gpt-daybreak-red-latest", provider: .openai))

        let blue = ModelCatalog.modelInfo(for: "gpt-daybreak-blue-latest", provider: .openai)
        XCTAssertEqual(blue.name, "Daybreak Blue")
        XCTAssertEqual(blue.capabilities, expected)
        XCTAssertEqual(blue.contextWindow, 1_050_000)
        XCTAssertEqual(blue.maxOutputTokens, 128_000)
        XCTAssertEqual(blue.reasoningConfig?.type, .effort)
        XCTAssertEqual(blue.reasoningConfig?.defaultEffort, .medium)
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "gpt-daybreak-blue-latest", provider: .openai))

        let seeded = Set(ModelCatalog.seededModels(for: .openai).map(\.id))
        XCTAssertFalse(seeded.contains("gpt-5.6-cyber"))
        XCTAssertFalse(seeded.contains("gpt-daybreak-red-latest"))
        XCTAssertFalse(seeded.contains("gpt-daybreak-blue-latest"))

        for unknownID in [
            "gpt-5.6-cyber-custom",
            "gpt-daybreak-red-latest-custom",
            "gpt-daybreak-blue-latest-custom",
        ] {
            let unknown = ModelCatalog.modelInfo(for: unknownID, provider: .openai)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], unknownID)
            XCTAssertEqual(unknown.contextWindow, 128_000, unknownID)
            XCTAssertNil(unknown.maxOutputTokens, unknownID)
            XCTAssertNil(unknown.reasoningConfig, unknownID)
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: unknownID, provider: .openai), unknownID)
        }

        // No gateway slug was published for Daybreak; compound IDs stay unknown.
        let cloudflare = ModelCatalog.modelInfo(for: "openai/gpt-5.6-cyber", provider: .cloudflareAIGateway)
        XCTAssertEqual(cloudflare.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(cloudflare.contextWindow, 128_000)
        XCTAssertNil(cloudflare.reasoningConfig)
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "openai/gpt-5.6-cyber", provider: .cloudflareAIGateway))
    }

    func testHy4AndAugust2026HostedCopiesUseDocsVerifiedExactMetadata() {
        let expectedHy4: ModelCapability = [.streaming, .toolCalling, .reasoning, .promptCaching]

        let openRouterHy4 = ModelCatalog.modelInfo(for: "tencent/hy4-preview", provider: .openrouter)
        XCTAssertEqual(openRouterHy4.name, "Tencent: Hy4 preview")
        XCTAssertEqual(openRouterHy4.capabilities, expectedHy4)
        XCTAssertEqual(openRouterHy4.contextWindow, 1_048_576)
        XCTAssertEqual(openRouterHy4.maxOutputTokens, 64_000)
        XCTAssertEqual(openRouterHy4.reasoningConfig?.type, .effort)
        XCTAssertEqual(openRouterHy4.reasoningConfig?.defaultEffort, .high)
        XCTAssertFalse(openRouterHy4.capabilities.contains(.vision))
        XCTAssertFalse(openRouterHy4.capabilities.contains(.videoInput))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "tencent/hy4-preview", provider: .openrouter))

        let vercelHy4 = ModelCatalog.modelInfo(for: "tencent/hy4-preview", provider: .vercelAIGateway)
        XCTAssertEqual(vercelHy4.name, "Tencent Hy4 Preview")
        XCTAssertEqual(vercelHy4.capabilities, expectedHy4)
        XCTAssertEqual(vercelHy4.contextWindow, 1_024_000)
        XCTAssertEqual(vercelHy4.maxOutputTokens, 64_000)
        XCTAssertEqual(vercelHy4.reasoningConfig?.type, .effort)
        XCTAssertEqual(vercelHy4.reasoningConfig?.defaultEffort, .high)
        XCTAssertFalse(vercelHy4.capabilities.contains(.nativePDF))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "tencent/hy4-preview", provider: .vercelAIGateway))

        let flash = ModelCatalog.modelInfo(for: "qwen/qwen3.8-flash", provider: .openrouter)
        XCTAssertEqual(flash.name, "Qwen: Qwen3.8 Flash")
        XCTAssertEqual(flash.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(flash.contextWindow, 1_000_000)
        XCTAssertEqual(flash.maxOutputTokens, 131_072)
        XCTAssertEqual(flash.reasoningConfig?.type, .toggle)
        XCTAssertNil(flash.reasoningConfig?.defaultEffort)
        XCTAssertFalse(flash.capabilities.contains(.vision))
        XCTAssertFalse(flash.capabilities.contains(.videoInput))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "qwen/qwen3.8-flash", provider: .openrouter))

        let vercelFlash = ModelCatalog.modelInfo(for: "alibaba/qwen3.8-flash", provider: .vercelAIGateway)
        XCTAssertEqual(vercelFlash.name, "Qwen 3.8 Flash")
        XCTAssertEqual(vercelFlash.contextWindow, 991_000)
        XCTAssertEqual(vercelFlash.maxOutputTokens, 128_000)
        XCTAssertTrue(vercelFlash.capabilities.contains(.vision))
        XCTAssertFalse(vercelFlash.capabilities.contains(.videoInput))
        XCTAssertFalse(vercelFlash.capabilities.contains(.nativePDF))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "alibaba/qwen3.8-flash", provider: .vercelAIGateway))
        XCTAssertFalse(JinModelSupport.supportsNativePDF(providerType: .vercelAIGateway, modelID: "alibaba/qwen3.8-flash"))

        let vision = ModelCatalog.modelInfo(for: "deepseek/deepseek-v4-flash-vision-exp", provider: .openrouter)
        XCTAssertEqual(vision.name, "DeepSeek: DeepSeek V4 Flash Vision Exp")
        XCTAssertEqual(vision.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching])
        XCTAssertEqual(vision.contextWindow, 1_048_576)
        XCTAssertEqual(vision.maxOutputTokens, 384_000)
        XCTAssertEqual(vision.reasoningConfig?.type, .effort)
        XCTAssertEqual(vision.reasoningConfig?.defaultEffort, .high)
        XCTAssertFalse(vision.capabilities.contains(.videoInput))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "deepseek/deepseek-v4-flash-vision-exp", provider: .openrouter))

        let vercelVision = ModelCatalog.modelInfo(for: "deepseek/deepseek-v4-flash-vision-exp", provider: .vercelAIGateway)
        XCTAssertEqual(vercelVision.contextWindow, 1_000_000)
        XCTAssertEqual(vercelVision.maxOutputTokens, 384_000)
        XCTAssertTrue(vercelVision.capabilities.contains(.vision))
        XCTAssertFalse(vercelVision.capabilities.contains(.nativePDF))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "deepseek/deepseek-v4-flash-vision-exp", provider: .vercelAIGateway))

        for (provider, id) in [
            (ProviderType.openrouter, "tencent/hy4-preview-custom"),
            (.openrouter, "qwen/qwen3.8-flash-custom"),
            (.openrouter, "deepseek/deepseek-v4-flash-vision-exp-custom"),
            (.vercelAIGateway, "tencent/hy4-custom"),
            (.vercelAIGateway, "qwen/qwen3.8-flash"),
            (.opencodeGo, "hy4-preview-fast"),
        ] {
            let unknown = ModelCatalog.modelInfo(for: id, provider: provider)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], id)
            XCTAssertEqual(unknown.contextWindow, 128_000, id)
            XCTAssertNil(unknown.maxOutputTokens, id)
            XCTAssertNil(unknown.reasoningConfig, id)
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: id, provider: provider), id)
        }
    }

    func testXAIGrok46CatalogUsesDocsVerifiedExactMetadata() {
        let grok46 = ModelCatalog.modelInfo(for: "grok-4.6", provider: .xai)

        XCTAssertEqual(grok46.name, "Grok 4.6")
        // 500K matches grok-4.5; official release notes publish no text output limit.
        XCTAssertEqual(grok46.contextWindow, 500_000)
        XCTAssertNil(grok46.maxOutputTokens)
        XCTAssertTrue(grok46.capabilities.contains(.streaming))
        XCTAssertTrue(grok46.capabilities.contains(.toolCalling))
        XCTAssertTrue(grok46.capabilities.contains(.vision))
        XCTAssertTrue(grok46.capabilities.contains(.reasoning))
        XCTAssertTrue(grok46.capabilities.contains(.promptCaching))
        XCTAssertTrue(grok46.capabilities.contains(.nativePDF))
        XCTAssertTrue(grok46.capabilities.contains(.codeExecution))
        XCTAssertEqual(grok46.reasoningConfig?.type, .effort)
        XCTAssertEqual(grok46.reasoningConfig?.defaultEffort, .high)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "grok-4.6", provider: .xai))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "grok-4.6-custom", provider: .xai))

        let vercelGrok46 = ModelCatalog.modelInfo(for: "xai/grok-4.6", provider: .vercelAIGateway)
        XCTAssertEqual(vercelGrok46.contextWindow, 500_000)
        XCTAssertNil(vercelGrok46.maxOutputTokens)
        XCTAssertEqual(vercelGrok46.reasoningConfig?.defaultEffort, .high)

        let openRouterGrok46 = ModelCatalog.modelInfo(for: "x-ai/grok-4.6", provider: .openrouter)
        XCTAssertEqual(openRouterGrok46.contextWindow, 500_000)
        XCTAssertNil(openRouterGrok46.maxOutputTokens)
        XCTAssertEqual(openRouterGrok46.reasoningConfig?.defaultEffort, .high)
        XCTAssertFalse(openRouterGrok46.capabilities.contains(.nativePDF))

        XCTAssertEqual(ModelCatalog.seededModels(for: .xai).first?.id, "grok-4.7")
    }

    func testXAIGrok47CatalogUsesDocsVerifiedExactMetadata() {
        let grok47 = ModelCatalog.modelInfo(for: "grok-4.7", provider: .xai)

        XCTAssertEqual(grok47.name, "Grok 4.7")
        XCTAssertEqual(grok47.contextWindow, 500_000)
        XCTAssertNil(grok47.maxOutputTokens)
        XCTAssertTrue(grok47.capabilities.contains(.streaming))
        XCTAssertTrue(grok47.capabilities.contains(.toolCalling))
        XCTAssertTrue(grok47.capabilities.contains(.vision))
        XCTAssertTrue(grok47.capabilities.contains(.reasoning))
        XCTAssertTrue(grok47.capabilities.contains(.promptCaching))
        XCTAssertFalse(grok47.capabilities.contains(.nativePDF))
        XCTAssertFalse(grok47.capabilities.contains(.codeExecution))
        XCTAssertEqual(grok47.reasoningConfig?.type, .effort)
        XCTAssertEqual(grok47.reasoningConfig?.defaultEffort, .high)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "grok-4.7", provider: .xai))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "grok-4.7-fast", provider: .xai))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "grok-4.7-custom", provider: .xai))

        let vercel = ModelCatalog.modelInfo(for: "spacexai/grok-4.7", provider: .vercelAIGateway)
        XCTAssertEqual(vercel.contextWindow, 500_000)
        XCTAssertNil(vercel.maxOutputTokens)
        XCTAssertEqual(vercel.reasoningConfig?.defaultEffort, .high)
        XCTAssertFalse(vercel.capabilities.contains(.nativePDF))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "spacexai/grok-4.7", provider: .vercelAIGateway))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "xai/grok-4.7", provider: .vercelAIGateway))

        let openRouter = ModelCatalog.modelInfo(for: "x-ai/grok-4.7", provider: .openrouter)
        XCTAssertEqual(openRouter.contextWindow, 500_000)
        XCTAssertNil(openRouter.maxOutputTokens)
        XCTAssertFalse(openRouter.capabilities.contains(.nativePDF))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "x-ai/grok-4.7", provider: .openrouter))

        let router = ModelCatalog.modelInfo(for: "grok-4.7", provider: .router)
        XCTAssertEqual(router.contextWindow, 500_000)
        XCTAssertEqual(router.maxOutputTokens, 500_000)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "grok-4.7", provider: .router))

        let go = ModelCatalog.modelInfo(for: "grok-4.7", provider: .opencodeGo)
        XCTAssertEqual(go.contextWindow, 500_000)
        XCTAssertNil(go.maxOutputTokens)
        XCTAssertFalse(go.capabilities.contains(.nativePDF))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "grok-4.7", provider: .opencodeGo))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .xai, modelID: "grok-4.7"))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .opencodeGo, modelID: "grok-4.7"))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openrouter, modelID: "x-ai/grok-4.7"))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .vercelAIGateway, modelID: "spacexai/grok-4.7"))
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(for: .xai, modelID: "grok-4.7-custom"))
    }

    func testMiMoV26CatalogUsesExactProviderIDs() {
        for provider in [ProviderType.mimoTokenPlanOpenAI, ProviderType.mimoTokenPlanAnthropic] {
            let pro = ModelCatalog.modelInfo(for: "mimo-v2.6-pro", provider: provider)
            XCTAssertEqual(pro.name, "MiMo V2.6 Pro", "\(provider)")
            XCTAssertEqual(pro.contextWindow, 1_048_576, "\(provider)")
            XCTAssertEqual(pro.maxOutputTokens, 131_072, "\(provider)")
            XCTAssertTrue(pro.capabilities.contains(.vision), "\(provider)")
            XCTAssertFalse(pro.capabilities.contains(.audio), "\(provider)")
            XCTAssertFalse(pro.capabilities.contains(.videoInput), "\(provider)")
            XCTAssertEqual(pro.reasoningConfig?.type, .toggle, "\(provider)")
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "mimo-v2.6-pro", provider: provider))
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "mimo-v2.6-flash", provider: provider))
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "mimo-v2.6-pro-ultraspeed", provider: provider))
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "mimo-v2.6", provider: provider))
        }

        let goPro = ModelCatalog.modelInfo(for: "mimo-v2.6-pro", provider: .opencodeGo)
        XCTAssertEqual(goPro.contextWindow, 1_048_576)
        XCTAssertEqual(goPro.maxOutputTokens, 131_072)
        XCTAssertTrue(goPro.capabilities.contains(.vision))
        XCTAssertFalse(goPro.capabilities.contains(.videoInput))
        XCTAssertEqual(goPro.reasoningConfig?.defaultEffort, .high)
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "mimo-v2.6-pro-ultraspeed", provider: .opencodeGo))

        let openRouterFlash = ModelCatalog.modelInfo(for: "xiaomi/mimo-v2.6-flash", provider: .openrouter)
        XCTAssertEqual(openRouterFlash.contextWindow, 1_048_576)
        XCTAssertEqual(openRouterFlash.maxOutputTokens, 131_072)
        XCTAssertTrue(openRouterFlash.capabilities.contains(.vision))
        XCTAssertFalse(openRouterFlash.capabilities.contains(.videoInput))
        XCTAssertFalse(openRouterFlash.capabilities.contains(.audio))

        let vercelUltra = ModelCatalog.modelInfo(for: "xiaomi/mimo-v2.6-pro-ultraspeed", provider: .vercelAIGateway)
        XCTAssertEqual(vercelUltra.contextWindow, 1_048_576)
        XCTAssertEqual(vercelUltra.maxOutputTokens, 131_072)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "xiaomi/mimo-v2.6-pro", provider: .vercelAIGateway))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "mimo-v2.6-pro", provider: .vercelAIGateway))
    }

    func testXAIGrok45CatalogUsesDocsVerifiedExactMetadata() {
        let grok45 = ModelCatalog.modelInfo(for: "grok-4.5", provider: .xai)

        XCTAssertEqual(grok45.name, "Grok 4.5")
        // 500K is a documented REGRESSION vs grok-4.3's 1M — never mirror siblings.
        XCTAssertEqual(grok45.contextWindow, 500_000)
        // xAI publishes no max output for grok-4.5; the catalog must not invent one.
        XCTAssertNil(grok45.maxOutputTokens)
        XCTAssertTrue(grok45.capabilities.contains(.streaming))
        XCTAssertTrue(grok45.capabilities.contains(.toolCalling))
        XCTAssertTrue(grok45.capabilities.contains(.vision))
        XCTAssertTrue(grok45.capabilities.contains(.reasoning))
        XCTAssertTrue(grok45.capabilities.contains(.promptCaching))
        XCTAssertTrue(grok45.capabilities.contains(.nativePDF))
        // code_interpreter is documented for grok-4.5 in the tools overview examples.
        XCTAssertTrue(grok45.capabilities.contains(.codeExecution))
        XCTAssertEqual(grok45.reasoningConfig?.type, .effort)
        XCTAssertEqual(grok45.reasoningConfig?.defaultEffort, .high)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "grok-4.5", provider: .xai))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "grok-4.5-custom", provider: .xai))

        // Vercel AI Gateway hosts it as xai/grok-4.5 with the same verified limits.
        let vercelGrok45 = ModelCatalog.modelInfo(for: "xai/grok-4.5", provider: .vercelAIGateway)
        XCTAssertEqual(vercelGrok45.contextWindow, 500_000)
        XCTAssertNil(vercelGrok45.maxOutputTokens)
        XCTAssertEqual(vercelGrok45.reasoningConfig?.defaultEffort, .high)
    }

    func testOpenCodeGoJune2026ModelsUseRegistryVerifiedMetadata() {
        // Seed order stays load-bearing: GLM-5.3 remains the first-launch default.
        XCTAssertEqual(ModelCatalog.seededModels(for: .opencodeGo).first?.id, "glm-5.3")

        let kimiK27Code = ModelCatalog.modelInfo(for: "kimi-k2.7-code", provider: .opencodeGo)
        XCTAssertEqual(kimiK27Code.name, "Kimi K2.7 Code")
        XCTAssertEqual(kimiK27Code.contextWindow, 262_144)
        XCTAssertEqual(kimiK27Code.maxOutputTokens, 262_144)
        XCTAssertTrue(kimiK27Code.capabilities.contains(.toolCalling))
        XCTAssertTrue(kimiK27Code.capabilities.contains(.vision))
        XCTAssertTrue(kimiK27Code.capabilities.contains(.reasoning))
        // Reasoning is always-on with no effort control on the gateway (empty
        // reasoning_options) — no config means Jin never sends an unhonored effort.
        XCTAssertNil(kimiK27Code.reasoningConfig)
        // Verified live 2026-08-22: a base64 `video_url` data URL is decoded into frames.
        XCTAssertTrue(kimiK27Code.capabilities.contains(.videoInput))

        let qwen37Plus = ModelCatalog.modelInfo(for: "qwen3.7-plus", provider: .opencodeGo)
        XCTAssertEqual(qwen37Plus.name, "Qwen3.7 Plus")
        XCTAssertEqual(qwen37Plus.contextWindow, 1_000_000)
        XCTAssertEqual(qwen37Plus.maxOutputTokens, 65_536)
        XCTAssertTrue(qwen37Plus.capabilities.contains(.vision))
        // The Anthropic /messages route has no video part builder, so despite the
        // registry listing video input the capability is deliberately not claimed.
        XCTAssertFalse(qwen37Plus.capabilities.contains(.videoInput))
        XCTAssertEqual(qwen37Plus.reasoningConfig?.type, .budget)
        XCTAssertEqual(qwen37Plus.reasoningConfig?.defaultBudget, 10_000)
    }

    func testInklingAndKimiK3GatewayCatalogMetadataUsesExactProviderIDs() {
        // Together AI serves Inkling at 524,288 context on its deployment (1M is
        // model-level); max output is unpublished and stays nil (verified via
        // Together's serverless model docs, 2026-07-18).
        let togetherInkling = ModelCatalog.modelInfo(for: "thinkingmachines/Inkling", provider: .together)
        XCTAssertEqual(togetherInkling.name, "Inkling")
        XCTAssertEqual(togetherInkling.contextWindow, 524_288)
        XCTAssertNil(togetherInkling.maxOutputTokens)
        XCTAssertTrue(togetherInkling.capabilities.contains(.streaming))
        XCTAssertTrue(togetherInkling.capabilities.contains(.toolCalling))
        XCTAssertTrue(togetherInkling.capabilities.contains(.vision))
        XCTAssertTrue(togetherInkling.capabilities.contains(.audio))
        XCTAssertTrue(togetherInkling.capabilities.contains(.reasoning))
        XCTAssertTrue(togetherInkling.capabilities.contains(.promptCaching))
        XCTAssertEqual(togetherInkling.reasoningConfig?.type, .effort)
        XCTAssertEqual(togetherInkling.reasoningConfig?.defaultEffort, .high)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "thinkingmachines/Inkling", provider: .together))
        XCTAssertTrue(ModelCatalog.seededModels(for: .together).contains(where: { $0.id == "thinkingmachines/Inkling" }))

        // Vercel AI Gateway lists both models (verified via ai-gateway.vercel.sh
        // /v1/models, 2026-07-18): kimi-k3 at 1,000,000 context with always-on
        // max-only thinking, Inkling at 256,000 context/output with no audio tag.
        let vercelKimiK3 = ModelCatalog.modelInfo(for: "moonshotai/kimi-k3", provider: .vercelAIGateway)
        XCTAssertEqual(vercelKimiK3.name, "Kimi K3")
        XCTAssertEqual(vercelKimiK3.contextWindow, 1_000_000)
        XCTAssertEqual(vercelKimiK3.maxOutputTokens, 131_072)
        XCTAssertTrue(vercelKimiK3.capabilities.contains(.vision))
        XCTAssertTrue(vercelKimiK3.capabilities.contains(.reasoning))
        XCTAssertTrue(vercelKimiK3.capabilities.contains(.promptCaching))
        XCTAssertNil(vercelKimiK3.reasoningConfig)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "moonshotai/kimi-k3", provider: .vercelAIGateway))

        let vercelInkling = ModelCatalog.modelInfo(for: "thinkingmachines/inkling", provider: .vercelAIGateway)
        XCTAssertEqual(vercelInkling.name, "Inkling")
        XCTAssertEqual(vercelInkling.contextWindow, 256_000)
        XCTAssertEqual(vercelInkling.maxOutputTokens, 256_000)
        XCTAssertTrue(vercelInkling.capabilities.contains(.vision))
        XCTAssertFalse(vercelInkling.capabilities.contains(.audio))
        XCTAssertTrue(vercelInkling.capabilities.contains(.promptCaching))
        XCTAssertEqual(vercelInkling.reasoningConfig?.type, .effort)
        XCTAssertEqual(vercelInkling.reasoningConfig?.defaultEffort, .high)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "thinkingmachines/inkling", provider: .vercelAIGateway))

        // Together catalogs Inkling Small as its own exact slug (524,288, no vision).
        // Vercel does not publish `inkling-small`; that gateway ID stays unknown.
        let togetherInklingSmall = ModelCatalog.modelInfo(
            for: "thinkingmachines/Inkling-Small",
            provider: .together
        )
        XCTAssertEqual(togetherInklingSmall.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(togetherInklingSmall.contextWindow, 524_288)
        XCTAssertNil(togetherInklingSmall.reasoningConfig)

        let vercelInklingSmall = ModelCatalog.modelInfo(
            for: "thinkingmachines/inkling-small",
            provider: .vercelAIGateway
        )
        XCTAssertEqual(vercelInklingSmall.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(vercelInklingSmall.contextWindow, 128_000)
        XCTAssertNil(vercelInklingSmall.reasoningConfig)
    }

    func testOpenCodeGoKimiK3CatalogUsesExactProviderIDs() {
        // Verified against models.dev `opencode-go` and Moonshot's K3 docs (2026-07-18).
        let kimiK3 = ModelCatalog.modelInfo(for: "kimi-k3", provider: .opencodeGo)
        XCTAssertEqual(kimiK3.name, "Kimi K3")
        XCTAssertEqual(kimiK3.contextWindow, 1_048_576)
        XCTAssertEqual(kimiK3.maxOutputTokens, 131_072)
        XCTAssertTrue(kimiK3.capabilities.contains(.streaming))
        XCTAssertTrue(kimiK3.capabilities.contains(.toolCalling))
        XCTAssertTrue(kimiK3.capabilities.contains(.vision))
        XCTAssertTrue(kimiK3.capabilities.contains(.reasoning))
        // Thinking is always-on and effort accepts only "max" — no config means Jin
        // sends no reasoning shape and the endpoint applies max by default.
        XCTAssertNil(kimiK3.reasoningConfig)
        // Verified live 2026-08-22: a base64 `video_url` data URL is decoded into frames.
        XCTAssertTrue(kimiK3.capabilities.contains(.videoInput))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "kimi-k3", provider: .opencodeGo))
        XCTAssertTrue(ModelCatalog.seededModels(for: .opencodeGo).contains(where: { $0.id == "kimi-k3" }))

        // Near-miss IDs must fall back to conservative defaults.
        let unknown = ModelCatalog.modelInfo(for: "kimi-k3-custom", provider: .opencodeGo)
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testNewOpenRouterJuly2026ModelsExposeVerifiedCatalogMetadata() {
        struct Expected {
            let id: String
            let contextWindow: Int
            let maxOutputTokens: Int?
            let reasoningType: ReasoningConfigType?
            let effort: ReasoningEffort?
        }

        let cases: [Expected] = [
            Expected(id: "openai/gpt-5.6-sol", contextWindow: 1_050_000, maxOutputTokens: 128_000, reasoningType: .effort, effort: .medium),
            Expected(id: "openai/gpt-5.6-sol-pro", contextWindow: 1_050_000, maxOutputTokens: 128_000, reasoningType: .effort, effort: .medium),
            Expected(id: "openai/gpt-5.6-terra", contextWindow: 1_050_000, maxOutputTokens: 128_000, reasoningType: .effort, effort: .medium),
            Expected(id: "openai/gpt-5.6-terra-pro", contextWindow: 1_050_000, maxOutputTokens: 128_000, reasoningType: .effort, effort: .medium),
            Expected(id: "openai/gpt-5.6-luna", contextWindow: 1_050_000, maxOutputTokens: 128_000, reasoningType: .effort, effort: .medium),
            Expected(id: "openai/gpt-5.6-luna-pro", contextWindow: 1_050_000, maxOutputTokens: 128_000, reasoningType: .effort, effort: .medium),
            Expected(id: "x-ai/grok-4.6", contextWindow: 500_000, maxOutputTokens: nil, reasoningType: .effort, effort: .high),
            Expected(id: "x-ai/grok-4.5", contextWindow: 500_000, maxOutputTokens: nil, reasoningType: .effort, effort: .high),
            Expected(id: "anthropic/claude-sonnet-5", contextWindow: 1_000_000, maxOutputTokens: 128_000, reasoningType: .effort, effort: .medium),
            Expected(id: "anthropic/claude-fable-5", contextWindow: 1_000_000, maxOutputTokens: 128_000, reasoningType: .effort, effort: .medium),
            Expected(id: "anthropic/claude-fable-5.1", contextWindow: 1_000_000, maxOutputTokens: 128_000, reasoningType: .effort, effort: .medium),
            Expected(id: "tencent/hy3", contextWindow: 262_144, maxOutputTokens: nil, reasoningType: .effort, effort: ReasoningEffort.none),
            Expected(id: "tencent/hy3:free", contextWindow: 262_144, maxOutputTokens: 262_144, reasoningType: .effort, effort: ReasoningEffort.none),
            Expected(id: "poolside/laguna-xs-2.1", contextWindow: 262_144, maxOutputTokens: 32_768, reasoningType: .toggle, effort: nil),
            Expected(id: "poolside/laguna-xs-2.1:free", contextWindow: 262_144, maxOutputTokens: 32_768, reasoningType: .toggle, effort: nil),
            Expected(id: "aion-labs/aion-3.0", contextWindow: 131_072, maxOutputTokens: 32_768, reasoningType: nil, effort: nil),
            Expected(id: "google/gemini-3.1-flash-lite-image", contextWindow: 65_536, maxOutputTokens: 66_000, reasoningType: .effort, effort: .minimal),
            Expected(id: "sakana/fugu-ultra", contextWindow: 1_000_000, maxOutputTokens: 128_000, reasoningType: .effort, effort: .xhigh),
            Expected(id: "nex-agi/nex-n2-mini", contextWindow: 262_144, maxOutputTokens: 262_144, reasoningType: .toggle, effort: nil),
            Expected(id: "moonshotai/kimi-k3", contextWindow: 1_048_576, maxOutputTokens: 131_072, reasoningType: nil, effort: nil),
            Expected(id: "thinkingmachines/inkling", contextWindow: 1_048_576, maxOutputTokens: nil, reasoningType: .effort, effort: .high),
        ]

        let forbidden: ModelCapability = [.nativePDF, .codeExecution]
        for c in cases {
            let model = ModelCatalog.modelInfo(for: c.id, provider: .openrouter)
            XCTAssertEqual(model.contextWindow, c.contextWindow, c.id)
            XCTAssertEqual(model.maxOutputTokens, c.maxOutputTokens, c.id)
            XCTAssertTrue(model.capabilities.isDisjoint(with: forbidden), "\(c.id) must not claim PDF/code-exec on OpenRouter")
            XCTAssertEqual(
                model.capabilities.contains(.videoInput),
                Self.openRouterVideoInputVerifiedModelIDs.contains(c.id),
                "\(c.id) .videoInput must match the live-probe list"
            )
            XCTAssertEqual(model.reasoningConfig?.type, c.reasoningType, c.id)
            XCTAssertEqual(model.reasoningConfig?.defaultEffort, c.effort, c.id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: c.id, provider: .openrouter), c.id)
        }

        // Nano Banana 2 Lite outputs images but has no tool support on OpenRouter.
        let flashImage = ModelCatalog.modelInfo(for: "google/gemini-3.1-flash-lite-image", provider: .openrouter)
        XCTAssertTrue(flashImage.capabilities.contains(.imageGeneration))
        XCTAssertFalse(flashImage.capabilities.contains(.toolCalling))

        // Hy3 and Laguna are text-only.
        for id in ["tencent/hy3", "poolside/laguna-xs-2.1"] {
            XCTAssertFalse(ModelCatalog.modelInfo(for: id, provider: .openrouter).capabilities.contains(.vision), id)
        }

        // Kimi K3 is text+image only on OpenRouter (no audio), while Inkling is
        // text+image+audio; both expose cached-input pricing (verified 2026-07-18).
        let kimiK3 = ModelCatalog.modelInfo(for: "moonshotai/kimi-k3", provider: .openrouter)
        XCTAssertTrue(kimiK3.capabilities.contains(.vision))
        XCTAssertTrue(kimiK3.capabilities.contains(.toolCalling))
        XCTAssertTrue(kimiK3.capabilities.contains(.promptCaching))
        XCTAssertFalse(kimiK3.capabilities.contains(.audio))

        let inkling = ModelCatalog.modelInfo(for: "thinkingmachines/inkling", provider: .openrouter)
        XCTAssertTrue(inkling.capabilities.contains(.vision))
        XCTAssertTrue(inkling.capabilities.contains(.audio))
        XCTAssertTrue(inkling.capabilities.contains(.toolCalling))
        XCTAssertTrue(inkling.capabilities.contains(.promptCaching))
    }

    func testOpenRouterDots3NotePreviewExposesVerifiedCatalogMetadata() {
        // Live OpenRouter /models + /endpoints (2026-08-15): 512,000 / 512,000,
        // text+image->text, tools, toggle-only reasoning (no reasoning_effort),
        // no cache pricing. Official weights also understand audio/video; the
        // AtlasCloud OpenRouter route does not advertise those modalities.
        let id = "dots-studio/dots-3-note-preview:free"
        let forbidden: ModelCapability = [
            .audio, .videoInput, .promptCaching, .nativePDF, .codeExecution, .videoGeneration, .imageGeneration,
        ]

        let model = ModelCatalog.modelInfo(for: id, provider: .openrouter)
        XCTAssertEqual(model.name, "Dots Studio: Dots3-Note Preview (Free)")
        XCTAssertEqual(model.contextWindow, 512_000)
        XCTAssertEqual(model.maxOutputTokens, 512_000)
        XCTAssertEqual(model.reasoningConfig?.type, .toggle)
        XCTAssertNil(model.reasoningConfig?.defaultEffort)
        XCTAssertTrue(model.capabilities.contains(.streaming))
        XCTAssertTrue(model.capabilities.contains(.toolCalling))
        XCTAssertTrue(model.capabilities.contains(.vision))
        XCTAssertTrue(model.capabilities.contains(.reasoning))
        XCTAssertTrue(model.capabilities.isDisjoint(with: forbidden))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .openrouter))

        // Near-miss / dated / endpoint-less sibling slugs must stay conservative.
        for unknownID in [
            "dots-studio/dots-3-note-preview",
            "dots-studio/dots-3-note-preview-20260813",
            "dots-studio/dots-3-note-preview:free-custom",
        ] {
            let unknown = ModelCatalog.modelInfo(for: unknownID, provider: .openrouter)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], unknownID)
            XCTAssertEqual(unknown.contextWindow, 128_000, unknownID)
            XCTAssertNil(unknown.reasoningConfig, unknownID)
            XCTAssertFalse(
                ModelCatalog.isFullySupported(modelID: unknownID, provider: .openrouter),
                unknownID
            )
        }
    }

    func testOpenRouterOxAlphaCatalogUsesExactProviderID() {
        // Live OpenRouter /models + /endpoints (2026-08-22): stealth/ox-alpha,
        // 1,048,576 / 131,072, tools, mandatory reasoning max/high/low default max.
        // No cache / audio / native PDF. OpenRouter advertises `video` in
        // input_modalities, but the upstream 400s on a video_url part (live probe
        // 2026-08-22), so .videoInput must stay off — see the record's comment.
        let id = "stealth/ox-alpha"
        let model = ModelCatalog.modelInfo(for: id, provider: .openrouter)
        XCTAssertEqual(model.name, "Stealth: Ox Alpha")
        XCTAssertEqual(model.contextWindow, 1_048_576)
        XCTAssertEqual(model.maxOutputTokens, 131_072)
        XCTAssertEqual(model.reasoningConfig?.type, .effort)
        XCTAssertEqual(model.reasoningConfig?.defaultEffort, .max)
        XCTAssertTrue(model.capabilities.contains(.streaming))
        XCTAssertTrue(model.capabilities.contains(.toolCalling))
        XCTAssertTrue(model.capabilities.contains(.vision))
        XCTAssertFalse(
            model.capabilities.contains(.videoInput),
            "stealth/ox-alpha advertises video input but rejects it upstream"
        )
        XCTAssertTrue(model.capabilities.contains(.reasoning))
        XCTAssertFalse(model.capabilities.contains(.audio))
        XCTAssertFalse(model.capabilities.contains(.promptCaching))
        XCTAssertFalse(model.capabilities.contains(.nativePDF))
        XCTAssertFalse(model.capabilities.contains(.codeExecution))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .openrouter))
        XCTAssertFalse(ModelCatalog.seededModels(for: .openrouter).contains(where: { $0.id == id }))

        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: id),
            [.low, .high, .max]
        )
        XCTAssertTrue(ModelCapabilityRegistry.supportsOpenAIStyleMaxEffort(for: .openrouter, modelID: id))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openrouter, modelID: id))

        for unknownID in ["stealth/ox-alpha-free", "ox-alpha", "stealth/ox-alpha:free", "x-preview-f-free"] {
            let unknown = ModelCatalog.modelInfo(for: unknownID, provider: .openrouter)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], unknownID)
            XCTAssertEqual(unknown.contextWindow, 128_000, unknownID)
            XCTAssertNil(unknown.reasoningConfig, unknownID)
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: unknownID, provider: .openrouter), unknownID)
        }
    }

    func testOpenCodeGoOxAlphaFreeCatalogUsesExactProviderID() {
        // opencode.ai/docs/go + models.dev `opencode-go` (2026-08-22): ox-alpha-free
        // on /chat/completions, 1,000,000 / 131,072, low/high/max default max,
        // always-on. Seeded after glm-5.3. Text+image only: the modality tables list
        // video, but every video shape returns `[1210] Invalid API parameter` live
        // while an image_url in the same request answers 200.
        let id = "ox-alpha-free"
        let model = ModelCatalog.modelInfo(for: id, provider: .opencodeGo)
        XCTAssertEqual(model.name, "Ox Alpha Free")
        XCTAssertEqual(model.contextWindow, 1_000_000)
        XCTAssertEqual(model.maxOutputTokens, 131_072)
        XCTAssertEqual(model.reasoningConfig?.type, .effort)
        XCTAssertEqual(model.reasoningConfig?.defaultEffort, .max)
        XCTAssertTrue(model.capabilities.contains(.streaming))
        XCTAssertTrue(model.capabilities.contains(.toolCalling))
        XCTAssertTrue(model.capabilities.contains(.vision))
        XCTAssertFalse(
            model.capabilities.contains(.videoInput),
            "ox-alpha-free advertises video input but rejects it upstream"
        )
        XCTAssertTrue(model.capabilities.contains(.reasoning))
        XCTAssertFalse(model.capabilities.contains(.audio))
        XCTAssertFalse(model.capabilities.contains(.promptCaching))
        XCTAssertFalse(model.capabilities.contains(.nativePDF))
        XCTAssertFalse(model.capabilities.contains(.codeExecution))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .opencodeGo))

        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: id),
            [.low, .high, .max]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .opencodeGo, modelID: id))

        let seeded = ModelCatalog.seededModels(for: .opencodeGo)
        XCTAssertEqual(seeded.first?.id, "glm-5.3")
        XCTAssertTrue(seeded.contains(where: { $0.id == id }))

        for unknownID in ["ox-alpha", "stealth/ox-alpha", "x-preview-f-free", "ox-alpha-free-custom"] {
            let unknown = ModelCatalog.modelInfo(for: unknownID, provider: .opencodeGo)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], unknownID)
            XCTAssertEqual(unknown.contextWindow, 128_000, unknownID)
            XCTAssertNil(unknown.reasoningConfig, unknownID)
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: unknownID, provider: .opencodeGo), unknownID)
        }
    }

    func testGLM53FlashCatalogUsesExactProviderIDs() {
        // docs.z.ai/guides/vlm/glm-5.3-flash (2026-08-26): first native multimodal
        // GLM-5. Always-on low/high/max, 1M / 131K, image input. Video is listed in
        // modality tables but not claimed (same policy as ox-alpha).

        let zhipu = ModelCatalog.modelInfo(for: "glm-5.3-flash", provider: .zhipuCodingPlan)
        XCTAssertEqual(zhipu.name, "GLM-5.3-Flash")
        XCTAssertEqual(zhipu.contextWindow, 1_000_000)
        XCTAssertEqual(zhipu.maxOutputTokens, 131_072)
        XCTAssertEqual(zhipu.capabilities, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching])
        XCTAssertFalse(zhipu.capabilities.contains(.videoInput))
        XCTAssertEqual(zhipu.reasoningConfig?.type, .effort)
        XCTAssertEqual(zhipu.reasoningConfig?.defaultEffort, .max)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "glm-5.3-flash", provider: .zhipuCodingPlan))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .zhipuCodingPlan, modelID: "glm-5.3-flash"))

        let go = ModelCatalog.modelInfo(for: "glm-5.3-flash", provider: .opencodeGo)
        XCTAssertEqual(go.contextWindow, 1_000_000)
        XCTAssertEqual(go.maxOutputTokens, 131_072)
        XCTAssertTrue(go.capabilities.contains(.vision))
        XCTAssertFalse(go.capabilities.contains(.videoInput))
        XCTAssertFalse(go.capabilities.contains(.promptCaching))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "glm-5.3-flash", provider: .opencodeGo))
        XCTAssertEqual(ModelCatalog.seededModels(for: .opencodeGo).first?.id, "glm-5.3")
        XCTAssertTrue(ModelCatalog.seededModels(for: .opencodeGo).contains(where: { $0.id == "glm-5.3-flash" }))

        let together = ModelCatalog.modelInfo(for: "zai-org/GLM-5.3-Flash", provider: .together)
        XCTAssertEqual(together.name, "GLM-5.3-Flash")
        XCTAssertEqual(together.contextWindow, 1_000_000)
        XCTAssertEqual(together.maxOutputTokens, 131_072)
        XCTAssertTrue(together.capabilities.contains(.vision))
        XCTAssertFalse(together.capabilities.contains(.videoInput))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "zai-org/GLM-5.3-Flash", provider: .together))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .together, modelID: "zai-org/GLM-5.3-Flash"))

        let deepinfra = ModelCatalog.modelInfo(for: "zai-org/GLM-5.3-Flash", provider: .deepinfra)
        XCTAssertEqual(deepinfra.contextWindow, 1_048_576)
        XCTAssertEqual(deepinfra.maxOutputTokens, 131_072)
        XCTAssertTrue(deepinfra.capabilities.contains(.promptCaching))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "zai-org/GLM-5.3-Flash", provider: .deepinfra))

        let openrouter = ModelCatalog.modelInfo(for: "z-ai/glm-5.3-flash", provider: .openrouter)
        XCTAssertEqual(openrouter.contextWindow, 1_310_720)
        XCTAssertEqual(openrouter.maxOutputTokens, 131_072)
        XCTAssertTrue(openrouter.capabilities.contains(.vision))
        XCTAssertFalse(openrouter.capabilities.contains(.videoInput))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "z-ai/glm-5.3-flash", provider: .openrouter))

        let baseten = ModelCatalog.modelInfo(for: "zai-org/GLM-5.3-Flash", provider: .baseten)
        XCTAssertEqual(baseten.contextWindow, 1_048_576)
        XCTAssertEqual(baseten.maxOutputTokens, 131_072)
        XCTAssertTrue(baseten.capabilities.contains(.vision))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "zai-org/GLM-5.3-Flash", provider: .baseten))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .baseten, modelID: "zai-org/GLM-5.3-Flash"))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .baseten, modelID: "zai-org/GLM-5.3-Flash"),
            [.low, .high, .max]
        )

        let vercel = ModelCatalog.modelInfo(for: "zai/glm-5.3-flash", provider: .vercelAIGateway)
        XCTAssertEqual(vercel.contextWindow, 1_000_000)
        XCTAssertTrue(vercel.capabilities.contains(.vision))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "zai/glm-5.3-flash", provider: .vercelAIGateway))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .vercelAIGateway, modelID: "zai/glm-5.3-flash"))

        let fireworks = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/glm-5p3-flash",
            provider: .fireworks
        )
        XCTAssertEqual(fireworks.contextWindow, 1_040_000)
        XCTAssertEqual(fireworks.maxOutputTokens, 131_072)
        XCTAssertEqual(
            fireworks.capabilities,
            [.streaming, .toolCalling, .vision, .reasoning, .promptCaching]
        )
        XCTAssertFalse(fireworks.capabilities.contains(.videoInput))
        XCTAssertTrue(ModelCatalog.isFullySupported(
            modelID: "accounts/fireworks/models/glm-5p3-flash",
            provider: .fireworks
        ))
        XCTAssertTrue(ModelCatalog.isFullySupported(
            modelID: "fireworks/glm-5p3-flash",
            provider: .fireworks
        ))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(
            for: .fireworks,
            modelID: "accounts/fireworks/models/glm-5p3-flash"
        ))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .fireworks,
                modelID: "accounts/fireworks/models/glm-5p3-flash"
            ),
            [.low, .high, .max]
        )

        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "zai-org/GLM-5.3-Fast", provider: .baseten))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "zai-org/GLM-5.3-Fast-custom", provider: .baseten))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "zai-org/GLM-5.3-Flash-custom", provider: .together))
        XCTAssertFalse(ModelCatalog.isFullySupported(
            modelID: "accounts/fireworks/models/glm-5p3-flash-custom",
            provider: .fireworks
        ))
    }

    // MARK: - September 13–20 2026 census additions

    /// GLM-5.3-FlashX (released 2026-09-18) is cataloged under the provider's own
    /// namespace on both gateways — `z-ai/` on OpenRouter, `zai/` on Vercel.
    /// Vision is claimed; `.videoInput` is NOT — the OpenRouter modality table
    /// advertises video but gateway/upstream probing is the bar.
    func testGLM53FlashXCatalogUsesExactNamespacedIDs() {
        for provider in [ProviderType.openrouter, .vercelAIGateway] {
            let id = provider == .openrouter ? "z-ai/glm-5.3-flashx" : "zai/glm-5.3-flashx"
            let model = ModelCatalog.modelInfo(for: id, provider: provider)
            XCTAssertEqual(model.contextWindow, 1_048_576, "\(provider)/\(id)")
            XCTAssertEqual(model.maxOutputTokens, 131_072, "\(provider)/\(id)")
            XCTAssertTrue(model.capabilities.isSuperset(of: [.streaming, .toolCalling, .vision, .reasoning]), id)
            XCTAssertFalse(model.capabilities.contains(.videoInput), "\(id) must not claim video without a live probe")
            XCTAssertEqual(model.reasoningConfig?.type, .effort, id)
            XCTAssertEqual(model.reasoningConfig?.defaultEffort, .max, id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: provider), id)
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: provider, modelID: id),
                [.low, .high, .max],
                id
            )
            // GLM-5.3 thinking is always-on — no `none` in the band, so the
            // resolver must refuse to offer a disable control (Codex review:
            // turning reasoning off would emit effort `none`, which is rejected).
            XCTAssertFalse(
                ModelSettingsResolver.defaultReasoningCanDisable(for: provider, modelID: id),
                id
            )
        }

        // Namespace must not bleed across gateways.
        for (provider, wrongID) in [(ProviderType.openrouter, "zai/glm-5.3-flashx"),
                                    (ProviderType.vercelAIGateway, "z-ai/glm-5.3-flashx"),
                                    (ProviderType.zhipuCodingPlan, "glm-5.3-flashx")] {
            let unknown = ModelCatalog.modelInfo(for: wrongID, provider: provider)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], "\(provider)/\(wrongID)")
            XCTAssertEqual(unknown.contextWindow, 128_000, "\(provider)/\(wrongID)")
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: wrongID, provider: provider), "\(provider)/\(wrongID)")
        }
    }

    /// Other in-window OpenRouter additions: Unbiased Pareto (no reasoning) and
    /// PrismML Ternary Bonsai 2 27B (effort, default high).
    func testOpenRouterSeptember2026CatalogUsesExactIDs() {
        let pareto = ModelCatalog.modelInfo(for: "unbiased/pareto", provider: .openrouter)
        XCTAssertEqual(pareto.contextWindow, 262_144)
        XCTAssertEqual(pareto.maxOutputTokens, 131_072)
        XCTAssertTrue(pareto.capabilities.isSuperset(of: [.streaming, .toolCalling, .vision]))
        XCTAssertNil(pareto.reasoningConfig)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "unbiased/pareto", provider: .openrouter))

        let bonsai = ModelCatalog.modelInfo(for: "prism-ml/ternary-bonsai-2-27b", provider: .openrouter)
        XCTAssertEqual(bonsai.contextWindow, 262_144)
        XCTAssertEqual(bonsai.maxOutputTokens, 32_768)
        XCTAssertEqual(bonsai.reasoningConfig?.type, .effort)
        XCTAssertEqual(bonsai.reasoningConfig?.defaultEffort, .high)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "prism-ml/ternary-bonsai-2-27b", provider: .openrouter))

        for id in ["unbiased/pareto-2", "prism-ml/ternary-bonsai-3-27b", "typesafe/jev"] {
            let unknown = ModelCatalog.modelInfo(for: id, provider: .openrouter)
            XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling], id)
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: id, provider: .openrouter), id)
        }
    }

    /// Ramp Router additions: callable IDs from docs.router.com/supported-models
    /// (fetched 2026-09-20) — `claude-` prefix for the Fable label, the
    /// `accounts/fireworks/` path for GLM-5.3-Flash, and the verbatim
    /// Hugging Face-style Baseten-backend IDs, each with its published effort band.
    func testRouterSeptember2026CatalogUsesExactIDsAndBands() {
        let fable51 = ModelCatalog.modelInfo(for: "claude-fable-5-1", provider: .router)
        XCTAssertEqual(fable51.contextWindow, 1_000_000)
        XCTAssertEqual(fable51.maxOutputTokens, 128_000)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .router, modelID: "claude-fable-5-1"),
            [.minimal, .low, .medium, .high, .xhigh, .max]
        )
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "claude-fable-5-1", provider: .router))

        let astra = ModelCatalog.modelInfo(for: "gpt-6-astra", provider: .router)
        XCTAssertEqual(astra.contextWindow, 1_050_000)
        XCTAssertEqual(astra.maxOutputTokens, 128_000)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .router, modelID: "gpt-6-astra"),
            [.low, .medium, .high, .xhigh, .max]
        )
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "gpt-6-astra", provider: .router))
        XCTAssertTrue(ModelCapabilityRegistry.supportsOpenAIStyleMaxEffort(for: .router, modelID: "gpt-6-astra"))

        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .router,
                modelID: "accounts/fireworks/models/glm-5p3-flash"
            ),
            [.minimal, .low, .medium, .high, .xhigh, .max]
        )

        // The 30B-A3B Lightning variant publishes no reasoning support on Router.
        let lightning = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/nemotron-lightning-3p5-30b-a3b",
            provider: .router
        )
        XCTAssertEqual(lightning.contextWindow, 262_144)
        XCTAssertNil(lightning.reasoningConfig)

        // Baseten-backend verbatim IDs and their published bands.
        let basetenBands: [(String, [ReasoningEffort])] = [
            ("deepseek-ai/DeepSeek-V4.1-Flash", [.high]),
            ("deepseek-ai/DeepSeek-V4-Flash-0731", [.high]),
            ("deepseek-ai/DeepSeek-V4-Pro-0813", [.high]),
            ("deepseek-ai/DeepSeek-V4-Pro", [.medium, .high]),
            ("zai-org/GLM-5.3-Flash", [.high, .max]),
            ("zai-org/GLM-5.2", [.high, .xhigh, .max]),
            ("zai-org/GLM-5.2-Fast", [.high, .xhigh, .max]),
            ("moonshotai/Kimi-K3", [.minimal, .low, .medium, .high, .max]),
            ("moonshotai/Kimi-K2.7-Code", [.medium, .high]),
            ("moonshotai/Kimi-K2.6", [.none, .medium, .high]),
            ("nvidia/NVIDIA-Nemotron-3-Ultra-550B-A55B", [.none, .medium, .high]),
            ("thinkingmachines/inkling", [.high]),
            ("thinkingmachines/inkling-small", [.high]),
            ("openai/gpt-oss-120b", [.minimal, .low, .medium, .high]),
        ]
        for (id, band) in basetenBands {
            let model = ModelCatalog.modelInfo(for: id, provider: .router)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .router), id)
            XCTAssertEqual(model.reasoningConfig?.type, .effort, id)
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: .router, modelID: id),
                band,
                id
            )
        }

        let glm47 = ModelCatalog.modelInfo(for: "zai-org/GLM-4.7", provider: .router)
        XCTAssertEqual(glm47.contextWindow, 200_000)
        XCTAssertNil(glm47.reasoningConfig)

        // Display-label near-misses must not resolve.
        for id in ["fable-5-1", "glm-5p3-flash", "kimi-k3", "DeepSeek-V4.1-Flash"] {
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: id, provider: .router), id)
        }
    }

    /// Cloudflare AI Gateway additions: third-party catalog rows and Workers AI
    /// `@cf/` IDs (developers.cloudflare.com/ai-gateway/models, 2026-09-20).
    func testCloudflareSeptember2026CatalogUsesExactIDs() {
        let union = ModelCatalog.modelInfo(for: "stealth/union-alpha", provider: .cloudflareAIGateway)
        XCTAssertEqual(union.contextWindow, 262_144)
        XCTAssertEqual(union.maxOutputTokens, 131_072)
        XCTAssertTrue(union.capabilities.isSuperset(of: [.streaming, .toolCalling, .vision]))
        XCTAssertNil(union.reasoningConfig)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "stealth/union-alpha", provider: .cloudflareAIGateway))
        // The same upstream model is already cataloged on OpenCode Go — the
        // Cloudflare copy is a distinct provider ID.
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "union-alpha", provider: .cloudflareAIGateway))

        let workers = ModelCatalog.modelInfo(for: "@cf/zai-org/glm-5.3", provider: .cloudflareAIGateway)
        XCTAssertEqual(workers.contextWindow, 1_048_576)
        XCTAssertTrue(workers.capabilities.contains(.reasoning))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "@cf/zai-org/glm-5.3", provider: .cloudflareAIGateway))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "@cf/zai-org/glm-5.4", provider: .cloudflareAIGateway))
    }

    /// Gateway copies of the census batch on Groq, SambaNova, Fireworks,
    /// DeepInfra, Modal and Databricks.
    func testSeptember2026HostedCopiesUseExactIDs() {
        // Groq preview: MiniMax M2.7 (196,608 / 131,072, reasoning toggle).
        let groq = ModelCatalog.modelInfo(for: "minimaxai/minimax-m2.7", provider: .groq)
        XCTAssertEqual(groq.contextWindow, 196_608)
        XCTAssertEqual(groq.maxOutputTokens, 131_072)
        XCTAssertEqual(groq.reasoningConfig?.type, .toggle)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "minimaxai/minimax-m2.7", provider: .groq))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "minimaxai/minimax-m3", provider: .groq))

        // SambaNova preview: Gemma 4 31B IT (128k, text+image; video unclaimed).
        let sambanova = ModelCatalog.modelInfo(for: "gemma-4-31B-it", provider: .sambanova)
        XCTAssertEqual(sambanova.contextWindow, 131_072)
        XCTAssertTrue(sambanova.capabilities.contains(.vision))
        XCTAssertFalse(sambanova.capabilities.contains(.videoInput))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "gemma-4-31B-it", provider: .sambanova))

        // Fireworks serverless: V4-Flash-Vision-Exp + Nemotron Lightning 30B-A3B.
        let visionExp = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/deepseek-v4-flash-vision-exp",
            provider: .fireworks
        )
        XCTAssertEqual(visionExp.contextWindow, 1_040_000)
        XCTAssertTrue(visionExp.capabilities.isSuperset(of: [.vision, .reasoning, .promptCaching]))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .fireworks,
                modelID: "accounts/fireworks/models/deepseek-v4-flash-vision-exp"
            ),
            [.low, .high, .max]
        )
        let lightning = ModelCatalog.modelInfo(
            for: "accounts/fireworks/models/nemotron-lightning-3p5-30b-a3b",
            provider: .fireworks
        )
        XCTAssertEqual(lightning.contextWindow, 262_144)
        XCTAssertEqual(lightning.reasoningConfig?.type, .toggle)
        // On-demand-only base models resolve in the catalog but are not fully supported.
        XCTAssertFalse(ModelCatalog.isFullySupported(
            modelID: "accounts/fireworks/models/kimi-pluto-v1",
            provider: .fireworks
        ))
        XCTAssertFalse(ModelCatalog.isFullySupported(
            modelID: "accounts/fireworks/models/ling-3-flash-fin",
            provider: .fireworks
        ))

        // DeepInfra serverless trio.
        for (id, ctx) in [("nvidia/NVIDIA-Nemotron-3-Ultra-550B-A55B", 262_144),
                          ("google/gemma-4-26B-A4B-it", 262_144),
                          ("XiaomiMiMo/MiMo-V2.5-Pro", 1_048_576)] {
            let model = ModelCatalog.modelInfo(for: id, provider: .deepinfra)
            XCTAssertEqual(model.contextWindow, ctx, id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .deepinfra), id)
        }
        XCTAssertFalse(ModelCatalog.isFullySupported(
            modelID: "nvidia/NVIDIA-Nemotron-3-Ultra-550B-A55B-Custom",
            provider: .deepinfra
        ))

        // Modal shared endpoints.
        let modalFlash = ModelCatalog.modelInfo(for: "deepseek-ai/DeepSeek-V4.1-Flash", provider: .modal)
        XCTAssertEqual(modalFlash.contextWindow, 1_048_576)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(
                for: .modal,
                modelID: "deepseek-ai/DeepSeek-V4.1-Flash"
            ),
            [.none, .low, .high, .max]
        )
        // `max` must reach the wire as "max", not be remapped to an unsupported
        // `xhigh` (Codex review on PR #485).
        XCTAssertTrue(ModelCapabilityRegistry.supportsOpenAIStyleMaxEffort(
            for: .modal,
            modelID: "deepseek-ai/DeepSeek-V4.1-Flash"
        ))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "openai/gpt-oss-120b", provider: .modal))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "google/gemma-4-31b-it", provider: .modal))

        // Databricks pay-per-token endpoints (supported-models page, 2026-09-15).
        for id in ["databricks-gpt-6-astra", "databricks-gpt-5-5", "databricks-kimi-k3",
                   "databricks-inkling", "databricks-glm-5-2", "databricks-deepseek-v4-pro-0813",
                   "databricks-claude-sonnet-4", "databricks-gemini-3-6-flash"] {
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .databricks), id)
        }
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "databricks-gpt-7", provider: .databricks))
    }

    /// Census additions for 2026-09-23…27: OpenRouter late-September slugs,
    /// Vercel fast variants, DeepInfra/Fireworks/Together/OpenCode Go/Router/
    /// Databricks additions, and the catalog-only TTS / image / ASR surfaces.
    func testSeptember2026Week4CatalogUsesExactIDsAndDeclaredBands() {
        // OpenRouter — exact slugs with models.dev-verified bands.
        let prime = ModelCatalog.modelInfo(for: "z-ai/glm-5.3-prime", provider: .openrouter)
        XCTAssertEqual(prime.contextWindow, 1_000_000)
        XCTAssertEqual(prime.reasoningConfig?.supportedEfforts, [.low, .high, .max])
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "z-ai/glm-5.3-prime", provider: .openrouter))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: "z-ai/glm-5.3-prime"),
            [.low, .high, .max]
        )

        let qwenPrime = ModelCatalog.modelInfo(for: "qwen/qwen3.8-max-prime", provider: .openrouter)
        XCTAssertEqual(qwenPrime.contextWindow, 1_000_000)
        XCTAssertEqual(qwenPrime.reasoningConfig?.supportedEfforts,
                       [.minimal, .low, .medium, .high, .xhigh])
        // Modality table advertises video — not claimed without a live probe.
        XCTAssertFalse(qwenPrime.capabilities.contains(.videoInput))

        let bunny = ModelCatalog.modelInfo(for: "stealth/space-bunny-alpha", provider: .openrouter)
        XCTAssertEqual(bunny.contextWindow, 1_000_000)
        XCTAssertEqual(bunny.maxOutputTokens, 524_288)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: "stealth/space-bunny-alpha"),
            [.low, .medium, .high, .xhigh, .max]
        )
        XCTAssertFalse(bunny.capabilities.contains(.videoInput))

        for id in ["aion-labs/aion-3.5", "aion-labs/aion-3.5-mini"] {
            let m = ModelCatalog.modelInfo(for: id, provider: .openrouter)
            XCTAssertEqual(m.contextWindow, 262_144, id)
            XCTAssertEqual(m.reasoningConfig?.supportedEfforts, [.low, .high, .max], id)
            XCTAssertFalse(m.capabilities.contains(.vision), id)
        }

        let solar = ModelCatalog.modelInfo(for: "upstage/solar-mini4", provider: .openrouter)
        XCTAssertEqual(solar.contextWindow, 524_288)
        XCTAssertEqual(solar.reasoningConfig?.supportedEfforts,
                       [.none, .minimal, .low, .medium, .high, .xhigh, .max])

        let emberOR = ModelCatalog.modelInfo(for: "fireworks/ember-1", provider: .openrouter)
        XCTAssertEqual(emberOR.contextWindow, 1_048_576)
        XCTAssertEqual(emberOR.maxOutputTokens, 943_718)
        XCTAssertEqual(emberOR.reasoningConfig?.supportedEfforts, [.low, .high, .max])

        let jev = ModelCatalog.modelInfo(for: "typesafe/jev-router", provider: .openrouter)
        XCTAssertEqual(jev.contextWindow, 1_000_000)
        XCTAssertNil(jev.reasoningConfig)
        XCTAssertFalse(jev.capabilities.contains(.toolCalling))

        let perceptron = ModelCatalog.modelInfo(for: "perceptron/perceptron-mk1.5", provider: .openrouter)
        XCTAssertEqual(perceptron.contextWindow, 36_864)
        XCTAssertEqual(perceptron.reasoningConfig?.supportedEfforts,
                       [.none, .minimal, .low, .medium, .high])

        // Near-misses must not resolve.
        for id in ["z-ai/glm-5.3-prime-2", "stealth/space-bunny", "aion-labs/aion-3.5-pro",
                   "upstage/solar-mini5", "fireworks/ember-2", "typesafe/jev"] {
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: id, provider: .openrouter), id)
        }

        // Vercel AI Gateway — fast variants and the catalog-only media rows.
        let opus55Fast = ModelCatalog.modelInfo(for: "anthropic/claude-opus-5.5-fast", provider: .vercelAIGateway)
        XCTAssertEqual(opus55Fast.contextWindow, 1_000_000)
        XCTAssertEqual(opus55Fast.reasoningConfig?.defaultEffort, .medium)
        XCTAssertEqual(opus55Fast.reasoningConfig?.supportedEfforts,
                       [.low, .medium, .high, .xhigh, .max])
        for id in ["openai/gpt-6-sol-fast", "openai/gpt-6-luna-fast"] {
            let m = ModelCatalog.modelInfo(for: id, provider: .vercelAIGateway)
            XCTAssertEqual(m.contextWindow, 1_050_000, id)
            XCTAssertEqual(m.reasoningConfig?.supportedEfforts,
                           [.none, .low, .medium, .high, .xhigh, .max], id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .vercelAIGateway), id)
        }
        let alibabaPrime = ModelCatalog.modelInfo(for: "alibaba/qwen3.8-max-prime", provider: .vercelAIGateway)
        XCTAssertEqual(alibabaPrime.contextWindow, 1_000_000)
        XCTAssertEqual(alibabaPrime.reasoningConfig?.supportedEfforts, [.none, .low, .medium, .high])
        let step5 = ModelCatalog.modelInfo(for: "stepfun/step-5-preview", provider: .vercelAIGateway)
        XCTAssertEqual(step5.contextWindow, 1_000_000)
        XCTAssertNil(step5.reasoningConfig)
        // No chat adapter surface for these on Vercel — catalog-only.
        for id in ["recraft/recraft-v4.1-flash", "google/gemini-3.8-flash-tts",
                   "google/gemini-3.8-flash-lite-tts"] {
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: id, provider: .vercelAIGateway), id)
        }

        // DeepInfra — Anthropic hosted copy + Tencent Hy4 preview.
        let diOpus = ModelCatalog.modelInfo(for: "anthropic/claude-opus-5-5", provider: .deepinfra)
        XCTAssertEqual(diOpus.contextWindow, 1_000_000)
        XCTAssertTrue(diOpus.capabilities.isSuperset(of: [.streaming, .toolCalling, .vision, .reasoning]))
        let diHy4 = ModelCatalog.modelInfo(for: "tencent/Hy4-preview", provider: .deepinfra)
        XCTAssertEqual(diHy4.contextWindow, 1_048_576)
        XCTAssertEqual(diHy4.reasoningConfig?.supportedEfforts, [.high])
        XCTAssertFalse(ModelCatalog.isFullySupported(
            modelID: "nvidia/Nemotron-3-Diarization", provider: .deepinfra))

        // Fireworks — Ember-1 serverless; Glimmer serverless; Pro RL on-demand only.
        let ember = ModelCatalog.modelInfo(for: "accounts/fireworks/models/ember-1", provider: .fireworks)
        XCTAssertEqual(ember.contextWindow, 1_048_576)
        XCTAssertEqual(ember.reasoningConfig?.supportedEfforts, [.low, .medium, .high, .max])
        XCTAssertTrue(ModelCatalog.isFullySupported(
            modelID: "accounts/fireworks/models/ember-1", provider: .fireworks))
        XCTAssertTrue(ModelCatalog.isFullySupported(
            modelID: "accounts/fireworks/models/muse-glimmer-30b", provider: .fireworks))
        XCTAssertFalse(ModelCatalog.isFullySupported(
            modelID: "accounts/fireworks/models/mimo-v2p6-pro-rl", provider: .fireworks))

        // Together — Tev1 experimental + Glimmer; serverless removals are
        // catalog-only now (dedicated endpoints only since 2026-09-15).
        let tev = ModelCatalog.modelInfo(for: "together/Tev1-4B-experimental", provider: .together)
        XCTAssertEqual(tev.contextWindow, 32_768)
        XCTAssertFalse(tev.capabilities.contains(.toolCalling))
        XCTAssertTrue(ModelCatalog.isFullySupported(
            modelID: "meta-models/Muse-Glimmer-30B", provider: .together))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "openai/gpt-oss-20b", provider: .together))
        XCTAssertFalse(ModelCatalog.isFullySupported(
            modelID: "thinkingmachines/Inkling-Small", provider: .together))
        // DeepInfra's own copy of gpt-oss-20b is unaffected by Together's removal.
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "openai/gpt-oss-20b", provider: .deepinfra))

        // OpenCode Go — GPT-6 Luna routes to /responses; the new free IDs stay
        // on /chat/completions (absent from every endpoint-routing set).
        XCTAssertTrue(OpenCodeGoAdapter.openAIResponsesModelIDs.contains("gpt-6-luna"))
        for id in ["space-bunny-free", "longcat-2.5-preview-free", "deepseek-flash"] {
            XCTAssertFalse(OpenCodeGoAdapter.anthropicMessagesModelIDs.contains(id), id)
            XCTAssertFalse(OpenCodeGoAdapter.openAIResponsesModelIDs.contains(id), id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .opencodeGo), id)
        }
        let goLuna = ModelCatalog.modelInfo(for: "gpt-6-luna", provider: .opencodeGo)
        XCTAssertEqual(goLuna.contextWindow, 1_050_000)
        let goBunny = ModelCatalog.modelInfo(for: "space-bunny-free", provider: .opencodeGo)
        XCTAssertEqual(goBunny.maxOutputTokens, 524_288)
        XCTAssertEqual(goBunny.reasoningConfig?.supportedEfforts,
                       [.low, .medium, .high, .xhigh, .max])
        let goLongcat = ModelCatalog.modelInfo(for: "longcat-2.5-preview-free", provider: .opencodeGo)
        XCTAssertEqual(goLongcat.contextWindow, 1_000_000)
        XCTAssertNil(goLongcat.reasoningConfig)
        // deepseek-flash inherits the Go high/max DeepSeek band via the registry set.
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "deepseek-flash"),
            [.high, .max]
        )

        // Ramp Router — opus-5-5 (minimal..max) and GPT-6 Sol/Luna (none..max).
        let routerOpus = ModelCatalog.modelInfo(for: "claude-opus-5-5", provider: .router)
        XCTAssertEqual(routerOpus.contextWindow, 1_000_000)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .router, modelID: "claude-opus-5-5"),
            [.minimal, .low, .medium, .high, .xhigh, .max]
        )
        for id in ["gpt-6-sol", "gpt-6-luna"] {
            let m = ModelCatalog.modelInfo(for: id, provider: .router)
            XCTAssertEqual(m.contextWindow, 1_050_000, id)
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: .router, modelID: id),
                [.none, .low, .medium, .high, .xhigh, .max],
                id
            )
            XCTAssertTrue(ModelCapabilityRegistry.supportsOpenAIStyleMaxEffort(for: .router, modelID: id), id)
        }

        // Databricks — Opus 5.5 is fully supported on chat/completions; the
        // Gemini image endpoints are catalog-only (no image-output path).
        let dbOpus = ModelCatalog.modelInfo(for: "databricks-claude-opus-5-5", provider: .databricks)
        XCTAssertEqual(dbOpus.contextWindow, 1_000_000)
        XCTAssertEqual(dbOpus.reasoningConfig?.supportedEfforts, [.low, .medium, .high, .xhigh, .max])
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "databricks-claude-opus-5-5", provider: .databricks))
        for id in ["databricks-gemini-3-1-flash-image", "databricks-gemini-3-pro-image"] {
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: id, provider: .databricks), id)
        }

        // Gemini — the 3.8 Flash TTS pair is catalog-only (no TTS surface).
        for id in ["gemini-3.8-flash-tts", "gemini-3.8-flash-lite-tts"] {
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: id, provider: .gemini), id)
            XCTAssertNotNil(ModelCatalog.entry(for: id, provider: .gemini), id)
        }
    }

    /// Census additions for 2026-09-27…29: Claude Sonnet 5.5 and its hosted copies, the
    /// Cloudflare copies of the Sep 22 launches, Vercel additions, MiniMax M3.1 Flash
    /// Preview, and the catalog-only Databricks row.
    func testSeptember2026Week5CatalogUsesExactIDsAndDeclaredBands() {
        let fullLadder: [ReasoningEffort] = [.low, .medium, .high, .xhigh, .max]

        // OpenRouter — Sonnet 5.5 uses the DOTTED slug, is mandatory-reasoning, low…max.
        let orSonnet = ModelCatalog.modelInfo(for: "anthropic/claude-sonnet-5.5", provider: .openrouter)
        XCTAssertEqual(orSonnet.contextWindow, 1_000_000)
        XCTAssertEqual(orSonnet.maxOutputTokens, 128_000)
        XCTAssertEqual(orSonnet.reasoningConfig?.defaultEffort, .high)
        XCTAssertEqual(orSonnet.reasoningConfig?.supportedEfforts, fullLadder)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: "anthropic/claude-sonnet-5.5"),
            fullLadder
        )
        XCTAssertTrue(
            ModelCapabilityRegistry.supportsOpenAIStyleMaxEffort(for: .openrouter, modelID: "anthropic/claude-sonnet-5.5")
        )
        for id in ["anthropic/claude-sonnet-5.5", "anthropic/claude-sonnet-5.5:batch"] {
            XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openrouter, modelID: id), id)
        }
        // The OpenRouter adapter drops video input and text-falls-back PDFs — never claimed here.
        for forbidden: ModelCapability in [.nativePDF, .videoInput, .codeExecution] {
            XCTAssertFalse(orSonnet.capabilities.contains(forbidden), "\(forbidden)")
        }
        // The sync slug lists `temperature`; the `:batch` twin publishes no sampling params.
        XCTAssertFalse(openRouterOmitsSamplingParameters(modelID: "anthropic/claude-sonnet-5.5"))
        XCTAssertTrue(openRouterOmitsSamplingParameters(modelID: "anthropic/claude-sonnet-5.5:batch"))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "anthropic/claude-sonnet-5.5", provider: .openrouter))
        // `:batch` is catalog-only until sync callability is verified.
        XCTAssertNotNil(ModelCatalog.entry(for: "anthropic/claude-sonnet-5.5:batch", provider: .openrouter))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "anthropic/claude-sonnet-5.5:batch", provider: .openrouter))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "anthropic/claude-sonnet-5-5", provider: .openrouter))

        // OpenRouter media — the image-output rows ride the existing image-generation path.
        let recraft = ModelCatalog.modelInfo(for: "recraft/recraft-v4.1-flash", provider: .openrouter)
        XCTAssertEqual(recraft.contextWindow, 65_536)
        XCTAssertEqual(recraft.capabilities, [.imageGeneration])
        let layer = ModelCatalog.modelInfo(for: "inclusionai/ming-image-0.1-design-layer", provider: .openrouter)
        XCTAssertEqual(layer.capabilities, [.vision, .imageGeneration])
        XCTAssertEqual(ModelSettingsResolver.inferModelType(capabilities: recraft.capabilities, modelID: recraft.id), .image)
        XCTAssertEqual(ModelSettingsResolver.inferModelType(capabilities: layer.capabilities, modelID: layer.id), .image)

        // Vercel AI Gateway — Sonnet 5.5 and the three new language models.
        let vSonnet = ModelCatalog.modelInfo(for: "anthropic/claude-sonnet-5.5", provider: .vercelAIGateway)
        XCTAssertEqual(vSonnet.contextWindow, 1_000_000)
        XCTAssertEqual(vSonnet.maxOutputTokens, 128_000)
        XCTAssertEqual(vSonnet.reasoningConfig?.defaultEffort, .high)
        XCTAssertEqual(vSonnet.reasoningConfig?.supportedEfforts, fullLadder)
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .vercelAIGateway, modelID: "anthropic/claude-sonnet-5.5"))

        let vEmber = ModelCatalog.modelInfo(for: "fireworks/ember-1", provider: .vercelAIGateway)
        XCTAssertEqual(vEmber.contextWindow, 1_048_576)
        XCTAssertEqual(vEmber.maxOutputTokens, 1_048_576)
        // Vercel's own band (toggle + low/medium/high) — narrower than OpenRouter's low/high/max.
        XCTAssertEqual(vEmber.reasoningConfig?.supportedEfforts, [.low, .medium, .high])
        XCTAssertTrue(vEmber.capabilities.isSuperset(of: [.toolCalling, .vision, .reasoning]))
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(for: .vercelAIGateway, modelID: "fireworks/ember-1"))

        let pixel = ModelCatalog.modelInfo(for: "stealth/pixel-canary", provider: .vercelAIGateway)
        XCTAssertEqual(pixel.contextWindow, 262_144)
        XCTAssertEqual(pixel.maxOutputTokens, 131_072)
        XCTAssertEqual(pixel.reasoningConfig?.supportedEfforts, [.none, .low, .medium, .xhigh])
        XCTAssertTrue(pixel.capabilities.contains(.vision))
        // The gateway lists no tool parameters for this model.
        XCTAssertFalse(pixel.capabilities.contains(.toolCalling))

        let longcat = ModelCatalog.modelInfo(for: "meituan/longcat-2.5-preview", provider: .vercelAIGateway)
        XCTAssertEqual(longcat.contextWindow, 1_048_576)
        XCTAssertEqual(longcat.maxOutputTokens, 131_072)
        XCTAssertEqual(longcat.reasoningConfig?.type, .toggle)
        XCTAssertTrue(longcat.capabilities.isSuperset(of: [.toolCalling, .vision, .reasoning]))
        for id in ["fireworks/ember-2", "stealth/pixel-canary-2", "meituan/longcat-2.5-custom", "anthropic/claude-sonnet-5-5"] {
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: id, provider: .vercelAIGateway), id)
        }

        // Cloudflare AI Gateway — the Sep 22 launches' exact compound IDs.
        let cfOpus = ModelCatalog.modelInfo(for: "anthropic/claude-opus-5.5", provider: .cloudflareAIGateway)
        XCTAssertEqual(cfOpus.contextWindow, 1_000_000)
        XCTAssertEqual(cfOpus.maxOutputTokens, 128_000)
        XCTAssertEqual(cfOpus.reasoningConfig?.defaultEffort, .medium)
        XCTAssertEqual(cfOpus.reasoningConfig?.supportedEfforts, fullLadder)
        XCTAssertFalse(cfOpus.capabilities.contains(.nativePDF))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .cloudflareAIGateway, modelID: "anthropic/claude-opus-5.5"))
        for id in ["openai/gpt-6-sol", "openai/gpt-6-luna"] {
            let m = ModelCatalog.modelInfo(for: id, provider: .cloudflareAIGateway)
            XCTAssertEqual(m.contextWindow, 1_050_000, id)
            XCTAssertEqual(m.maxOutputTokens, 128_000, id)
            XCTAssertEqual(m.reasoningConfig?.supportedEfforts, [.none, .low, .medium, .high, .xhigh, .max], id)
            XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(for: .cloudflareAIGateway, modelID: id), id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .cloudflareAIGateway), id)
        }
        let cfGrok = ModelCatalog.modelInfo(for: "xai/grok-4.7", provider: .cloudflareAIGateway)
        XCTAssertEqual(cfGrok.contextWindow, 500_000)
        XCTAssertNil(cfGrok.maxOutputTokens)
        XCTAssertEqual(cfGrok.reasoningConfig?.supportedEfforts, [.low, .medium, .high, .xhigh])
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .cloudflareAIGateway, modelID: "xai/grok-4.7"))
        // Older Claude rows on this gateway keep their previous toggleable default.
        XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(for: .cloudflareAIGateway, modelID: "anthropic/claude-opus-5"))

        // Ramp Router — callable ID inferred from the docs label, so unseeded; band = sonnet-5's.
        let routerSonnet = ModelCatalog.modelInfo(for: "claude-sonnet-5-5", provider: .router)
        XCTAssertEqual(routerSonnet.contextWindow, 1_000_000)
        XCTAssertEqual(routerSonnet.maxOutputTokens, 128_000)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .router, modelID: "claude-sonnet-5-5"),
            [.none, .minimal, .low, .medium, .high, .xhigh, .max]
        )
        XCTAssertFalse(ModelCatalog.seededModels(for: .router).contains(where: { $0.id == "claude-sonnet-5-5" }))
        // The callable ID is inferred from a display-only label — no ✦ until a keyed /v1/models confirms it.
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "claude-sonnet-5-5", provider: .router))

        // Databricks — endpoint named in the docs, specs undocumented: conservative and catalog-only.
        let dbx = ModelCatalog.modelInfo(for: "databricks-claude-sonnet-5-5", provider: .databricks)
        XCTAssertEqual(dbx.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(dbx.contextWindow, 128_000)
        XCTAssertNil(dbx.reasoningConfig)
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "databricks-claude-sonnet-5-5", provider: .databricks))
        XCTAssertFalse(ModelCatalog.seededModels(for: .databricks).contains(where: { $0.id == "databricks-claude-sonnet-5-5" }))

        // MiniMax Token Plan — M3.1 Flash Preview always thinks and is Token-Plan-only.
        let m31 = ModelCatalog.modelInfo(for: "MiniMax-M3.1-Flash-Preview", provider: .minimaxCodingPlan)
        XCTAssertEqual(m31.name, "MiniMax M3.1 Flash Preview")
        XCTAssertEqual(m31.contextWindow, 1_000_000)
        XCTAssertEqual(m31.maxOutputTokens, 524_288)
        XCTAssertEqual(m31.capabilities, [.streaming, .toolCalling, .vision, .reasoning])
        XCTAssertFalse(m31.capabilities.contains(.videoInput))
        XCTAssertEqual(m31.reasoningConfig?.type, .effort)
        XCTAssertEqual(m31.reasoningConfig?.defaultEffort, .max)
        XCTAssertEqual(m31.reasoningConfig?.supportedEfforts, fullLadder)
        for providerType in [ProviderType.minimaxCodingPlan, .minimax] {
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: providerType, modelID: "MiniMax-M3.1-Flash-Preview"),
                fullLadder,
                "\(providerType)"
            )
            XCTAssertFalse(
                ModelSettingsResolver.defaultReasoningCanDisable(for: providerType, modelID: "MiniMax-M3.1-Flash-Preview"),
                "\(providerType)"
            )
            // M3 keeps its toggle.
            XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(for: providerType, modelID: "MiniMax-M3"), "\(providerType)")
        }
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "MiniMax-M3.1-Flash-Preview", provider: .minimaxCodingPlan))
        XCTAssertNil(ModelCatalog.entry(for: "MiniMax-M3.1-Flash-Preview", provider: .minimax))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "MiniMax-M3.1-Flash", provider: .minimaxCodingPlan))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "MiniMax-M3.1-Flash", provider: .minimax))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "MiniMax-M3.1", provider: .minimaxCodingPlan))
        let tokenPlanSeeded = ModelCatalog.seededModels(for: .minimaxCodingPlan).map(\.id)
        XCTAssertEqual(tokenPlanSeeded.first, "MiniMax-M3")
        XCTAssertTrue(tokenPlanSeeded.contains("MiniMax-M3.1-Flash"))
        XCTAssertTrue(tokenPlanSeeded.contains("MiniMax-M3.1-Flash-Preview"))
    }

    func testOctober2026Week1CatalogUsesExactIDsAndDeclaredBands() {
        let solBand: [ReasoningEffort] = [.low, .medium, .high, .xhigh, .max]

        // OpenAI — GPT-6.1 Sol (developers.openai.com model page, released 2026-09-29).
        let openAISol = ModelCatalog.modelInfo(for: "gpt-6.1-sol", provider: .openai)
        XCTAssertEqual(openAISol.name, "GPT-6.1 Sol")
        XCTAssertEqual(openAISol.contextWindow, 1_050_000)
        XCTAssertEqual(openAISol.maxOutputTokens, 128_000)
        XCTAssertEqual(
            openAISol.capabilities,
            [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution]
        )
        XCTAssertEqual(openAISol.reasoningConfig?.type, .effort)
        XCTAssertEqual(openAISol.reasoningConfig?.defaultEffort, .medium)
        XCTAssertEqual(openAISol.reasoningConfig?.supportedEfforts, solBand)
        // The band has no `none`/`minimal` — reasoning is always-on upstream.
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openai, modelID: "gpt-6.1-sol"))
        XCTAssertTrue(ModelCapabilityRegistry.supportsOpenAIStyleMaxEffort(for: .openai, modelID: "gpt-6.1-sol"))
        XCTAssertTrue(ModelCapabilityRegistry.supportsOpenAIStyleVerbosity(for: .openai, modelID: "gpt-6.1-sol"))
        XCTAssertTrue(ModelCapabilityRegistry.supportsCodeExecution(for: .openai, modelID: "gpt-6.1-sol"))
        // Same Responses sampling restriction as the GPT-6 family.
        XCTAssertFalse(
            supportsOpenAIResponsesSamplingParameters(modelID: "gpt-6.1-sol", reasoningEnabled: true, providerType: .openai)
        )
        XCTAssertFalse(
            supportsOpenAIResponsesSamplingParameters(modelID: "gpt-6.1-sol", reasoningEnabled: false, providerType: .openai)
        )
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "gpt-6.1-sol", provider: .openai))
        XCTAssertTrue(ModelCatalog.seededModels(for: .openai).contains(where: { $0.id == "gpt-6.1-sol" }))
        // openaiWebSocket mirrors the OpenAI record (it has .streaming, so compatible).
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "gpt-6.1-sol", provider: .openaiWebSocket))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openaiWebSocket, modelID: "gpt-6.1-sol"))
        // The sibling ID remains distinct — no prefix collapse.
        XCTAssertNil(ModelCatalog.entry(for: "gpt-6.1-sol-pro", provider: .openai))

        // OpenRouter — the five in-window adds (live /models created 2026-09-29…10-02).
        let orSol = ModelCatalog.modelInfo(for: "openai/gpt-6.1-sol", provider: .openrouter)
        XCTAssertEqual(orSol.contextWindow, 1_050_000)
        XCTAssertEqual(orSol.maxOutputTokens, 128_000)
        XCTAssertEqual(orSol.reasoningConfig?.supportedEfforts, solBand)
        XCTAssertTrue(orSol.capabilities.contains(.vision))
        XCTAssertFalse(orSol.capabilities.contains(.videoInput))
        for id in ["openai/gpt-6.1-sol", "openai/gpt-6.1-sol-pro", "unbiased/pareto-26.10-preview"] {
            let m = ModelCatalog.modelInfo(for: id, provider: .openrouter)
            XCTAssertEqual(m.reasoningConfig?.supportedEfforts, solBand, id)
            XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openrouter, modelID: id), id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .openrouter), id)
            XCTAssertTrue(openRouterOmitsSamplingParameters(modelID: id), id)
        }
        let orPareto = ModelCatalog.modelInfo(for: "unbiased/pareto-26.10-preview", provider: .openrouter)
        XCTAssertEqual(orPareto.contextWindow, 1_048_576)
        XCTAssertEqual(orPareto.maxOutputTokens, 131_072)
        XCTAssertTrue(orPareto.capabilities.contains(.vision))
        let orApodex = ModelCatalog.modelInfo(for: "apodex/apodex-1.1-mini:free", provider: .openrouter)
        XCTAssertEqual(orApodex.contextWindow, 262_144)
        XCTAssertEqual(orApodex.maxOutputTokens, 235_929)
        XCTAssertEqual(orApodex.capabilities, [.streaming, .toolCalling, .reasoning])
        XCTAssertEqual(orApodex.reasoningConfig?.type, .toggle)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "apodex/apodex-1.1-mini:free", provider: .openrouter))
        // The paid slug has no endpoint — no record.
        XCTAssertNil(ModelCatalog.entry(for: "apodex/apodex-1.1-mini", provider: .openrouter))
        let orLing = ModelCatalog.modelInfo(for: "inclusionai/ling-3.1-flash", provider: .openrouter)
        XCTAssertEqual(orLing.contextWindow, 262_144)
        XCTAssertEqual(orLing.maxOutputTokens, 32_768)
        XCTAssertEqual(orLing.reasoningConfig?.type, .toggle)
        XCTAssertFalse(orLing.capabilities.contains(.vision))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "inclusionai/ling-3.1-flash", provider: .openrouter))

        // Vercel AI Gateway — GPT-6.1 Sol + Ling 3.1 Flash are live; the SpaceX
        // video model is catalog-only (no Vercel video send path).
        let vSol = ModelCatalog.modelInfo(for: "openai/gpt-6.1-sol", provider: .vercelAIGateway)
        XCTAssertEqual(vSol.contextWindow, 1_050_000)
        XCTAssertEqual(vSol.maxOutputTokens, 128_000)
        XCTAssertEqual(vSol.reasoningConfig?.supportedEfforts, solBand)
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .vercelAIGateway, modelID: "openai/gpt-6.1-sol"))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "openai/gpt-6.1-sol", provider: .vercelAIGateway))
        let vLing = ModelCatalog.modelInfo(for: "inclusionai/ling-3.1-flash", provider: .vercelAIGateway)
        XCTAssertEqual(vLing.contextWindow, 262_144)
        XCTAssertEqual(vLing.maxOutputTokens, 32_768)
        XCTAssertEqual(vLing.reasoningConfig?.type, .toggle)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "inclusionai/ling-3.1-flash", provider: .vercelAIGateway))
        let vVideo = ModelCatalog.modelInfo(for: "spacexai/grok-imagine-video-1.5-lite", provider: .vercelAIGateway)
        XCTAssertEqual(vVideo.capabilities, [.videoGeneration])
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "spacexai/grok-imagine-video-1.5-lite", provider: .vercelAIGateway))
        // The xAI (unprefixed) ID is not a Vercel record.
        XCTAssertNil(ModelCatalog.entry(for: "grok-imagine-video-1.5-lite", provider: .vercelAIGateway))

        // xAI — Grok Imagine Video 1.5 Lite: image-required until a live t2v probe.
        let xVideo = ModelCatalog.modelInfo(for: "grok-imagine-video-1.5-lite", provider: .xai)
        XCTAssertEqual(xVideo.capabilities, [.videoGeneration])
        XCTAssertNil(xVideo.reasoningConfig)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "grok-imagine-video-1.5-lite", provider: .xai))
        XCTAssertTrue(ModelCatalog.seededModels(for: .xai).contains(where: { $0.id == "grok-imagine-video-1.5-lite" }))
        XCTAssertTrue(XAIModelSupport.isVideoGenerationModelID("grok-imagine-video-1.5-lite"))
        XCTAssertTrue(XAIModelSupport.requiresImageInputForVideoGeneration("grok-imagine-video-1.5-lite"))
        XCTAssertFalse(XAIModelSupport.supportsTextToVideo("grok-imagine-video-1.5-lite"))
        XCTAssertEqual(
            XAIModelSupport.availableVideoModes(for: "grok-imagine-video-1.5-lite"),
            [.auto, .imageToVideo]
        )
        XCTAssertFalse(XAIModelSupport.isVideoGenerationModelID("grok-imagine-video-1.5-pro"))

        // Mistral — Z.ai GLM 5.3 (GA 2026-09-28): third-party hosted, reasoning
        // always-on upstream; no effort menu until Mistral documents the field.
        let mistralGLM = ModelCatalog.modelInfo(for: "zai-glm-5-3", provider: .mistral)
        XCTAssertEqual(mistralGLM.name, "Z.ai GLM 5.3")
        XCTAssertEqual(mistralGLM.contextWindow, 1_000_000)
        XCTAssertEqual(mistralGLM.maxOutputTokens, 128_000)
        XCTAssertEqual(mistralGLM.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertNil(mistralGLM.reasoningConfig)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "zai-glm-5-3", provider: .mistral))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "zai-glm-5-2", provider: .mistral))
        // The Zhipu Coding Plan ID is a different provider — no cross-lookup.
        XCTAssertNil(ModelCatalog.entry(for: "glm-5.3", provider: .mistral))

        // Databricks — catalog-only until a Responses path exists (docs updated 2026-10-02).
        let dbxSol = ModelCatalog.modelInfo(for: "databricks-gpt-6-1-sol", provider: .databricks)
        XCTAssertEqual(dbxSol.contextWindow, 1_050_000)
        XCTAssertEqual(dbxSol.maxOutputTokens, 128_000)
        XCTAssertEqual(dbxSol.reasoningConfig?.supportedEfforts, solBand)
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .databricks, modelID: "databricks-gpt-6-1-sol"))
        XCTAssertFalse(ModelCatalog.isFullySupported(modelID: "databricks-gpt-6-1-sol", provider: .databricks))
        XCTAssertFalse(ModelCatalog.seededModels(for: .databricks).contains(where: { $0.id == "databricks-gpt-6-1-sol" }))

        // Blocked-adapter findings carry no catalog records.
        XCTAssertNil(ModelCatalog.entry(for: "@cf/cloudflare/clef", provider: .cloudflareAIGateway))
        XCTAssertNil(ModelCatalog.entry(for: "@cf/cloudflare/clef-flash", provider: .cloudflareAIGateway))
        XCTAssertNil(ModelCatalog.entry(for: "firerouter/opus", provider: .fireworks))
        XCTAssertNil(ModelCatalog.entry(for: "openai/gpt-6.1-sol", provider: .perplexity))
    }

    /// Census additions for 2026-09-30…10-07: Gemini Nano Banana 2.1 (Gemini API,
    /// Vertex, OpenRouter, Vercel), Mistral Large 4 (Mistral, OpenRouter, Vercel),
    /// OpenRouter image/video rows, Cloudflare + DeepInfra hosted Sonnet 5.5,
    /// OpenCode Go's `space-bunny` rename, and the Vercel blocked-adapter rows.
    func testOctober2026Week2CatalogUsesExactIDsAndDeclaredBands() {
        let fullLadder: [ReasoningEffort] = [.low, .medium, .high, .xhigh, .max]

        // Gemini API — Nano Banana 2.1 (GA 2026-10-06): 131,072 / 32,768,
        // image generation, effort minimal/medium/high default medium, no 512px.
        let nano = ModelCatalog.modelInfo(for: "gemini-nano-banana-2.1", provider: .gemini)
        XCTAssertEqual(nano.name, "Gemini Nano Banana 2.1")
        XCTAssertEqual(nano.contextWindow, 131_072)
        XCTAssertEqual(nano.maxOutputTokens, 32_768)
        XCTAssertEqual(
            nano.capabilities,
            [.streaming, .vision, .reasoning, .nativePDF, .imageGeneration]
        )
        XCTAssertEqual(nano.reasoningConfig?.defaultEffort, .medium)
        XCTAssertEqual(nano.reasoningConfig?.supportedEfforts, [.minimal, .medium, .high])
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "gemini-nano-banana-2.1", provider: .gemini))
        XCTAssertTrue(ModelCatalog.seededModels(for: .gemini).contains(where: { $0.id == "gemini-nano-banana-2.1" }))
        XCTAssertTrue(GeminiModelConstants.isImageGenerationModel("gemini-nano-banana-2.1"))
        XCTAssertTrue(GeminiModelConstants.isFlashImageGenerationModel("gemini-nano-banana-2.1"))
        XCTAssertFalse(GeminiRequestSupport.supportsImageSize("gemini-nano-banana-2.1", imageSize: .size512px))
        XCTAssertTrue(GeminiRequestSupport.supportsImageSize("gemini-nano-banana-2.1", imageSize: .size2K))
        // The 512px-capable flash sibling is unaffected.
        XCTAssertTrue(GeminiRequestSupport.supportsImageSize("gemini-3.1-flash-image", imageSize: .size512px))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .gemini, modelID: "gemini-nano-banana-2.1"),
            [.minimal, .medium, .high]
        )
        XCTAssertEqual(
            ChatModelCapabilitySupport.supportedCurrentModelImageSizes(lowerModelID: "gemini-nano-banana-2.1"),
            [.size1K, .size2K, .size4K]
        )
        XCTAssertEqual(
            ChatModelCapabilitySupport.supportedCurrentModelImageAspectRatios(lowerModelID: "gemini-nano-banana-2.1"),
            ImageAspectRatio.nanoBanana2SupportedCases
        )
        XCTAssertTrue(ChatModelCapabilitySupport.supportsCurrentModelImageSizeControl(lowerModelID: "gemini-nano-banana-2.1"))

        // Vertex — same ID, same envelope.
        let vNano = ModelCatalog.modelInfo(for: "gemini-nano-banana-2.1", provider: .vertexai)
        XCTAssertEqual(vNano.contextWindow, 131_072)
        XCTAssertEqual(vNano.maxOutputTokens, 32_768)
        XCTAssertEqual(vNano.reasoningConfig?.supportedEfforts, [.minimal, .medium, .high])
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "gemini-nano-banana-2.1", provider: .vertexai))
        XCTAssertTrue(ModelCatalog.seededModels(for: .vertexai).contains(where: { $0.id == "gemini-nano-banana-2.1" }))

        // Mistral — Large 4 seeded (public preview 2026-10-06), 1M context,
        // always-on reasoning_effort low|medium|high.
        let large4 = ModelCatalog.modelInfo(for: "mistral-large-4", provider: .mistral)
        XCTAssertEqual(large4.contextWindow, 1_000_000)
        XCTAssertEqual(large4.capabilities, [.streaming, .toolCalling, .vision, .reasoning])
        XCTAssertEqual(large4.reasoningConfig?.supportedEfforts, [.low, .medium, .high])
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "mistral-large-4", provider: .mistral))
        XCTAssertTrue(ModelCatalog.seededModels(for: .mistral).contains(where: { $0.id == "mistral-large-4" }))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "mistral-large-4-0", provider: .mistral))
        XCTAssertFalse(ModelCatalog.seededModels(for: .mistral).contains(where: { $0.id == "mistral-large-4-0" }))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .mistral, modelID: "mistral-large-4"),
            [.low, .medium, .high]
        )

        // OpenRouter — seven in-window rows (created 2026-09-30…10-06).
        let orNano = ModelCatalog.modelInfo(for: "google/gemini-nano-banana-2.1", provider: .openrouter)
        XCTAssertEqual(orNano.contextWindow, 65_536)
        XCTAssertEqual(orNano.maxOutputTokens, 58_982)
        // OR publishes a narrower band than upstream — minimal|high, no medium.
        XCTAssertEqual(orNano.reasoningConfig?.supportedEfforts, [.minimal, .high])
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: "google/gemini-nano-banana-2.1"),
            [.minimal, .high]
        )
        XCTAssertTrue(orNano.capabilities.contains(.imageGeneration))
        let orLarge = ModelCatalog.modelInfo(for: "mistralai/mistral-large-4-0", provider: .openrouter)
        XCTAssertEqual(orLarge.contextWindow, 524_288)
        XCTAssertEqual(orLarge.maxOutputTokens, 262_144)
        XCTAssertEqual(orLarge.reasoningConfig?.supportedEfforts, [.none, .high])
        XCTAssertTrue(orLarge.capabilities.isSuperset(of: [.toolCalling, .vision, .reasoning]))
        for id in ["tencent/hy-image-v3.5-preview", "bytedance-seed/seedream-5-0-flash",
                   "black-forest-labs/flux-3-image"] {
            let m = ModelCatalog.modelInfo(for: id, provider: .openrouter)
            XCTAssertEqual(m.capabilities, [.vision, .imageGeneration], id)
            XCTAssertNil(m.reasoningConfig, id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .openrouter), id)
            XCTAssertEqual(ModelSettingsResolver.inferModelType(capabilities: m.capabilities, modelID: id), .image, id)
        }
        for id in ["x-ai/grok-imagine-video-1.5-lite", "heygen/heygen-video-1"] {
            let m = ModelCatalog.modelInfo(for: id, provider: .openrouter)
            XCTAssertEqual(m.capabilities, [.videoGeneration], id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .openrouter), id)
        }
        XCTAssertEqual(
            OpenRouterVideoModelSupport.supportedDurations(for: "x-ai/grok-imagine-video-1.5-lite"),
            Array(1...15)
        )
        XCTAssertEqual(
            OpenRouterVideoModelSupport.supportedResolutions(for: "x-ai/grok-imagine-video-1.5-lite"),
            [.res480p, .res720p, .res1080p]
        )
        XCTAssertEqual(
            OpenRouterVideoModelSupport.supportedDurations(for: "heygen/heygen-video-1"),
            Array(5...15)
        )
        XCTAssertEqual(
            OpenRouterVideoModelSupport.supportedResolutions(for: "heygen/heygen-video-1"),
            [.res480p, .res768p, .res2K]
        )
        // Neither video model claims audio/watermark or the Seedance passthrough slug.
        for id in ["x-ai/grok-imagine-video-1.5-lite", "heygen/heygen-video-1"] {
            XCTAssertFalse(OpenRouterVideoModelSupport.supportsAudio(for: id), id)
            XCTAssertFalse(OpenRouterVideoModelSupport.supportsWatermark(for: id), id)
            XCTAssertNil(OpenRouterVideoModelSupport.providerPassthroughSlug(for: id), id)
        }

        // Cloudflare AI Gateway — dotted Sonnet 5.5 slug, always-on thinking upstream.
        let cfSonnet = ModelCatalog.modelInfo(for: "anthropic/claude-sonnet-5.5", provider: .cloudflareAIGateway)
        XCTAssertEqual(cfSonnet.contextWindow, 1_000_000)
        XCTAssertEqual(cfSonnet.maxOutputTokens, 128_000)
        XCTAssertEqual(cfSonnet.reasoningConfig?.supportedEfforts, fullLadder)
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "anthropic/claude-sonnet-5.5", provider: .cloudflareAIGateway))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .cloudflareAIGateway, modelID: "anthropic/claude-sonnet-5.5"))
        XCTAssertNil(ModelCatalog.entry(for: "anthropic/claude-sonnet-5-5", provider: .cloudflareAIGateway))

        // Vercel AI Gateway — Mistral Large 4 + NB2.1 fully supported; the media/
        // embedding/rerank/evaluation rows are catalog-only (blocked-adapter).
        let vLarge = ModelCatalog.modelInfo(for: "mistral/mistral-large-4", provider: .vercelAIGateway)
        XCTAssertEqual(vLarge.contextWindow, 524_288)
        XCTAssertEqual(vLarge.maxOutputTokens, 262_144)
        XCTAssertEqual(vLarge.reasoningConfig?.supportedEfforts, [.none, .low, .medium, .high])
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "mistral/mistral-large-4", provider: .vercelAIGateway))
        let verNano = ModelCatalog.modelInfo(for: "google/gemini-nano-banana-2.1", provider: .vercelAIGateway)
        XCTAssertEqual(verNano.contextWindow, 131_072)
        XCTAssertEqual(verNano.maxOutputTokens, 32_768)
        XCTAssertEqual(verNano.reasoningConfig?.supportedEfforts, [.minimal, .medium, .high])
        XCTAssertTrue(verNano.capabilities.contains(.imageGeneration))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "google/gemini-nano-banana-2.1", provider: .vercelAIGateway))
        for id in ["bfl/flux-3-image", "topaz/wonder-3.5", "topaz/proteus",
                   "topaz/starlight-precise-2.6", "cohere/embed-v5.0-fast",
                   "cohere/embed-v5.0-pro", "voyage/rerank-3", "voyage/rerank-3-lite",
                   "convaiinnovations/laya", "convaiinnovations/laya-free",
                   "openai/gpt-6-luna-decisions", "microsoft/mai-transcribe-2-streaming",
                   "microsoft/mai-voice-2.1", "microsoft/mai-voice-2.1-flash"] {
            XCTAssertNotNil(ModelCatalog.entry(for: id, provider: .vercelAIGateway), id)
            XCTAssertFalse(ModelCatalog.isFullySupported(modelID: id, provider: .vercelAIGateway), id)
        }

        // DeepInfra — hyphenated Sonnet 5.5 hosted copy (listed 2026-09-30).
        let diSonnet = ModelCatalog.modelInfo(for: "anthropic/claude-sonnet-5-5", provider: .deepinfra)
        XCTAssertEqual(diSonnet.contextWindow, 1_000_000)
        XCTAssertEqual(diSonnet.maxOutputTokens, 128_000)
        XCTAssertTrue(diSonnet.capabilities.isSuperset(of: [.streaming, .toolCalling, .vision, .reasoning]))
        XCTAssertTrue(ModelCatalog.isFullySupported(modelID: "anthropic/claude-sonnet-5-5", provider: .deepinfra))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .deepinfra, modelID: "anthropic/claude-sonnet-5-5"))
        XCTAssertNil(ModelCatalog.entry(for: "anthropic/claude-sonnet-5.5", provider: .deepinfra))

        // OpenCode Go — `space-bunny` is the renamed live ID; `-free` stays
        // cataloged for persisted chats. Neither routes to Anthropic/Responses.
        for id in ["space-bunny", "space-bunny-free"] {
            let m = ModelCatalog.modelInfo(for: id, provider: .opencodeGo)
            XCTAssertEqual(m.contextWindow, 1_048_576, id)
            XCTAssertEqual(m.maxOutputTokens, 524_288, id)
            XCTAssertEqual(m.reasoningConfig?.supportedEfforts, fullLadder, id)
            XCTAssertTrue(ModelCatalog.isFullySupported(modelID: id, provider: .opencodeGo), id)
            XCTAssertFalse(OpenCodeGoAdapter.anthropicMessagesModelIDs.contains(id), id)
            XCTAssertFalse(OpenCodeGoAdapter.openAIResponsesModelIDs.contains(id), id)
        }

        // Blocked-adapter findings carry no catalog records on their providers.
        XCTAssertNil(ModelCatalog.entry(for: "grok-voice-transcribe-2.0", provider: .xai))
        XCTAssertNil(ModelCatalog.entry(for: "gpt-6-luna-decisions", provider: .openai))
        XCTAssertNil(ModelCatalog.entry(for: "rerank-v5-pro", provider: .cohere))
        XCTAssertNil(ModelCatalog.entry(for: "rerank-v5-fast", provider: .cohere))
        XCTAssertNil(ModelCatalog.entry(for: "databricks-openjev-qwen35-4b", provider: .databricks))
        XCTAssertNil(ModelCatalog.entry(for: "databricks-typesafeai-jev-1-14-0", provider: .databricks))
    }
}
