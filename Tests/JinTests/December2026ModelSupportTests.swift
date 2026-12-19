import XCTest
@testable import Jin

final class December2026ModelSupportTests: XCTestCase {

    // MARK: - MiniMax & MiniMax Token Plan (MiniMax-M4)

    func testMiniMaxM4MetadataAndAlwaysOnReasoningAcrossBothProviders() {
        for provider in [ProviderType.minimax, .minimaxCodingPlan] {
            let entry = ModelCatalog.entry(for: "MiniMax-M4", provider: provider)
            XCTAssertNotNil(entry, "Missing MiniMax-M4 for \(provider)")
            XCTAssertEqual(entry?.contextWindow, 1_000_000)
            XCTAssertEqual(entry?.maxOutputTokens, 262_144)
            XCTAssertEqual(entry?.capabilities, [.streaming, .toolCalling, .vision, .reasoning])
            XCTAssertFalse(entry?.capabilities.contains(.videoInput) ?? true)
            XCTAssertEqual(entry?.reasoningConfig?.type, .effort)
            XCTAssertEqual(entry?.reasoningConfig?.defaultEffort, .max)
            XCTAssertEqual(entry?.reasoningConfig?.supportedEfforts, [.low, .medium, .high, .xhigh, .max])
            XCTAssertTrue(JinModelSupport.isFullySupported(providerType: provider, modelID: "MiniMax-M4"))
            XCTAssertTrue(ModelCatalog.seededModels(for: provider).contains { $0.id == "MiniMax-M4" })
            XCTAssertTrue(ModelCapabilityRegistry.isMiniMaxAlwaysThinkingEffortModel(for: provider, modelID: "MiniMax-M4"))
            XCTAssertTrue(ModelCapabilityRegistry.supportsOpenAIStyleMaxEffort(for: provider, modelID: "MiniMax-M4"))
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: provider, modelID: "MiniMax-M4"),
                [.low, .medium, .high, .xhigh, .max]
            )

            // Legacy persisted row resolves exact catalog metadata and always-on reasoning.
            let legacy = ModelInfo(
                id: "MiniMax-M4",
                name: "MiniMax-M4",
                capabilities: [.streaming],
                contextWindow: 128_000,
                reasoningConfig: nil,
                isEnabled: true
            )
            let resolved = ModelSettingsResolver.resolve(model: legacy, providerType: provider)
            XCTAssertEqual(resolved.contextWindow, 1_000_000)
            XCTAssertFalse(resolved.reasoningCanDisable)
            XCTAssertEqual(resolved.reasoningConfig?.defaultEffort, .max)
        }

        // Exact-ID boundary: unknown suffix must not inherit MiniMax-M4 always-thinking behavior.
        XCTAssertFalse(ModelCapabilityRegistry.isMiniMaxAlwaysThinkingEffortModel(for: .minimax, modelID: "MiniMax-M4-custom"))
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .minimax, modelID: "MiniMax-M4-custom"))
    }

    // MARK: - GLM-5.4 Across Gateways & Wire Mapping

    func testGLM54MetadataAlwaysOnReasoningAndWireSupport() {
        let targets: [(ProviderType, String, Int, Int?)] = [
            (.openrouter, "z-ai/glm-5.4", 1_048_576, 943_718),
            (.vercelAIGateway, "zai/glm-5.4", 1_048_576, 262_144),
            (.baseten, "zai-org/GLM-5.4", 1_048_576, 262_144),
            (.modal, "zai-org/GLM-5.4", 1_048_576, nil),
            (.opencodeGo, "glm-5.4", 1_000_000, 131_072),
        ]

        for (provider, id, ctx, maxOut) in targets {
            let entry = ModelCatalog.entry(for: id, provider: provider)
            XCTAssertNotNil(entry, "Missing \(id) for \(provider)")
            XCTAssertEqual(entry?.contextWindow, ctx, id)
            XCTAssertEqual(entry?.maxOutputTokens, maxOut, id)
            XCTAssertTrue(entry?.capabilities.contains(.vision) ?? false, id)
            XCTAssertFalse(entry?.capabilities.contains(.videoInput) ?? true, id)
            XCTAssertTrue(JinModelSupport.isFullySupported(providerType: provider, modelID: id), id)
            XCTAssertTrue(ModelCapabilityRegistry.supportsOpenAIStyleMaxEffort(for: provider, modelID: id), id)
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: provider, modelID: id),
                [.low, .high, .max],
                id
            )

            let legacy = ModelInfo(id: id, name: id, capabilities: [.streaming], contextWindow: 128_000, isEnabled: true)
            let resolved = ModelSettingsResolver.resolve(model: legacy, providerType: provider)
            XCTAssertFalse(resolved.reasoningCanDisable, "\(provider):\(id)")
        }

        // OpenCode Go always-on low/high/max helper covers glm-5.4.
        XCTAssertTrue(OpenCodeGoAdapter.usesAlwaysOnLowHighMaxReasoningEffort("glm-5.4"))
    }

    // MARK: - OpenRouter, Vercel, OpenCode Go, Together, MorphLLM

    func testOpenRouterDecember2026Additions() {
        let chatExpectations: [(String, Int, Int, Bool)] = [
            ("minimax/minimax-m4", 1_000_000, 524_288, false),
            ("z-ai/glm-5.4", 1_048_576, 943_718, false),
            ("amazon/ergo-1.0", 1_048_576, 131_072, false),
            ("stepfun/step-5", 1_048_576, 943_718, false),
            ("recursive/flint-v1.1:free", 262_144, 235_929, false),
            ("~recursive/flint-latest:free", 262_144, 235_929, false),
            ("~google/gemini-hydrogen-latest", 1_048_576, 943_718, false),
            ("~google/gemini-carbon-latest", 1_048_576, 943_718, false),
            ("~google/gemini-neon-latest", 1_048_576, 65_536, false),
            ("~moonshotai/kimi-pro-latest", 1_048_576, 943_718, true),
        ]

        for (id, ctx, maxOut, canDisable) in chatExpectations {
            let entry = ModelCatalog.entry(for: id, provider: .openrouter)
            XCTAssertNotNil(entry, id)
            XCTAssertEqual(entry?.contextWindow, ctx, id)
            XCTAssertEqual(entry?.maxOutputTokens, maxOut, id)
            XCTAssertFalse(entry?.capabilities.contains(.videoInput) ?? true, id)
            XCTAssertTrue(JinModelSupport.isFullySupported(providerType: .openrouter, modelID: id), id)

            let legacy = ModelInfo(id: id, name: id, capabilities: [.streaming], contextWindow: 64_000, isEnabled: true)
            let resolved = ModelSettingsResolver.resolve(model: legacy, providerType: .openrouter)
            XCTAssertEqual(resolved.reasoningCanDisable, canDisable, id)
        }

        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: "minimax/minimax-m4"),
            [.low, .medium, .high, .xhigh, .max]
        )
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: "~moonshotai/kimi-pro-latest"),
            [.none, .low, .high, .max]
        )
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .openrouter, modelID: "~google/gemini-neon-latest"),
            [.low, .medium, .high]
        )

        // OpenRouter Images API models are catalog-only (blocked-adapter).
        let recraft = ModelCatalog.entry(for: "recraft/recraft-v2", provider: .openrouter)
        XCTAssertEqual(recraft?.capabilities, [.imageGeneration])
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .openrouter, modelID: "recraft/recraft-v2"))
        let flux = ModelCatalog.entry(for: "black-forest-labs/flux-3-1-image", provider: .openrouter)
        XCTAssertEqual(flux?.capabilities, [.vision, .imageGeneration])
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .openrouter, modelID: "black-forest-labs/flux-3-1-image"))
        let scaledownOR = ModelCatalog.entry(for: "scaledown/toolcall:free", provider: .openrouter)
        XCTAssertEqual(scaledownOR?.capabilities, [.toolCalling])
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .openrouter, modelID: "scaledown/toolcall:free"))
    }

    func testVercelOpenCodeGoTogetherAndMorphDecember2026Additions() {
        // Vercel AI Gateway
        let vercelIDs: [(String, Int, Int?)] = [
            ("minimax/minimax-m4", 1_000_000, 262_144),
            ("zai/glm-5.4", 1_048_576, 262_144),
            ("amazon/ergo-1.0", 1_048_576, 131_072),
            ("stepfun/step-5", 1_000_000, 64_000),
            ("recursive/flint-v1.1", 262_144, 262_144),
            ("subquadratic/subq-savant-1.4", 4_194_304, 4_194_304),
        ]
        for (id, ctx, maxOut) in vercelIDs {
            let entry = ModelCatalog.entry(for: id, provider: .vercelAIGateway)
            XCTAssertNotNil(entry, id)
            XCTAssertEqual(entry?.contextWindow, ctx, id)
            XCTAssertEqual(entry?.maxOutputTokens, maxOut, id)
            XCTAssertFalse(entry?.capabilities.contains(.videoInput) ?? true, id)
            XCTAssertTrue(JinModelSupport.isFullySupported(providerType: .vercelAIGateway, modelID: id), id)
        }
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .vercelAIGateway, modelID: "minimax/minimax-m4"),
            [.low, .medium, .high, .xhigh, .max]
        )
        let scaledownVercel = ModelCatalog.entry(for: "scaledown/toolcall", provider: .vercelAIGateway)
        XCTAssertEqual(scaledownVercel?.capabilities, [.toolCalling])
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .vercelAIGateway, modelID: "scaledown/toolcall"))

        // OpenCode Go
        let goIDs: [(String, Int, Int, Bool)] = [
            ("minimax-m4", 1_000_000, 262_144, false),
            ("glm-5.4", 1_000_000, 131_072, false),
            ("beam-contributor", 1_048_576, 131_072, false),
            ("step-5", 1_000_000, 65_536, true),
            ("hy4-flash", 1_048_576, 65_536, true),
        ]
        for (id, ctx, maxOut, canDisable) in goIDs {
            let entry = ModelCatalog.entry(for: id, provider: .opencodeGo)
            XCTAssertNotNil(entry, id)
            XCTAssertEqual(entry?.contextWindow, ctx, id)
            XCTAssertEqual(entry?.maxOutputTokens, maxOut, id)
            XCTAssertFalse(entry?.capabilities.contains(.videoInput) ?? true, id)
            XCTAssertTrue(JinModelSupport.isFullySupported(providerType: .opencodeGo, modelID: id), id)

            let legacy = ModelInfo(id: id, name: id, capabilities: [.streaming], contextWindow: 64_000, isEnabled: true)
            let resolved = ModelSettingsResolver.resolve(model: legacy, providerType: .opencodeGo)
            XCTAssertEqual(resolved.reasoningCanDisable, canDisable, id)
        }
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "hy4-flash"),
            [.none, .high]
        )
        XCTAssertEqual(
            ModelCapabilityRegistry.supportedReasoningEfforts(for: .opencodeGo, modelID: "beam-contributor"),
            [.low, .medium, .high, .xhigh, .max]
        )

        // Together Step 5
        let togetherStep5 = ModelCatalog.entry(for: "stepfun-ai/Step-5", provider: .together)
        XCTAssertEqual(togetherStep5?.contextWindow, 1_048_576)
        XCTAssertNil(togetherStep5?.maxOutputTokens)
        XCTAssertEqual(togetherStep5?.capabilities, [.streaming, .toolCalling, .vision, .reasoning])
        XCTAssertTrue(JinModelSupport.isFullySupported(providerType: .together, modelID: "stepfun-ai/Step-5"))

        // MorphLLM Amazon Ergo routes (streaming-only per Morph adapter contract)
        for id in ["morph-ergo-abliterated", "morph-ergo"] {
            let entry = ModelCatalog.entry(for: id, provider: .morphllm)
            XCTAssertEqual(entry?.contextWindow, 1_048_576, id)
            XCTAssertEqual(entry?.maxOutputTokens, 131_072, id)
            XCTAssertEqual(entry?.capabilities, [.streaming], id)
            XCTAssertNil(entry?.reasoningConfig, id)
            XCTAssertTrue(JinModelSupport.isFullySupported(providerType: .morphllm, modelID: id), id)
        }
    }

    // MARK: - Adapter Wire Serialization

    func testMiniMaxM4AndZhipuGLM54AndBasetenGLM54WireReasoningSerialization() async throws {
        let minimaxConfig = ProviderConfig(id: "mm", name: "MiniMax", type: .minimax, apiKey: "k")
        var mmBody: [String: Any] = [:]
        _ = OpenAICompatibleReasoningSupport.applyReasoning(
            to: &mmBody,
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false, effort: ReasoningEffort.none)),
            providerConfig: minimaxConfig,
            modelID: "MiniMax-M4",
            requestShape: ModelCapabilityRegistry.requestShape(for: .minimax, modelID: "MiniMax-M4")
        )
        XCTAssertEqual((mmBody["thinking"] as? [String: Any])?["type"] as? String, "adaptive")
        XCTAssertEqual(mmBody["reasoning_effort"] as? String, "low")

        let zhipuConfig = ProviderConfig(id: "zp", name: "Zhipu", type: .zhipuCodingPlan, apiKey: "k")
        var zpBody: [String: Any] = [:]
        _ = OpenAICompatibleReasoningSupport.applyReasoning(
            to: &zpBody,
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            providerConfig: zhipuConfig,
            modelID: "glm-5.4",
            requestShape: ModelCapabilityRegistry.requestShape(for: .zhipuCodingPlan, modelID: "glm-5.4")
        )
        XCTAssertEqual(zpBody["reasoning_effort"] as? String, "max")

        let basetenConfig = ProviderConfig(id: "bt", name: "Baseten", type: .baseten, apiKey: "k")
        let basetenAdapter = BasetenAdapter(providerConfig: basetenConfig, apiKey: "k")
        let basetenRequest = try await basetenAdapter.buildRequest(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "zai-org/GLM-5.4",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false, effort: ReasoningEffort.none)),
            tools: [],
            streaming: false
        )
        let btBody = try XCTUnwrap(
            JSONSerialization.jsonObject(with: try XCTUnwrap(basetenRequest.httpBody)) as? [String: Any]
        )
        XCTAssertEqual(btBody["reasoning_effort"] as? String, "low")

        let vercelConfig = ProviderConfig(id: "vc", name: "Vercel", type: .vercelAIGateway, apiKey: "k")
        for id in ["amazon/ergo-1.0", "stepfun/step-5", "recursive/flint-v1.1", "subquadratic/subq-savant-1.4"] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .vercelAIGateway))
            XCTAssertEqual(entry.reasoningConfig?.type, .effort, id)
            var vcBody: [String: Any] = [:]
            _ = OpenAICompatibleReasoningSupport.applyReasoning(
                to: &vcBody,
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .medium)),
                providerConfig: vercelConfig,
                modelID: id,
                requestShape: ModelCapabilityRegistry.requestShape(for: .vercelAIGateway, modelID: id)
            )
            XCTAssertEqual((vcBody["reasoning"] as? [String: Any])?["effort"] as? String, "medium", id)
        }
    }
}
