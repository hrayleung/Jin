import XCTest
@testable import Jin

private struct ExpectedModel {
    let id: String
    let contextWindow: Int
    let maxOutputTokens: Int?
    let capabilities: ModelCapability
    let reasoning: ModelReasoningConfig?

    init(_ id: String, _ contextWindow: Int, _ maxOutputTokens: Int?,
         _ capabilities: ModelCapability, _ reasoning: ModelReasoningConfig?) {
        self.id = id
        self.contextWindow = contextWindow
        self.maxOutputTokens = maxOutputTokens
        self.capabilities = capabilities
        self.reasoning = reasoning
    }
}

private extension ModelCapability {
    static let chat: ModelCapability = [.streaming, .toolCalling, .vision, .reasoning, .promptCaching]
    static let uncachedChat: ModelCapability = [.streaming, .toolCalling, .vision, .reasoning]
}

private extension ModelReasoningConfig {
    static let toggle = ModelReasoningConfig(type: .toggle)

    static func effort(_ defaultEffort: ReasoningEffort, _ efforts: [ReasoningEffort]) -> ModelReasoningConfig {
        ModelReasoningConfig(type: .effort, defaultEffort: defaultEffort, supportedEfforts: efforts)
    }
}

/// Models released or newly hosted since the December 22 census. Values come from each host's
/// documentation or live model list, read on 2026-12-26.
final class December26ModelSupportTests: XCTestCase {
    private static let added: [(provider: ProviderType, models: [ExpectedModel])] = [
        (.openrouter, [
            .init("moonshotai/kimi-k3.2-flash", 1_048_576, 943_718, .chat, .effort(.max, [.low, .medium, .high, .xhigh, .max])),
            .init("tencent/hy4.1-flash", 1_048_576, 65_536, .chat, .effort(.high, [.none, .high])),
            .init("tencent/hy4.1-flash:tee", 1_048_576, 65_536, .chat, .effort(.high, [.none, .high])),
            .init("particle-ai/particle-1:free", 1_048_576, 943_718, .uncachedChat,
                  .effort(.high, [.none, .minimal, .low, .medium, .high, .xhigh, .max])),
        ]),
        (.vercelAIGateway, [
            .init("moonshotai/kimi-k3.2-flash", 1_048_576, 1_048_576, .chat, .effort(.max, [.low, .medium, .high, .xhigh, .max])),
            .init("tencent/hy4.1-flash", 1_024_000, 64_000, .chat, .effort(.high, [.none, .high])),
            .init("upstage/solar-mini-4.5", 524_288, 131_072, [.streaming, .toolCalling, .reasoning, .promptCaching],
                  .effort(.medium, [.none, .minimal, .low, .medium, .high, .xhigh, .max])),
        ]),
        (.opencodeGo, [
            .init("kimi-k3.2-flash", 1_048_576, 1_048_576, .chat, .effort(.high, [.low, .high, .max])),
            .init("subq-savant-1.5", 4_194_304, 4_194_304, .chat, .effort(.high, [.low, .high, .max])),
            .init("subq-savant-1.4", 4_194_304, 4_194_304, .chat, .effort(.high, [.low, .high, .max])),
        ]),
        (.deepinfra, [
            .init("zai-org/GLM-5.4", 1_000_000, 131_072, .chat, .effort(.high, [.low, .high, .max])),
            .init("tencent/Hy4.1-flash", 1_048_576, 131_072, .chat, .toggle),
            .init("inclusionAI/Ling-3.3-flash", 262_144, nil, .chat, .toggle),
        ]),
        (.fireworks, [
            .init("accounts/fireworks/models/glm-5p4", 1_040_000, 131_072, .chat, .effort(.high, [.low, .high, .max])),
            .init("accounts/fireworks/routers/glm-5p3-flash-ultrafast", 1_040_000, 131_072, .chat, .effort(.max, [.low, .high, .max])),
            .init("accounts/fireworks/models/hy4p1-flash", 524_288, 65_536, .chat, .toggle),
        ]),
        (.databricks, [
            .init("system.ai.claude-opus-5-6", 1_000_000, 128_000, [.streaming, .toolCalling, .vision], nil),
            .init("system.ai.claude-sonnet-5-6", 1_000_000, 128_000, [.streaming, .toolCalling, .vision], nil),
            .init("system.ai.gemini-helium", 1_048_576, 65_536, .uncachedChat, .effort(.high, [.minimal, .low, .medium, .high])),
        ]),
        (.morphllm, [
            .init("morph-glm54", 1_048_576, 1_048_576, .chat, .effort(.high, [.none, .low, .high, .max])),
            .init("morph-glm54-fast", 1_048_576, 1_048_576, .chat, .effort(.high, [.none, .low, .high, .max])),
            .init("morph-kimik31", 1_048_576, 1_048_576, .chat, .effort(.max, [.none, .low, .medium, .high, .xhigh, .max])),
            .init("morph-kimik31-fast", 262_144, 262_144, .chat, .effort(.high, [.none, .low, .medium, .high])),
        ]),
        (.ompPass, [
            .init("anthropic/claude-opus-5-6", 1_000_000, 128_000, .chat, .effort(.medium, [.low, .medium, .high, .xhigh, .max])),
            .init("anthropic/claude-sonnet-5-6", 1_000_000, 128_000, .chat, .effort(.medium, [.low, .medium, .high, .xhigh, .max])),
            .init("meta/muse-glimmer-1.5", 1_048_576, nil, .chat, .effort(.xhigh, [.low, .medium, .high, .xhigh])),
        ]),
        (.vertexai, [
            .init("gemini-helium-cyber-permissive", 1_048_576, 65_536,
                  [.streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching, .nativePDF, .codeExecution],
                  .effort(.high, [.minimal, .low, .medium, .high, .xhigh])),
        ]),
    ]

    /// Rows saved by an older Jin carry stale limits. The catalog has to win over them.
    func testSavedModelsResolveToTheDocumentedMetadata() {
        for (provider, models) in Self.added {
            for expected in models {
                let label = "\(provider) \(expected.id)"
                let saved = ModelInfo(id: expected.id, name: expected.id, contextWindow: 8_192)
                let resolved = ModelSettingsResolver.resolve(model: saved, providerType: provider)
                XCTAssertEqual(resolved.contextWindow, expected.contextWindow, label)
                XCTAssertEqual(resolved.maxOutputTokens, expected.maxOutputTokens, label)
                XCTAssertEqual(resolved.capabilities, expected.capabilities, label)
                XCTAssertEqual(resolved.reasoningConfig, expected.reasoning, label)
            }
        }
    }

    func testReasoningTurnsOffOnlyWhereTheHostAllowsIt() {
        for (provider, models) in Self.added {
            for expected in models {
                guard let reasoning = expected.reasoning else { continue }
                let label = "\(provider) \(expected.id)"
                if let efforts = reasoning.supportedEfforts {
                    XCTAssertEqual(
                        ModelCapabilityRegistry.supportedReasoningEfforts(for: provider, modelID: expected.id), efforts, label
                    )
                }
                XCTAssertEqual(
                    ModelSettingsResolver.defaultReasoningCanDisable(for: provider, modelID: expected.id),
                    reasoning.supportedEfforts?.contains(.none) ?? true,
                    label
                )
            }
        }
    }

    func testOnlyExactIDsAreFullySupported() {
        for (provider, models) in Self.added {
            for expected in models {
                let label = "\(provider) \(expected.id)"
                XCTAssertTrue(JinModelSupport.isFullySupported(providerType: provider, modelID: expected.id), label)
                XCTAssertNil(ModelCatalog.entry(for: expected.id + "-custom", provider: provider), label)
            }
        }
    }

    func testVertexHeliumForCyberBehavesLikeHelium() {
        let id = "gemini-helium-cyber-permissive"
        let support = VertexAIModelSupport()
        XCTAssertTrue(support.knownModels.contains { $0.id == id })
        XCTAssertTrue(support.supportsThinkingLevel(id))
        XCTAssertFalse(support.supportsThinkingBudget(id))
        XCTAssertEqual(GeminiModelConstants.mapEffortToThinkingLevel(.minimal, for: .vertexai, modelID: id), "MINIMAL")
        XCTAssertEqual(GeminiModelConstants.mapEffortToThinkingLevel(.xhigh, for: .vertexai, modelID: id), "XHIGH")
        XCTAssertFalse(GeminiModelConstants.supportsCustomSamplingParameters(id))
        XCTAssertFalse(GeminiModelConstants.supportsExplicitContextCaching(id))
        XCTAssertTrue(GeminiModelConstants.supportsVertexNativePDF(id))
        XCTAssertTrue(ModelCapabilityRegistry.supportsWebSearch(for: .vertexai, modelID: id))
        XCTAssertTrue(ModelCapabilityRegistry.supportsCodeExecution(for: .vertexai, modelID: id))
        // Allowlisted, and not served by the Gemini API.
        XCTAssertFalse(ModelCatalog.seededModels(for: .vertexai).contains { $0.id == id })
        XCTAssertNil(ModelCatalog.entry(for: id, provider: .gemini))
    }

    func testMorphFetchOffersTheNewModels() async throws {
        let config = ProviderConfig(id: "morph", name: "Morph", type: .morphllm)
        let fetched = Set(try await MorphLLMAdapter(providerConfig: config, apiKey: "test-key").fetchAvailableModels().map(\.id))
        XCTAssertTrue(fetched.isSuperset(of: ["morph-glm54", "morph-glm54-fast", "morph-kimik31", "morph-kimik31-fast"]))
    }

    func testOpenRouterVideoModelOptions() {
        typealias Support = OpenRouterVideoModelSupport
        for id in ["bytedance/seedance-2.6-flash", "tbc/mischief-2"] {
            XCTAssertEqual(ModelCatalog.entry(for: id, provider: .openrouter)?.capabilities, [.videoGeneration], id)
            XCTAssertTrue(JinModelSupport.isFullySupported(providerType: .openrouter, modelID: id), id)
            XCTAssertTrue(Support.supportsAudio(for: id), id)
        }
        let seedance = "bytedance/seedance-2.6-flash"
        XCTAssertEqual(Support.supportedDurations(for: seedance), [-1] + Array(4...30))
        XCTAssertEqual(Support.supportedResolutions(for: seedance), [.res720p, .res1080p])
        XCTAssertFalse(Support.supportedAspectRatios(for: seedance).contains(.ratio9x21))
        XCTAssertTrue(Support.supportsWatermark(for: seedance))
        XCTAssertEqual(Support.providerPassthroughSlug(for: seedance), "seed")

        let mischief = "tbc/mischief-2"
        XCTAssertEqual(Support.supportedDurations(for: mischief), [5, 10, 15])
        XCTAssertEqual(Support.supportedResolutions(for: mischief), [.res768p])
        XCTAssertEqual(Support.supportedAspectRatios(for: mischief), [.ratio16x9, .ratio9x16])
        XCTAssertFalse(Support.supportsWatermark(for: mischief))
        XCTAssertNil(Support.providerPassthroughSlug(for: mischief))
    }
}
