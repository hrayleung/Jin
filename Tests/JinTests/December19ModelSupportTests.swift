import XCTest
@testable import Jin

final class December19ModelSupportTests: XCTestCase {
    private func config(_ type: ProviderType) -> ProviderConfig {
        ProviderConfig(id: type.rawValue, name: type.displayName, type: type, baseURL: type.defaultBaseURL)
    }

    // MARK: - Google Gemini Helium

    func testGeminiHeliumAcrossProviders() throws {
        for provider in [ProviderType.gemini, .vertexai] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: "gemini-helium", provider: provider), "\(provider)")
            XCTAssertEqual(entry.contextWindow, 1_048_576)
            XCTAssertEqual(entry.maxOutputTokens, 65_536)
            XCTAssertTrue(ModelCatalog.seededModels(for: provider).contains { $0.id == "gemini-helium" })
            XCTAssertTrue(entry.capabilities.isSuperset(of: [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution]))
            XCTAssertEqual(entry.reasoningConfig?.defaultEffort, .high)
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: provider, modelID: "gemini-helium"),
                [.minimal, .low, .medium, .high, .xhigh]
            )
            XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: provider, modelID: "gemini-helium"))
            XCTAssertFalse(GeminiModelConstants.supportsCustomSamplingParameters("gemini-helium"))
            XCTAssertFalse(GeminiModelConstants.supportsExplicitContextCaching("gemini-helium"))
            XCTAssertTrue(ModelCapabilityRegistry.supportsWebSearch(for: provider, modelID: "gemini-helium"))
            XCTAssertTrue(ModelCapabilityRegistry.supportsGoogleMaps(for: provider, modelID: "gemini-helium"))
            XCTAssertTrue(ModelCapabilityRegistry.supportsCodeExecution(for: provider, modelID: "gemini-helium"))
            XCTAssertEqual(GeminiModelConstants.mapEffortToThinkingLevel(.minimal, for: provider, modelID: "gemini-helium"), "MINIMAL")
            XCTAssertEqual(GeminiModelConstants.mapEffortToThinkingLevel(.xhigh, for: provider, modelID: "gemini-helium"), "XHIGH")
        }

        let vertexSupport = VertexAIModelSupport()
        XCTAssertTrue(vertexSupport.knownModels.contains { $0.id == "gemini-helium" })
        XCTAssertTrue(vertexSupport.supportsThinkingLevel("gemini-helium"))
        XCTAssertFalse(vertexSupport.supportsThinkingBudget("gemini-helium"))
        let vertexInfo = vertexSupport.makeModelInfo(id: "gemini-helium", displayName: "Gemini Helium", contextWindow: 1_048_576)
        XCTAssertEqual(vertexInfo.reasoningConfig?.supportedEfforts, [.minimal, .low, .medium, .high, .xhigh])

        for id in ["google/gemini-helium", "~google/gemini-helium-latest", "google/gemini-helium:batch"] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .openrouter), id)
            XCTAssertEqual(entry.contextWindow, 1_048_576)
            XCTAssertEqual(entry.maxOutputTokens, 65_536)
            XCTAssertFalse(entry.capabilities.contains(.videoInput))
            XCTAssertEqual(entry.reasoningConfig?.supportedEfforts, [.minimal, .low, .medium, .high, .xhigh])
        }
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openrouter, modelID: "google/gemini-helium"))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openrouter, modelID: "~google/gemini-helium-latest"))
        XCTAssertTrue(ModelCapabilityRegistry.supportsWebSearch(for: .openrouter, modelID: "google/gemini-helium"))

        let vc = try XCTUnwrap(ModelCatalog.entry(for: "google/gemini-helium", provider: .vercelAIGateway))
        XCTAssertEqual(vc.contextWindow, 1_048_576)
        XCTAssertEqual(vc.maxOutputTokens, 65_536)
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .vercelAIGateway, modelID: "google/gemini-helium"))
        XCTAssertFalse(ModelCapabilityRegistry.supportsTopP(for: .vercelAIGateway, modelID: "google/gemini-helium"))
    }

    // MARK: - Mistral 5 Flash & Nano

    func testMistral5AcrossProviders() throws {
        for id in ["mistral-5-flash", "mistral-5-0-flash", "mistral-5-nano", "mistral-5-0-nano"] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .mistral), id)
            XCTAssertEqual(entry.contextWindow, 1_048_576)
            XCTAssertEqual(entry.maxOutputTokens, 262_144)
            XCTAssertTrue(entry.capabilities.isSuperset(of: [.streaming, .toolCalling, .vision, .reasoning, .promptCaching]))
            XCTAssertEqual(entry.reasoningConfig?.defaultEffort, .high)
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: .mistral, modelID: id),
                [.low, .high, .max]
            )
            XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .mistral, modelID: id))
            XCTAssertTrue(OpenAICompatibleReasoningSupport.isMistralReasoningEffortModel(providerConfig: config(.mistral), modelID: id))

            var disabledBody: [String: Any] = [:]
            _ = OpenAICompatibleReasoningSupport.applyReasoning(
                to: &disabledBody,
                controls: GenerationControls(reasoning: .init(enabled: false, effort: ReasoningEffort.none)),
                providerConfig: config(.mistral),
                modelID: id,
                requestShape: .openAICompatible
            )
            XCTAssertEqual(disabledBody["reasoning_effort"] as? String, "low", id)

            var maxBody: [String: Any] = [:]
            _ = OpenAICompatibleReasoningSupport.applyReasoning(
                to: &maxBody,
                controls: GenerationControls(reasoning: .init(enabled: true, effort: .max)),
                providerConfig: config(.mistral),
                modelID: id,
                requestShape: .openAICompatible
            )
            XCTAssertEqual(maxBody["reasoning_effort"] as? String, "max", id)
        }

        for id in ["mistralai/mistral-5-flash", "mistralai/mistral-5-nano"] {
            let orEntry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .openrouter), id)
            XCTAssertEqual(orEntry.contextWindow, 1_048_576)
            XCTAssertEqual(orEntry.maxOutputTokens, 262_144)
            XCTAssertEqual(orEntry.reasoningConfig?.supportedEfforts, [.low, .high, .max])
            XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openrouter, modelID: id))
            XCTAssertTrue(openRouterOmitsSamplingParameters(modelID: id))
        }

        for id in ["mistral/mistral-5-flash", "mistral/mistral-5-nano"] {
            let vcEntry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .vercelAIGateway), id)
            XCTAssertEqual(vcEntry.contextWindow, 1_048_576)
            XCTAssertEqual(vcEntry.maxOutputTokens, 262_144)
            XCTAssertTrue(vcEntry.capabilities.contains(.nativePDF))
            XCTAssertEqual(vcEntry.reasoningConfig?.supportedEfforts, [.none, .low, .medium, .high])
        }
    }

    // MARK: - DeepSeek V4.1 Flash 1214 Across Providers

    func testDeepSeekV41Flash1214AcrossProviders() throws {
        for id in [
            "deepseek/deepseek-v4.1-flash-1214",
            "deepseek/deepseek-v4.1-flash-1214:tee",
            "deepseek/deepseek-v4.1-flash-1214:batch",
        ] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .openrouter), id)
            XCTAssertEqual(entry.contextWindow, 1_048_576)
            XCTAssertEqual(entry.reasoningConfig?.supportedEfforts, [.none, .low, .high, .max])
        }

        for id in ["deepseek/deepseek-v4.1-flash-1214", "deepseek/deepseek-v4.1-flash-1214-fast"] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .vercelAIGateway), id)
            XCTAssertEqual(entry.contextWindow, 1_048_576)
            XCTAssertEqual(entry.maxOutputTokens, 262_144)
        }

        let cf = try XCTUnwrap(ModelCatalog.entry(for: "deepseek/deepseek-v4.1-flash-1214", provider: .cloudflareAIGateway))
        XCTAssertEqual(cf.maxOutputTokens, 384_000)

        let di = try XCTUnwrap(ModelCatalog.entry(for: "deepseek-ai/DeepSeek-V4.1-Flash-1214", provider: .deepinfra))
        XCTAssertEqual(di.maxOutputTokens, 384_000)

        for id in [
            "deepseek-ai/DeepSeek-V4.1-Flash-1214",
            "deepseek-ai/DeepSeek-V4.1-Flash-1214-fast",
            "deepseek-ai/DeepSeek-V4.1-Flash-1214-spot",
        ] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .together), id)
            XCTAssertEqual(entry.contextWindow, 1_048_576)
            XCTAssertEqual(entry.maxOutputTokens, 384_000)
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: .together, modelID: id),
                [.low, .high, .max]
            )
            XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .together, modelID: id))
        }

        for id in [
            "deepseek-ai/DeepSeek-V4.1-Flash-1214",
            "deepseek-ai/DeepSeek-V4.1-Flash-1214-Fast",
        ] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .baseten), id)
            XCTAssertEqual(entry.contextWindow, 1_048_576)
            XCTAssertEqual(entry.maxOutputTokens, 262_144)
        }

        for id in [
            "accounts/fireworks/models/deepseek-v4p1-flash-1214",
            "accounts/fireworks/routers/deepseek-v4p1-flash-1214-us",
            "accounts/fireworks/routers/deepseek-v4p1-flash-1214-us-spot",
            "accounts/fireworks/routers/deepseek-v4p1-flash-1214-spot",
            "accounts/fireworks/routers/deepseek-v4p1-flash-1214-ultrafast",
            "accounts/fireworks/routers/deepseek-v4p1-flash-1214-flex",
            "accounts/fireworks/routers/deepseek-v4p1-flash-1214-flex-spot",
        ] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .fireworks), id)
            XCTAssertEqual(entry.contextWindow, 1_048_576)
            XCTAssertEqual(entry.maxOutputTokens, 384_000)
            XCTAssertTrue(isFireworksDeepSeekV4GAModel(id), id)
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: .fireworks, modelID: id),
                [.none, .low, .high, .max]
            )
        }

        for id in ["morph-dsv41flash-1214", "morph-dsv41flash-1214-fast"] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .morphllm), id)
            XCTAssertEqual(entry.contextWindow, 1_048_576)
            XCTAssertEqual(entry.maxOutputTokens, 1_048_576)
            XCTAssertTrue(MorphLLMAdapter.knownModelIDs.contains(id))
        }
    }

    // MARK: - OpenAI Healthcare, MiniMax, Qwen, Meta, QuiverAI, Nex AGI, Media

    func testAdditionalDecember2026Models() throws {
        // OpenAI healthcare model configurations (2026-12-11)
        let astraHC = try XCTUnwrap(ModelCatalog.entry(for: "gpt-6.3-astra-healthcare", provider: .openai))
        XCTAssertTrue(astraHC.capabilities.contains(.audio))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .openai, modelID: "gpt-6.3-astra-healthcare"))
        XCTAssertFalse(supportsOpenAIResponsesSamplingParameters(modelID: "gpt-6.3-astra-healthcare", reasoningEnabled: true))

        for id in ["gpt-6.1-terra-healthcare", "gpt-6-luna-healthcare"] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .openai), id)
            XCTAssertEqual(entry.contextWindow, 1_050_000)
            XCTAssertEqual(entry.maxOutputTokens, 128_000)
            XCTAssertTrue(ModelSettingsResolver.defaultReasoningCanDisable(for: .openai, modelID: id))
            XCTAssertFalse(supportsOpenAIResponsesSamplingParameters(modelID: id, reasoningEnabled: false))
        }

        // MiniMax M4-Highspeed, M4 output limit, third-party DeepSeek-Flash, Fireworks M4
        let mmM4 = try XCTUnwrap(ModelCatalog.entry(for: "MiniMax-M4", provider: .minimax))
        XCTAssertEqual(mmM4.maxOutputTokens, 262_144)
        let mmHS = try XCTUnwrap(ModelCatalog.entry(for: "MiniMax-M4-Highspeed", provider: .minimax))
        XCTAssertEqual(mmHS.maxOutputTokens, 262_144)
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .minimax, modelID: "MiniMax-M4-Highspeed"))
        for provider in [ProviderType.minimax, .minimaxCodingPlan] {
            let ds = try XCTUnwrap(ModelCatalog.entry(for: "DeepSeek-Flash", provider: provider))
            XCTAssertEqual(ds.contextWindow, 1_000_000)
            XCTAssertEqual(ds.maxOutputTokens, 393_216)
        }
        let fwM4 = try XCTUnwrap(ModelCatalog.entry(for: "accounts/fireworks/models/minimax-m4", provider: .fireworks))
        XCTAssertEqual(fwM4.maxOutputTokens, 262_144)
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .fireworks, modelID: "accounts/fireworks/models/minimax-m4"))

        // OpenCode Go Muse Ember 1.1 paid slug
        let goEmber = try XCTUnwrap(ModelCatalog.entry(for: "muse-ember-1.1", provider: .opencodeGo))
        XCTAssertEqual(goEmber.maxOutputTokens, 270_000)
        XCTAssertTrue(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint("muse-ember-1.1"))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .opencodeGo, modelID: "muse-ember-1.1"))

        // DeepInfra Qwen4-35B-A3B
        let qwen4 = try XCTUnwrap(ModelCatalog.entry(for: "Qwen/Qwen4-35B-A3B", provider: .deepinfra))
        XCTAssertEqual(qwen4.contextWindow, 1_048_576)
        XCTAssertEqual(qwen4.maxOutputTokens, 262_144)

        // OpenRouter Nex-IC, Lyria 4 (catalog-only), Muse Video 2, Seedance 2.6
        let nexIC = try XCTUnwrap(ModelCatalog.entry(for: "nex-agi/nex-ic", provider: .openrouter))
        XCTAssertEqual(nexIC.contextWindow, 262_144)
        XCTAssertEqual(nexIC.maxOutputTokens, 235_929)
        let lyria4 = try XCTUnwrap(ModelCatalog.entry(for: "google/lyria-4", provider: .openrouter))
        XCTAssertFalse(lyria4.isFullySupported)
        let museVideo2 = try XCTUnwrap(ModelCatalog.entry(for: "meta/muse-video-2", provider: .openrouter))
        XCTAssertTrue(museVideo2.capabilities.contains(.videoGeneration))
        XCTAssertEqual(OpenRouterVideoModelSupport.supportedResolutions(for: "meta/muse-video-2"), [.res720p])
        XCTAssertEqual(OpenRouterVideoModelSupport.supportedDurations(for: "meta/muse-video-2"), Array(4...30))
        let seedance26 = try XCTUnwrap(ModelCatalog.entry(for: "bytedance/seedance-2.6", provider: .openrouter))
        XCTAssertTrue(seedance26.capabilities.contains(.videoGeneration))
        XCTAssertEqual(OpenRouterVideoModelSupport.supportedResolutions(for: "bytedance/seedance-2.6"), [.res720p, .res1080p, .res4K])
        XCTAssertEqual(OpenRouterVideoModelSupport.providerPassthroughSlug(for: "bytedance/seedance-2.6"), "seed")

        // Vercel QuiverAI Arrow 2.5 & Telos
        for (id, maxOut) in [("quiverai/arrow-2.5", 65_536), ("quiverai/arrow-2.5-telos", 125_000)] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .vercelAIGateway), id)
            XCTAssertEqual(entry.contextWindow, 131_072)
            XCTAssertEqual(entry.maxOutputTokens, maxOut)
            XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .vercelAIGateway, modelID: id))
        }
    }
}
