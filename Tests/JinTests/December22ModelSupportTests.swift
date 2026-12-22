import XCTest
@testable import Jin

private let lowToHigh: [ReasoningEffort] = [.low, .medium, .high]
private let lowToXHigh: [ReasoningEffort] = [.low, .medium, .high, .xhigh]
private let lowToMax: [ReasoningEffort] = [.low, .medium, .high, .xhigh, .max]
private let noneToMax: [ReasoningEffort] = [.none, .low, .medium, .high, .xhigh, .max]
private let minimalToXHigh: [ReasoningEffort] = [.minimal, .low, .medium, .high, .xhigh]
private let minimalToMax: [ReasoningEffort] = [.minimal, .low, .medium, .high, .xhigh, .max]
private let everyEffort: [ReasoningEffort] = [.none, .minimal, .low, .medium, .high, .xhigh, .max]
private let lowHighMax: [ReasoningEffort] = [.low, .high, .max]
private let noneLowHighMax: [ReasoningEffort] = [.none, .low, .high, .max]

private extension ModelCapability {
    static let chat: ModelCapability = [.streaming, .toolCalling, .vision, .reasoning, .promptCaching]
    static let textChat: ModelCapability = [.streaming, .toolCalling, .reasoning, .promptCaching]
    static let uncachedChat: ModelCapability = [.streaming, .toolCalling, .vision, .reasoning]
}

private extension ModelReasoningConfig {
    static let toggle = ModelReasoningConfig(type: .toggle)

    static func effort(_ defaultEffort: ReasoningEffort?, _ efforts: [ReasoningEffort]) -> ModelReasoningConfig {
        ModelReasoningConfig(type: .effort, defaultEffort: defaultEffort, supportedEfforts: efforts)
    }
}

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

    /// Off is a real choice only for an on/off model or one that accepts `none`.
    var bandOffersOff: Bool {
        reasoning?.type == .toggle || reasoning?.supportedEfforts?.contains(.none) == true
    }
}

/// Models released or newly hosted since the December 19 census. Values come from each
/// host's documentation or live model list, read on 2026-12-22.
final class December22ModelSupportTests: XCTestCase {
    private static let added: [(provider: ProviderType, models: [ExpectedModel])] = [
        (.anthropic, [
            .init("claude-opus-5-6", 1_000_000, 128_000, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution], .effort(.medium, lowToMax)),
            .init("claude-sonnet-5-6", 1_000_000, 128_000, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution], .effort(.medium, lowToMax)),
        ]),
        (.openai, [
            .init("gpt-6.2-cyber", 1_050_000, 128_000, [.reasoning, .promptCaching], nil),
            .init("gpt-6-cyber", 1_050_000, 128_000, [.streaming, .toolCalling, .vision, .reasoning, .promptCaching, .nativePDF, .codeExecution], nil),
        ]),
        (.openrouter, [
            .init("anthropic/claude-opus-5.6", 1_000_000, 128_000, .chat, .effort(.medium, lowToMax)),
            .init("anthropic/claude-sonnet-5.6", 1_000_000, 128_000, .chat, .effort(.medium, lowToMax)),
            .init("subquadratic/subq-savant-1.5", 4_194_304, 32_768, .chat, .effort(.high, minimalToMax)),
            .init("prime-intellect/intellect-4", 1_048_576, 131_072, .textChat, .effort(.max, lowHighMax)),
            .init("prime-intellect/intellect-4:free", 1_048_576, 131_072, [.streaming, .toolCalling, .reasoning], .effort(.max, lowHighMax)),
            .init("meta/muse-glimmer-1.5", 1_048_576, 943_718, .chat, .effort(.medium, lowToXHigh)),
            .init("meta/muse-ember-1.1", 1_048_576, 943_718, [.streaming, .toolCalling, .vision, .audio, .reasoning, .promptCaching], .effort(.max, minimalToMax)),
            .init("inclusionai/ling-3.2-air", 262_144, 32_768, .chat, .toggle),
            .init("inclusionai/ling-3.2-flash", 262_144, 235_929, .chat, .toggle),
            .init("baidu/ernie-5.5-flash-preview", 1_024_000, 921_600, .textChat, .effort(.high, [.none, .low, .medium, .high])),
            .init("kt/midm-k-3.0-pro", 261_795, 235_615, .textChat, .toggle),
            .init("motif-technologies/motif-3", 262_144, 235_929, .textChat, .toggle),
            .init("particle-ai/particle-1", 1_048_576, 943_718, .chat, .effort(.high, everyEffort)),
            .init("prism-ml/ternary-bonsai-2-9b", 262_144, 65_536, .chat, .toggle),
            .init("qwen/qwen3.8-max-0902", 1_000_000, 131_072, .chat, .effort(.xhigh, minimalToXHigh)),
            .init("moonshotai/kimi-k3.1-pro:tee", 1_048_576, 943_718, .chat, .effort(.max, noneLowHighMax)),
            .init("~moonshotai/kimi-pro-latest:tee", 1_048_576, 943_718, .chat, .effort(.max, noneLowHighMax)),
            .init("thinkingmachines/inkling-2-small:tee", 524_288, 471_859, .chat, .effort(.high, [.minimal, .low, .medium, .high, .max])),
            .init("thinkingmachines/inkling-2-mini:tee", 262_144, 65_536, .chat, .effort(.high, [.none, .minimal, .low, .medium, .high, .max])),
            .init("deepseek/deepseek-v4.1-flash-1017:tee", 1_048_576, 943_718, .chat, .effort(.high, noneLowHighMax)),
            .init("~deepseek/deepseek-flash-latest:tee", 1_048_576, 393_216, .chat, .effort(.high, noneLowHighMax)),
            .init("~anthropic/claude-fable-latest", 1_000_000, 128_000, .chat, .effort(.high, lowToMax)),
            .init("anthropic/claude-mythos-5.2", 1_000_000, 128_000, .chat, .effort(.high, lowToMax)),
            .init("anthropic/claude-mythos-5.1", 1_000_000, 128_000, .chat, .effort(.high, lowToMax)),
            .init("anthropic/claude-mythos-5", 1_000_000, 128_000, .chat, .effort(.high, lowToMax)),
            .init("openai/gpt-6.2-cyber", 1_050_000, 128_000, [.streaming, .reasoning, .promptCaching], nil),
            .init("openai/gpt-5.6-cyber", 400_000, 128_000, .chat, .effort(.medium, noneToMax)),
        ]),
        (.vercelAIGateway, [
            .init("anthropic/claude-opus-5.6", 1_000_000, 128_000, .chat, .effort(.medium, lowToMax)),
            .init("anthropic/claude-sonnet-5.6", 1_000_000, 128_000, .chat, .effort(.medium, lowToMax)),
            .init("deepseek/deepseek-v4.1-flash-1214-ultrafast", 1_048_576, 1_048_576, .chat, .effort(.high, [.none, .low, .medium, .high, .max])),
            .init("deepseek/deepseek-v4.1-flash-fast", 1_048_576, 32_768, .chat, .effort(.high, [.none, .low, .medium, .high])),
            .init("subquadratic/subq-savant-1.5", 4_194_304, 4_194_304, .chat, .effort(.high, lowHighMax)),
            .init("meta/muse-glimmer-1.5", 1_048_576, 1_048_576, .chat, .effort(.medium, lowToXHigh)),
            .init("google/gemini-4-neon-fast", 1_000_000, 1_000_000, .chat, .effort(.high, lowToXHigh)),
            .init("particle/particle-1", 1_048_576, 1_048_576, .chat, .effort(.high, noneLowHighMax)),
            .init("openai/gpt-6.1-sol-fast", 1_050_000, 128_000, .chat, .effort(.medium, lowToMax)),
            .init("openai/gpt-6-astra-fast", 1_050_000, 128_000, .chat, .effort(.medium, lowToMax)),
            .init("zai/glm-5.3-fast", 1_048_576, 262_144, .textChat, .effort(.high, [.none, .low, .medium, .high])),
            .init("alibaba/qwen3.8-max-0902", 991_000, 128_000, .chat, .effort(.xhigh, [.low, .medium, .xhigh])),
            .init("quiverai/arrow-2", 131_072, 131_072, .chat, .effort(.medium, lowToXHigh)),
            .init("quiverai/arrow-2-telos", 131_072, 131_072, .chat, .effort(.medium, lowToXHigh)),
            .init("inclusionai/ling-3.0-flash-vl", 256_000, 32_000, .chat, .toggle),
            .init("inclusionai/ling-3.0-flash-sante", 256_000, 32_000, .textChat, .toggle),
            .init("anthropic/claude-opus-5.6-batch", 1_000_000, 128_000, .chat, .effort(.medium, lowToMax)),
            .init("anthropic/claude-sonnet-5.6-batch", 1_000_000, 128_000, .chat, .effort(.medium, lowToMax)),
        ]),
        (.cloudflareAIGateway, [
            .init("anthropic/claude-opus-5.6", 1_000_000, 128_000, .chat, .effort(.medium, lowToMax)),
            .init("anthropic/claude-sonnet-5.6", 1_000_000, 128_000, .chat, .effort(.medium, lowToMax)),
            .init("@cf/deepseek-ai/deepseek-v4.1-flash-1214", 1_048_576, nil, .chat, .effort(.high, noneLowHighMax)),
            .init("deepseek-ai/deepseek-v4.1-flash-1017", 1_000_000, 384_000, .chat, .effort(.high, noneLowHighMax)),
            .init("fireworks/ember-1", 1_040_000, 131_072, .chat, .effort(.high, noneLowHighMax)),
            .init("particle/particle-1", 1_048_576, 131_072, .chat, .effort(.high, noneLowHighMax)),
            .init("google/gemini-helium", 1_048_576, 65_536, .chat, .effort(.high, minimalToXHigh)),
            .init("google-ai-studio/gemini-helium", 1_048_576, 65_536, .chat, .effort(.high, minimalToXHigh)),
            .init("google-vertex-ai/google/gemini-helium", 1_048_576, 65_536, .chat, .effort(.high, minimalToXHigh)),
            .init("google/gemini-4-neon", 1_048_576, 65_536, .chat, .effort(.high, lowToXHigh)),
            .init("google-ai-studio/gemini-4-neon", 1_048_576, 65_536, .chat, .effort(.high, lowToXHigh)),
            .init("google-vertex-ai/google/gemini-4-neon", 1_048_576, 65_536, .chat, .effort(.high, lowToXHigh)),
            .init("google/gemini-4-hydrogen", 1_048_576, 65_536, .chat, .effort(.high, lowToXHigh)),
            .init("google/gemini-4-argon", 1_048_576, 65_536, .chat, .effort(.medium, lowToHigh)),
            .init("openai/gpt-6.2-astra", 1_050_000, 128_000, [.streaming, .vision, .reasoning, .promptCaching], .effort(.medium, lowToMax)),
            .init("openai/gpt-6.2-sol", 1_050_000, 128_000, [.streaming, .vision, .reasoning, .promptCaching], .effort(.medium, lowToMax)),
            .init("openai/gpt-6-astra", 1_050_000, 128_000, [.streaming, .vision, .reasoning, .promptCaching], .effort(.medium, lowToMax)),
            .init("openai/gpt-6.1-terra", 1_050_000, 128_000, [.streaming, .vision, .reasoning, .promptCaching], .effort(.medium, noneToMax)),
            .init("moonshotai/kimi-k3.1-pro", 1_048_576, 1_048_576, .chat, .effort(.max, lowHighMax)),
            .init("moonshotai/kimi-k3.1-pro-highspeed", 1_048_576, 1_048_576, .chat, .effort(.max, lowHighMax)),
            .init("z-ai/glm-5.3-flash", 1_000_000, 131_072, .chat, .effort(.max, lowHighMax)),
            .init("xiaomi/mimo-v2.6-pro", 1_048_576, 131_072, .textChat, nil),
        ]),
        (.router, [
            .init("claude-opus-5-6", 1_000_000, 128_000, .chat, .effort(.medium, minimalToMax)),
            .init("claude-sonnet-5-6", 1_000_000, 128_000, .chat, .effort(.medium, minimalToMax)),
            .init("gemini-helium", 1_000_000, 65_536, .chat, .effort(.high, minimalToXHigh)),
            .init("gemini-4-hydrogen", 1_000_000, 65_536, .chat, .effort(.high, lowToXHigh)),
            .init("gemini-4-carbon", 1_048_576, 32_768, .chat, .effort(.medium, lowToHigh)),
            .init("muse-ember-1.1", 1_048_576, 524_288, .chat, .effort(.max, minimalToMax)),
            .init("muse-spark-1.3", 1_048_576, 1_048_576, .chat, .effort(.medium, minimalToMax)),
            .init("muse-wonder-1.0", 1_048_576, 1_048_576, .chat, .effort(.medium, minimalToMax)),
            .init("glm-5p4", 1_048_576, 262_144, .chat, .effort(.high, lowHighMax)),
            .init("deepseek-v4.1-flash-1214", 1_048_576, 262_000, .chat, .effort(.high, everyEffort)),
            .init("kimi-k3.1-pro", 1_000_000, 262_144, .chat, .effort(.max, everyEffort)),
        ]),
        (.databricks, [
            .init("databricks-deepseek-v4-1-flash-1214", 1_048_576, 384_000, .uncachedChat, .effort(.max, [.none, .low, .high, .xhigh, .max])),
            .init("system.ai.deepseek-v4-1-flash-1214", 1_048_576, 384_000, .uncachedChat, .effort(.max, [.none, .low, .high, .xhigh, .max])),
            .init("databricks-deepseek-v4-1-flash-1214-fast", 1_048_576, 393_216, .uncachedChat, .effort(.max, [.none, .low, .high, .xhigh, .max])),
            .init("system.ai.deepseek-v4-1-flash-1214-fast", 1_048_576, 393_216, .uncachedChat, .effort(.max, [.none, .low, .high, .xhigh, .max])),
            .init("databricks-deepseek-v4-1-flash-1017-fast", 1_048_576, 384_000, .uncachedChat, .effort(.max, [.none, .low, .high, .xhigh, .max])),
            .init("system.ai.deepseek-v4-1-flash-1017-fast", 1_048_576, 384_000, .uncachedChat, .effort(.max, [.none, .low, .high, .xhigh, .max])),
            .init("databricks-glm-5-4", 1_048_576, 262_144, .uncachedChat, .effort(.high, lowHighMax)),
            .init("system.ai.glm-5-4", 1_048_576, 262_144, .uncachedChat, .effort(.high, lowHighMax)),
            .init("system.ai.gpt-6-3-astra", 1_050_000, 128_000, .uncachedChat, .effort(nil, lowToMax)),
            .init("system.ai.gemini-4-carbon", 1_048_576, 65_536, .uncachedChat, .effort(.medium, lowToHigh)),
            .init("system.ai.claude-fable-5-2", 1_000_000, 128_000, [.streaming, .toolCalling, .vision], nil),
        ]),
        (.fireworks, [
            .init("accounts/fireworks/models/qwen4-max", 262_144, 262_144, .chat, .effort(nil, [.none, .low, .high, .xhigh])),
            .init("accounts/fireworks/routers/qwen4-max-spot", 262_144, 262_144, .chat, .effort(nil, [.none, .low, .high, .xhigh])),
            .init("accounts/fireworks/models/ultramarine-1-flash", 1_048_576, 131_072, [.streaming, .vision, .reasoning, .promptCaching], .effort(nil, lowHighMax)),
            .init("accounts/fireworks/models/ultramarine-1-flash-us", 1_048_576, 131_072, [.streaming, .vision, .reasoning, .promptCaching], .effort(nil, lowHighMax)),
        ]),
        (.opencodeGo, [
            .init("glm-5.3-fast", 1_000_000, 131_072, .textChat, .effort(.max, lowHighMax)),
            .init("kimi-k3.1-pro-fast", 1_048_576, 1_048_576, .chat, .effort(.max, lowHighMax)),
            .init("longcat-2.5", 1_000_000, 262_144, .chat, nil),
        ]),
        (.deepinfra, [
            .init("meta-models/Muse-Glimmer-1.5-30B", 1_048_576, nil, .chat, .effort(.xhigh, lowToXHigh)),
            .init("inclusionAI/Ling-3.2-flash", 262_144, nil, .chat, .toggle),
        ]),
        (.together, [
            .init("tencent/Hy4", 1_048_576, 65_536, .chat, .toggle),
            .init("ricursive-ai/Ripple-65B-Preview", 131_072, 131_072, .textChat, nil),
        ]),
        (.sambanova, [
            .init("GLM-5.3", 1_048_576, 1_048_576, .textChat, .effort(.max, lowHighMax)),
            .init("MiniMax-M3.1-Flash", 1_048_576, 1_048_576, .chat, .effort(.max, lowToMax)),
        ]),
        (.cerebras, [
            .init("inkling-2-small", 262_144, 40_960, .chat, .effort(.high, everyEffort)),
        ]),
        (.zyphra, [
            .init("zai-org/GLM-5.3-Flash", 1_048_576, 131_072, .chat, .effort(.max, lowHighMax)),
        ]),
        (.subq, [
            .init("subq-savant-1.5", 4_194_304, 4_194_304, [.streaming, .toolCalling, .vision, .nativePDF, .reasoning, .promptCaching], .effort(.high, lowHighMax)),
        ]),
        (.kimiForCoding, [
            .init("k3.2-flash", 1_048_576, 262_144, .uncachedChat, .effort(.high, lowHighMax)),
        ]),
    ]

    /// Listed for reference only: approval-gated, or served only through a batch API.
    private static let catalogOnly: [ProviderType: Set<String>] = [
        .openai: ["gpt-6.2-cyber", "gpt-6-cyber"],
        .openrouter: ["openai/gpt-6.2-cyber", "openai/gpt-5.6-cyber"],
        .vercelAIGateway: ["anthropic/claude-opus-5.6-batch", "anthropic/claude-sonnet-5.6-batch"],
        .databricks: ["system.ai.claude-fable-5-2"],
    ]

    /// Rows saved by an older Jin carry stale limits. The catalog has to win over them.
    func testSavedModelsResolveToTheDocumentedMetadata() {
        for (provider, models) in Self.added {
            for expected in models {
                let label = "\(provider) \(expected.id)"
                let saved = ModelInfo(id: expected.id, name: expected.id, contextWindow: 8_192)
                let resolved = ModelSettingsResolver.resolve(model: saved, providerType: provider)
                XCTAssertEqual(resolved.modelType, .chat, label)
                XCTAssertEqual(resolved.contextWindow, expected.contextWindow, label)
                XCTAssertEqual(resolved.maxOutputTokens, expected.maxOutputTokens, label)
                XCTAssertEqual(resolved.capabilities, expected.capabilities, label)
                XCTAssertEqual(resolved.reasoningConfig, expected.reasoning, label)
            }
        }
    }

    func testReasoningBandsAndOffFollowTheDocumentedBand() {
        // Vercel lists an on/off switch for this model next to its effort band.
        let separateToggle = "alibaba/qwen3.8-max-0902"

        for (provider, models) in Self.added {
            for expected in models {
                guard let reasoning = expected.reasoning,
                      Self.catalogOnly[provider]?.contains(expected.id) != true else { continue }
                let label = "\(provider) \(expected.id)"
                if let efforts = reasoning.supportedEfforts {
                    XCTAssertEqual(
                        ModelCapabilityRegistry.supportedReasoningEfforts(for: provider, modelID: expected.id),
                        efforts,
                        label
                    )
                }
                XCTAssertEqual(
                    ModelSettingsResolver.defaultReasoningCanDisable(for: provider, modelID: expected.id),
                    expected.bandOffersOff || expected.id == separateToggle,
                    label
                )
            }
        }
    }

    func testOnlyExactSupportedIDsAreFullySupported() {
        for (provider, models) in Self.added {
            for expected in models {
                let label = "\(provider) \(expected.id)"
                XCTAssertEqual(
                    JinModelSupport.isFullySupported(providerType: provider, modelID: expected.id),
                    Self.catalogOnly[provider]?.contains(expected.id) != true,
                    label
                )
                XCTAssertNil(ModelCatalog.entry(for: expected.id + "-custom", provider: provider), label)
            }
        }
    }

    /// These three providers seed every current model they serve.
    func testSeededModels() {
        let expected: [ProviderType: [String]] = [
            .anthropic: ["claude-opus-5-6", "claude-sonnet-5-6"],
            .kimiForCoding: ["k3.2-flash"],
            .zyphra: ["zai-org/GLM-5.3-Flash"],
        ]
        for (provider, models) in Self.added {
            let seeded = Set(ModelCatalog.seededModels(for: provider).map(\.id))
            XCTAssertEqual(models.map(\.id).filter(seeded.contains), expected[provider] ?? [], "\(provider)")
        }
    }
}
