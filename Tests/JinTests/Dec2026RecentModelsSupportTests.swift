import XCTest
@testable import Jin

final class Dec2026RecentModelsSupportTests: XCTestCase {

    // MARK: - Gemini Nano Banana 3 (Gemini, Vertex AI, OpenRouter, Vercel)

    func testGeminiAndVertexNanoBanana3CatalogAndCapabilities() throws {
        for provider in [ProviderType.gemini, ProviderType.vertexai] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: "gemini-nano-banana-3", provider: provider), "\(provider)")
            XCTAssertEqual(entry.contextWindow, 131_072)
            XCTAssertEqual(entry.maxOutputTokens, 65_536)
            XCTAssertTrue(entry.capabilities.contains(.streaming))
            XCTAssertTrue(entry.capabilities.contains(.vision))
            XCTAssertTrue(entry.capabilities.contains(.reasoning))
            XCTAssertTrue(entry.capabilities.contains(.nativePDF))
            XCTAssertTrue(entry.capabilities.contains(.imageGeneration))
            XCTAssertFalse(entry.capabilities.contains(.toolCalling))
            XCTAssertEqual(entry.reasoningConfig?.type, .effort)
            XCTAssertEqual(entry.reasoningConfig?.defaultEffort, .medium)
            XCTAssertEqual(entry.reasoningConfig?.supportedEfforts, [.minimal, .medium, .high])
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: provider, modelID: "gemini-nano-banana-3"),
                [.minimal, .medium, .high]
            )
            XCTAssertTrue(ModelCapabilityRegistry.supportsWebSearch(for: provider, modelID: "gemini-nano-banana-3"))
        }

        // Sampling & seed parameters are rejected by Nano Banana 3 (HTTP 400).
        XCTAssertFalse(GeminiModelConstants.supportsCustomSamplingParameters("gemini-nano-banana-3"))
        XCTAssertFalse(GeminiModelConstants.supportsImageSeed("gemini-nano-banana-3"))

        // 8K output supported ONLY on Nano Banana 3; 512px not supported.
        XCTAssertTrue(GeminiRequestSupport.supportsImageSize("gemini-nano-banana-3", imageSize: .size1K))
        XCTAssertTrue(GeminiRequestSupport.supportsImageSize("gemini-nano-banana-3", imageSize: .size2K))
        XCTAssertTrue(GeminiRequestSupport.supportsImageSize("gemini-nano-banana-3", imageSize: .size4K))
        XCTAssertTrue(GeminiRequestSupport.supportsImageSize("gemini-nano-banana-3", imageSize: .size8K))
        XCTAssertFalse(GeminiRequestSupport.supportsImageSize("gemini-nano-banana-3", imageSize: .size512px))
        XCTAssertFalse(GeminiRequestSupport.supportsImageSize("gemini-nano-banana-2.1", imageSize: .size8K))
        XCTAssertFalse(GeminiRequestSupport.supportsImageSize("gemini-3.1-flash-image-preview", imageSize: .size8K))

        let vertexSupport = VertexAIModelSupport()
        XCTAssertTrue(vertexSupport.supportsImageSize("gemini-nano-banana-3", imageSize: .size8K))
        XCTAssertFalse(vertexSupport.supportsImageSize("gemini-nano-banana-3", imageSize: .size512px))
        XCTAssertFalse(vertexSupport.supportsImageSize("gemini-nano-banana-2.1", imageSize: .size8K))

        XCTAssertTrue(ChatModelCapabilitySupport.supportsCurrentModelImageSizeControl(lowerModelID: "gemini-nano-banana-3"))
        XCTAssertEqual(
            ChatModelCapabilitySupport.supportedCurrentModelImageSizes(lowerModelID: "gemini-nano-banana-3"),
            [.size1K, .size2K, .size4K, .size8K]
        )
        XCTAssertEqual(
            ChatModelCapabilitySupport.supportedCurrentModelImageAspectRatios(lowerModelID: "gemini-nano-banana-3"),
            ImageAspectRatio.nanoBanana2SupportedCases
        )
        XCTAssertTrue(ChatView.geminiImageGenerationModelIDs.contains("gemini-nano-banana-3"))

        // Verify Gemini generationConfig omits temperature/topP/seed/maxOutputTokens and passes 8K imageSize.
        var controls = GenerationControls(
            temperature: 0.7,
            maxTokens: 4096,
            topP: 0.9,
            reasoning: ReasoningControls(enabled: true, effort: .high)
        )
        controls.imageGeneration = ImageGenerationControls(
            responseMode: .textAndImage,
            aspectRatio: .ratio16x9,
            imageSize: .size8K,
            seed: 42
        )
        let config = GeminiRequestSupport.generationConfig(controls: controls, modelID: "gemini-nano-banana-3")
        XCTAssertNil(config["temperature"])
        XCTAssertNil(config["topP"])
        XCTAssertNil(config["seed"])
        XCTAssertNil(config["maxOutputTokens"])
        let imageConfig = try XCTUnwrap(config["imageConfig"] as? [String: Any])
        XCTAssertEqual(imageConfig["imageSize"] as? String, "8K")
        XCTAssertEqual(imageConfig["aspectRatio"] as? String, "16:9")

        // Verify Nano Banana 2.1 also omits maxOutputTokens, while standard Gemini models keep it.
        XCTAssertFalse(GeminiModelConstants.supportsMaxOutputTokens("gemini-nano-banana-3"))
        XCTAssertFalse(GeminiModelConstants.supportsMaxOutputTokens("google/gemini-nano-banana-3"))
        XCTAssertFalse(GeminiModelConstants.supportsMaxOutputTokens("gemini-nano-banana-2.1"))
        XCTAssertTrue(GeminiModelConstants.supportsMaxOutputTokens("gemini-3.8-flash"))
        let flashConfig = GeminiRequestSupport.generationConfig(controls: controls, modelID: "gemini-3.8-flash")
        XCTAssertEqual(flashConfig["maxOutputTokens"] as? Int, 4096)

        // Verify OpenAI-compatible gateway (Vercel) also omits max_tokens for Nano Banana 3.
        XCTAssertNil(
            OpenAICompatibleRequestSupport.resolvedMaxTokens(
                requested: 4096,
                providerType: .vercelAIGateway,
                modelID: "google/gemini-nano-banana-3"
            )
        )
    }

    func testNanoBanana3OnGateways() throws {
        let orEntry = try XCTUnwrap(ModelCatalog.entry(for: "google/gemini-nano-banana-3", provider: .openrouter))
        XCTAssertEqual(orEntry.contextWindow, 131_072)
        XCTAssertEqual(orEntry.maxOutputTokens, 65_536)
        XCTAssertTrue(orEntry.capabilities.contains(.imageGeneration))
        XCTAssertEqual(orEntry.reasoningConfig?.supportedEfforts, [.minimal, .medium, .high])

        let vcEntry = try XCTUnwrap(ModelCatalog.entry(for: "google/gemini-nano-banana-3", provider: .vercelAIGateway))
        XCTAssertEqual(vcEntry.contextWindow, 131_072)
        XCTAssertEqual(vcEntry.maxOutputTokens, 65_536)
        XCTAssertTrue(vcEntry.capabilities.contains(.imageGeneration))
        XCTAssertEqual(vcEntry.reasoningConfig?.supportedEfforts, [.minimal, .medium, .high])
    }

    // MARK: - Meta Muse Ember 1.1 Across Providers

    func testMuseEmber11AcrossProviders() throws {
        let meta = try XCTUnwrap(ModelCatalog.entry(for: "muse-ember-1.1", provider: .meta))
        XCTAssertEqual(meta.contextWindow, 1_048_576)
        XCTAssertEqual(meta.maxOutputTokens, 524_288)
        XCTAssertTrue(meta.capabilities.contains(.vision))
        XCTAssertFalse(meta.capabilities.contains(.videoInput))
        XCTAssertTrue(meta.capabilities.contains(.audio))
        XCTAssertTrue(meta.capabilities.contains(.nativePDF))
        XCTAssertEqual(meta.reasoningConfig?.defaultEffort, .max)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .meta, modelID: "muse-ember-1.1"),
            [.minimal, .low, .medium, .high, .xhigh, .max]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .meta, modelID: "muse-ember-1.1"))

        let orFree = try XCTUnwrap(ModelCatalog.entry(for: "meta/muse-ember-1.1:free", provider: .openrouter))
        XCTAssertEqual(orFree.contextWindow, 1_048_576)
        XCTAssertEqual(orFree.maxOutputTokens, 524_288)
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openrouter, modelID: "meta/muse-ember-1.1:free"))

        let vercel = try XCTUnwrap(ModelCatalog.entry(for: "meta/muse-ember-1.1", provider: .vercelAIGateway))
        XCTAssertEqual(vercel.contextWindow, 1_048_576)
        XCTAssertEqual(vercel.maxOutputTokens, 1_048_576)
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .vercelAIGateway, modelID: "meta/muse-ember-1.1"))
        XCTAssertFalse(ModelCapabilityRegistry.supportsTopP(for: .vercelAIGateway, modelID: "meta/muse-ember-1.1"))

        let cf = try XCTUnwrap(ModelCatalog.entry(for: "meta/muse-ember-1.1", provider: .cloudflareAIGateway))
        XCTAssertEqual(cf.contextWindow, 1_048_576)
        XCTAssertEqual(cf.maxOutputTokens, 524_288)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .cloudflareAIGateway, modelID: "meta/muse-ember-1.1"),
            [.minimal, .low, .medium, .high, .xhigh, .max]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .cloudflareAIGateway, modelID: "meta/muse-ember-1.1"))

        let go = try XCTUnwrap(ModelCatalog.entry(for: "muse-ember-1.1-free", provider: .opencodeGo))
        XCTAssertEqual(go.contextWindow, 1_048_576)
        XCTAssertEqual(go.maxOutputTokens, 270_000)
        XCTAssertTrue(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint("muse-ember-1.1-free"))
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "muse-ember-1.1-free"),
            [.minimal, .low, .medium, .high, .xhigh, .max]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .opencodeGo, modelID: "muse-ember-1.1-free"))
    }

    // MARK: - Databricks, Mistral, Together, Cloudflare, OpenRouter, Vercel Additions

    func testDatabricksAmazonErgo10() throws {
        let entry = try XCTUnwrap(ModelCatalog.entry(for: "system.ai.amazon-ergo-1-0", provider: .databricks))
        XCTAssertEqual(entry.contextWindow, 1_048_576)
        XCTAssertEqual(entry.maxOutputTokens, 131_072)
        XCTAssertTrue(entry.capabilities.contains(.toolCalling))
        XCTAssertTrue(entry.capabilities.contains(.reasoning))
        XCTAssertEqual(entry.reasoningConfig?.defaultEffort, .medium)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .databricks, modelID: "system.ai.amazon-ergo-1-0"),
            [.low, .medium, .high, .xhigh, .max]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .databricks, modelID: "system.ai.amazon-ergo-1-0"))
    }

    func testMistralThirdPartyAdditions() throws {
        let glm = try XCTUnwrap(ModelCatalog.entry(for: "zai-glm-5-4", provider: .mistral))
        XCTAssertEqual(glm.contextWindow, 1_000_000)
        XCTAssertEqual(glm.maxOutputTokens, 128_000)
        XCTAssertTrue(glm.capabilities.contains(.toolCalling))
        XCTAssertTrue(glm.capabilities.contains(.reasoning))
        XCTAssertTrue(glm.capabilities.contains(.promptCaching))
        XCTAssertNil(glm.reasoningConfig)

        let ds = try XCTUnwrap(ModelCatalog.entry(for: "deepseek-v4-1-flash-1017", provider: .mistral))
        XCTAssertEqual(ds.contextWindow, 1_000_000)
        XCTAssertEqual(ds.maxOutputTokens, 128_000)
        XCTAssertTrue(ds.capabilities.contains(.vision))
        XCTAssertTrue(ds.capabilities.contains(.reasoning))
        XCTAssertNil(ds.reasoningConfig)
    }

    func testTogetherSpotCloudflareMiniMaxOpenRouterTEEVercelBeam() throws {
        let spot = try XCTUnwrap(ModelCatalog.entry(for: "deepseek-ai/DeepSeek-V4.1-Flash-1017-spot", provider: .together))
        XCTAssertEqual(spot.contextWindow, 1_000_000)
        XCTAssertEqual(spot.maxOutputTokens, 384_000)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .together, modelID: "deepseek-ai/DeepSeek-V4.1-Flash-1017-spot"),
            [.low, .high, .max]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .together, modelID: "deepseek-ai/DeepSeek-V4.1-Flash-1017-spot"))

        let cfM4 = try XCTUnwrap(ModelCatalog.entry(for: "minimax/m4", provider: .cloudflareAIGateway))
        XCTAssertEqual(cfM4.contextWindow, 1_000_000)
        XCTAssertEqual(cfM4.maxOutputTokens, 524_288)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .cloudflareAIGateway, modelID: "minimax/m4"),
            [.low, .medium, .high, .xhigh, .max]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .cloudflareAIGateway, modelID: "minimax/m4"))

        let ergoTee = try XCTUnwrap(ModelCatalog.entry(for: "amazon/ergo-1.0:tee", provider: .openrouter))
        XCTAssertEqual(ergoTee.contextWindow, 1_048_576)
        XCTAssertEqual(ergoTee.maxOutputTokens, 131_072)
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openrouter, modelID: "amazon/ergo-1.0:tee"))

        let beam = try XCTUnwrap(ModelCatalog.entry(for: "reflection/beam-contributor", provider: .vercelAIGateway))
        XCTAssertEqual(beam.contextWindow, 1_048_576)
        XCTAssertEqual(beam.maxOutputTokens, 131_072)
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .vercelAIGateway, modelID: "reflection/beam-contributor"),
            [.low, .medium, .high, .xhigh, .max]
        )
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .vercelAIGateway, modelID: "reflection/beam-contributor"))
    }
}
