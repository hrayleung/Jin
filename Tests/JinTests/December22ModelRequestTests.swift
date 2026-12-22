import XCTest
@testable import Jin

private let atMax = ReasoningControls(enabled: true, effort: .max)
/// What an on/off-only model stores when reasoning is on.
private let on = ReasoningControls(enabled: true)
private let off = ReasoningControls(enabled: false)

/// What Jin sends for the models in `December22ModelSupportTests`. Every request also carries
/// sampling settings saved for an earlier model, because those outlive a model switch.
final class December22ModelRequestTests: XCTestCase {
    private enum EffortField {
        /// `reasoning_effort: "high"`
        case flat
        /// `reasoning: {effort: "high"}`
        case nested
    }

    // MARK: - Native APIs

    func testClaude56AlwaysThinksAndDropsStaleThinkingBlocks() async throws {
        for id in ["claude-opus-5-6", "claude-sonnet-5-6"] {
            for reasoning in [atMax, on, off, nil] {
                var controls = saved(reasoning)
                controls.anthropicSpeed = .fast
                controls.providerSpecific = ["thinking": AnyCodable(["type": "enabled", "budget_tokens": 2_048])]
                let request = try await request(.anthropic, id, controls)
                let body = try json(request)
                let thinking = try XCTUnwrap(body["thinking"] as? [String: Any], id)
                XCTAssertEqual(thinking["type"] as? String, "adaptive", id)
                XCTAssertNil(thinking["budget_tokens"], id)
                XCTAssertEqual(
                    thinking["block_binding"] as? [String: String],
                    ["prefix_mismatch_behavior": "drop_block"],
                    id
                )
                XCTAssertEqual(
                    request.value(forHTTPHeaderField: "anthropic-beta"),
                    "thinking-binding-controls-2026-08-01",
                    id
                )
                XCTAssertEqual(
                    (body["output_config"] as? [String: String])?["effort"],
                    reasoning?.effort?.rawValue,
                    id
                )
                XCTAssertNil(body["temperature"], id)
                XCTAssertNil(body["top_p"], id)
                XCTAssertNil(body["speed"], "\(id) has no fast mode on the Claude API")
            }
        }
    }

    func testClaude56ToolSupport() {
        for id in ["claude-opus-5-6", "claude-sonnet-5-6"] {
            XCTAssertTrue(ModelCapabilityRegistry.supportsCodeExecution(for: .anthropic, modelID: id), id)
            for provider in [ProviderType.anthropic, .claudeManagedAgents] {
                XCTAssertTrue(ModelCapabilityRegistry.supportsWebSearchDynamicFiltering(for: provider, modelID: id), id)
            }
        }
    }

    /// Kimi rejects a request without `thinking`, and any temperature or top_p.
    func testKimiK32FlashAlwaysThinks() async throws {
        for (reasoning, effort) in [(atMax, "max"), (on, nil), (off, nil), (nil, nil)] as [(ReasoningControls?, String?)] {
            let body = try json(try await request(.kimiForCoding, "k3.2-flash", saved(reasoning)))
            XCTAssertEqual(body["thinking"] as? [String: String], ["type": "enabled"])
            XCTAssertEqual((body["output_config"] as? [String: String])?["effort"], effort)
            XCTAssertNil(body["temperature"])
            XCTAssertNil(body["top_p"])
        }
    }

    func testOpenAICyberModels() {
        for id in ["gpt-6-cyber", "gpt-6.2-cyber"] {
            XCTAssertFalse(supportsOpenAIResponsesSamplingParameters(modelID: id, reasoningEnabled: false), id)
        }
        XCTAssertTrue(ModelCapabilityRegistry.supportsCodeExecution(for: .openai, modelID: "gpt-6-cyber"))
        XCTAssertFalse(ModelCapabilityRegistry.supportsCodeExecution(for: .openai, modelID: "gpt-6.2-cyber"))
    }

    func testMistralLarge4StaysInsideItsAlwaysOnBand() async throws {
        for id in ["mistral-large-4", "mistral-large-4-0"] {
            try await assertEffort(.flat, .mistral, id, [(atMax, "high"), (on, "high"), (off, "low")])
        }
    }

    func testSubQSavant15AlwaysReasonsAtFixedTemperature() async throws {
        try await assertEffort(.flat, .subq, "subq-savant-1.5", [(atMax, "max"), (off, nil)])
        let body = try json(try await request(.subq, "subq-savant-1.5", saved(atMax)))
        XCTAssertNil(body["temperature"])
        XCTAssertEqual(body["top_p"] as? Double, 0.7)
    }

    // MARK: - Gateways

    func testRouterSendsOffOnlyToModelsThatAcceptNone() async throws {
        for id in ["deepseek-v4.1-flash-1214", "kimi-k3.1-pro"] {
            try await assertEffort(.nested, .router, id, [(atMax, "max"), (on, nil), (off, "none"), (nil, nil)])
        }
        for (id, highest) in [
            ("claude-opus-5-6", "max"), ("gemini-helium", "xhigh"), ("gemini-4-carbon", "high"),
            ("muse-ember-1.1", "max"), ("glm-5p4", "max"),
        ] {
            try await assertEffort(.nested, .router, id, [(atMax, highest), (off, nil)])
        }
    }

    func testRouterOmitsSamplingForClaude56AndGemini() async throws {
        for id in ["claude-opus-5-6", "claude-sonnet-5-6", "gemini-helium", "gemini-4-hydrogen", "gemini-4-carbon"] {
            try await assertSampling(.router, id, temperature: false, topP: false)
        }
        try await assertSampling(.router, "glm-5p4", temperature: true, topP: true)

        // Thinking can't be turned off, so a small limit always needs room for the thinking budget.
        let body = try json(try await request(.router, "claude-sonnet-5-6", .init(maxTokens: 100, reasoning: off)))
        XCTAssertEqual(body["max_output_tokens"] as? Int, 1_025)
    }

    func testOpenRouterReasoningAndSampling() async throws {
        for (id, highest, lowest) in [
            ("anthropic/claude-opus-5.6", "max", "low"),
            ("subquadratic/subq-savant-1.5", "max", "minimal"),
            ("prime-intellect/intellect-4", "max", "low"),
            ("meta/muse-glimmer-1.5", "xhigh", "low"),
            ("baidu/ernie-5.5-flash-preview", "high", "none"),
            ("particle-ai/particle-1", "max", "none"),
            ("~anthropic/claude-opus-latest", "max", "low"),
            ("~anthropic/claude-sonnet-latest", "max", "low"),
            ("~anthropic/claude-haiku-latest", "max", "none"),
            ("~openai/gpt-sol-latest", "max", "low"),
        ] {
            try await assertEffort(.nested, .openrouter, id, [(atMax, highest), (off, lowest)])
        }
        for id in ["inclusionai/ling-3.2-air", "inclusionai/ling-3.2-flash", "motif-technologies/motif-3"] {
            try await assertToggle(.openrouter, id)
        }
        for id in [
            "anthropic/claude-opus-5.6", "anthropic/claude-sonnet-5.6", "anthropic/claude-mythos-5.2",
            "~anthropic/claude-opus-latest", "~anthropic/claude-haiku-latest", "~anthropic/claude-fable-latest",
            "moonshotai/kimi-k3.1-pro:tee", "thinkingmachines/inkling-2-small:tee",
            "deepseek/deepseek-v4.1-flash-1017:tee", "subquadratic/subq-savant-1.5",
        ] {
            try await assertSampling(.openrouter, id, temperature: false, topP: false)
        }
        try await assertSampling(.openrouter, "prime-intellect/intellect-4", temperature: true, topP: true)
    }

    func testVercelReasoningAndSampling() async throws {
        for id in ["inclusionai/ling-3.0-flash-vl", "inclusionai/ling-3.0-flash-sante"] {
            try await assertToggle(.vercelAIGateway, id)
        }
        for (id, highest, lowest) in [
            ("anthropic/claude-opus-5.6", "max", "low"),
            ("openai/gpt-6.1-sol-fast", "max", "low"),
            ("google/gemini-4-neon-fast", "xhigh", "low"),
            ("deepseek/deepseek-v4.1-flash-fast", "high", "none"),
            ("alibaba/qwen3.8-max-0902", "xhigh", "none"),
        ] {
            try await assertEffort(.nested, .vercelAIGateway, id, [(atMax, highest), (off, lowest)])
        }
        for id in [
            "anthropic/claude-opus-5.6", "anthropic/claude-sonnet-5.6",
            "openai/gpt-6-astra-fast", "google/gemini-4-neon-fast",
        ] {
            try await assertSampling(.vercelAIGateway, id, temperature: false, topP: false)
        }
        for id in [
            "deepseek/deepseek-v4.1-flash-1214-ultrafast", "deepseek/deepseek-v4.1-flash-fast",
            "subquadratic/subq-savant-1.5", "meta/muse-glimmer-1.5", "particle/particle-1",
            "openai/gpt-6.1-sol-fast", "zai/glm-5.3-fast", "alibaba/qwen3.8-max-0902",
            "quiverai/arrow-2", "quiverai/arrow-2-telos",
            "inclusionai/ling-3.0-flash-vl", "inclusionai/ling-3.0-flash-sante",
        ] {
            try await assertSampling(.vercelAIGateway, id, temperature: true, topP: false)
        }
    }

    func testCloudflareSendsAFlatEffortWhereDocumented() async throws {
        for (id, highest, standard, lowest) in [
            ("@cf/deepseek-ai/deepseek-v4.1-flash-1214", "max", "high", "none"),
            ("deepseek-ai/deepseek-v4.1-flash-1017", "max", "high", "none"),
            ("fireworks/ember-1", "max", "high", "none"),
            ("particle/particle-1", "max", "high", "none"),
            ("google/gemini-helium", "xhigh", "high", "minimal"),
            ("google-ai-studio/gemini-4-neon", "xhigh", "high", "low"),
            ("google-vertex-ai/google/gemini-4-neon", "xhigh", "high", "low"),
            ("google/gemini-4-argon", "high", "medium", "low"),
            ("moonshotai/kimi-k3.1-pro", "max", "max", "low"),
            ("z-ai/glm-5.3-flash", "max", "max", "low"),
        ] {
            try await assertEffort(
                .flat, .cloudflareAIGateway, id, [(atMax, highest), (on, standard), (off, lowest)]
            )
        }
        try await assertEffort(.nested, .cloudflareAIGateway, "anthropic/claude-opus-5.6", [(atMax, "max"), (off, "low")])
        // MiMo publishes no effort control on this gateway.
        try await assertEffort(.flat, .cloudflareAIGateway, "xiaomi/mimo-v2.6-pro", [(atMax, nil), (off, nil)])

        for id in [
            "anthropic/claude-opus-5.6", "anthropic/claude-sonnet-5.6", "google/gemini-helium",
            "google/gemini-4-argon", "moonshotai/kimi-k3.1-pro", "moonshotai/kimi-k3.1-pro-highspeed",
        ] {
            try await assertSampling(.cloudflareAIGateway, id, temperature: false, topP: false)
        }
        try await assertSampling(.cloudflareAIGateway, "z-ai/glm-5.3-flash", temperature: true, topP: true)
    }

    func testCloudflareSendsOpenAIChatFieldsForGPT6() async throws {
        for (id, lowest) in [
            ("openai/gpt-6.2-astra", "low"), ("openai/gpt-6.2-sol", "low"),
            ("openai/gpt-6-astra", "low"), ("openai/gpt-6.1-terra", "none"),
        ] {
            try await assertEffort(.flat, .cloudflareAIGateway, id, [(atMax, "max"), (on, "medium"), (off, lowest)])
            try await assertSampling(.cloudflareAIGateway, id, temperature: false, topP: false)
            let body = try json(try await request(.cloudflareAIGateway, id, saved(atMax)))
            XCTAssertEqual(body["max_completion_tokens"] as? Int, 4_096, id)
            XCTAssertNil(body["max_tokens"], id)
        }
    }

    // MARK: - Model hosts

    func testDatabricksRoutesUnityModelsToTheirGateway() async throws {
        let host = "https://dbc-00000000-0000.cloud.databricks.com"
        for (id, path) in [
            ("system.ai.deepseek-v4-1-flash-1214", "/ai-gateway/mlflow/v1/chat/completions"),
            ("system.ai.glm-5-4", "/ai-gateway/mlflow/v1/chat/completions"),
            ("system.ai.gemini-4-carbon", "/ai-gateway/mlflow/v1/chat/completions"),
            ("system.ai.amazon-ergo-1-0", "/ai-gateway/mlflow/v1/chat/completions"),
            ("databricks-deepseek-v4-1-flash-1214", "/serving-endpoints/chat/completions"),
            ("databricks-glm-5-4", "/serving-endpoints/chat/completions"),
        ] {
            let request = try await request(.databricks, id, .init())
            XCTAssertEqual(request.url?.absoluteString, host + path, id)
            XCTAssertEqual(try json(request)["model"] as? String, id)
        }
        XCTAssertEqual(
            ModelCapabilityRegistry.requestShape(for: .databricks, modelID: "system.ai.gpt-6-3-astra"),
            .openAIResponses
        )
    }

    func testDatabricksReasoningAndSampling() async throws {
        for id in ["system.ai.deepseek-v4-1-flash-1214", "databricks-deepseek-v4-1-flash-1214-fast"] {
            try await assertEffort(.flat, .databricks, id, [(atMax, "max"), (off, "none")])
        }
        for (id, highest) in [("system.ai.glm-5-4", "max"), ("system.ai.gemini-4-carbon", "high")] {
            try await assertEffort(.flat, .databricks, id, [(atMax, highest), (off, nil)])
        }
        for id in ["system.ai.gemini-4-carbon", "system.ai.gemini-4-neon", "databricks-gemini-4-argon"] {
            try await assertSampling(.databricks, id, temperature: false, topP: false)
        }
        try await assertSampling(.databricks, "system.ai.glm-5-4", temperature: true, topP: true)
    }

    func testFireworksOffNeverLeavesTheModelsBand() async throws {
        for id in ["accounts/fireworks/models/qwen4-max", "accounts/fireworks/routers/qwen4-max-spot"] {
            try await assertEffort(.flat, .fireworks, id, [(atMax, "xhigh"), (on, nil), (off, "none")])
        }
        for id in ["accounts/fireworks/models/ultramarine-1-flash", "accounts/fireworks/models/ultramarine-1-flash-us"] {
            try await assertEffort(.flat, .fireworks, id, [(atMax, "max"), (on, nil), (off, "low")])
        }
        // An on/off-only model must not be told `none` when reasoning is on.
        try await assertEffort(.flat, .fireworks, "accounts/fireworks/models/hy4-flash", [(on, nil), (off, "none")])
    }

    func testOpenCodeGoFastModelsAndLongCat() async throws {
        for id in ["glm-5.3-fast", "kimi-k3.1-pro-fast"] {
            try await assertEffort(.flat, .opencodeGo, id, [(atMax, "max"), (on, "max"), (off, "low")])
        }
        try await assertEffort(.flat, .opencodeGo, "longcat-2.5", [(atMax, nil), (off, nil)])
        try await assertSampling(.opencodeGo, "glm-5.3-fast", temperature: true, topP: true)
        for id in ["kimi-k3.1-pro-fast", "longcat-2.5"] {
            try await assertSampling(.opencodeGo, id, temperature: false, topP: true)
        }
        for id in ["glm-5.3-fast", "kimi-k3.1-pro-fast", "longcat-2.5"] {
            let request = try await request(.opencodeGo, id, .init())
            XCTAssertEqual(
                request.url?.absoluteString,
                "https://opencode.ai/inference/go/openai/v1/chat/completions",
                id
            )
        }
    }

    func testDeepInfraAndTogetherReasoning() async throws {
        try await assertToggle(.deepinfra, "inclusionAI/Ling-3.2-flash")
        try await assertEffort(
            .nested, .deepinfra, "meta-models/Muse-Glimmer-1.5-30B", [(atMax, "xhigh"), (off, "low")]
        )
        try await assertToggle(.together, "tencent/Hy4")
        try await assertEffort(.flat, .together, "ricursive-ai/Ripple-65B-Preview", [(atMax, nil), (off, nil)])
    }

    func testZyphraRestoresThePublishedModelID() async throws {
        let request = try await request(.zyphra, "zai-org/glm-5.3-flash", saved(atMax))
        let body = try json(request)
        XCTAssertEqual(body["model"] as? String, "zai-org/GLM-5.3-Flash")
        XCTAssertEqual(body["reasoning_effort"] as? String, "max")
    }

    func testSambaNovaEffortAndVision() async throws {
        for id in ["GLM-5.3", "MiniMax-M3.1-Flash"] {
            try await assertEffort(.flat, .sambanova, id, [(atMax, "max"), (on, nil), (off, "low")])
        }
        for (id, sendsImage) in [("MiniMax-M3.1-Flash", true), ("gemma-4-31B-it", true), ("GLM-5.3", false)] {
            let body = try json(try await request(.sambanova, id, .init(), messages: [imageMessage("image/png")]))
            XCTAssertEqual(try sentImageURL(in: body) != nil, sendsImage, id)
        }
    }

    // MARK: - Cerebras

    func testCerebrasInklingReasoning() async throws {
        try await assertEffort(.flat, .cerebras, "inkling-2-small", [(atMax, "max"), (on, nil), (off, "none")])
        for (reasoning, format) in [(atMax, "parsed"), (off, nil)] {
            let body = try json(try await request(.cerebras, "inkling-2-small", saved(reasoning)))
            XCTAssertEqual(body["reasoning_format"] as? String, format)
            XCTAssertNil(body["disable_reasoning"])
        }
    }

    /// Inkling takes earlier thinking in `reasoning` and rejects GLM's `clear_thinking`.
    func testCerebrasInklingReplaysThinkingInItsOwnField() async throws {
        let history = [
            Message(role: .user, content: [.text("Hi")]),
            Message(role: .assistant, content: [.thinking(ThinkingBlock(text: "Greet them.")), .text("Hello")]),
            Message(role: .user, content: [.text("Again")]),
        ]
        var controls = GenerationControls(reasoning: atMax)
        controls.providerSpecific = ["clear_thinking": AnyCodable(false)]

        let inkling = try json(try await request(.cerebras, "inkling-2-small", controls, messages: history))
        XCTAssertNil(inkling["clear_thinking"])
        let inklingReply = try XCTUnwrap((inkling["messages"] as? [[String: Any]])?[1])
        XCTAssertEqual(inklingReply["reasoning"] as? String, "Greet them.")
        XCTAssertEqual(inklingReply["content"] as? String, "Hello")

        let glm = try json(try await request(.cerebras, "zai-glm-4.7", controls, messages: history))
        XCTAssertEqual(glm["clear_thinking"] as? Bool, false)
        let glmReply = try XCTUnwrap((glm["messages"] as? [[String: Any]])?[1])
        XCTAssertNil(glmReply["reasoning"])
        XCTAssertTrue(try XCTUnwrap(glmReply["content"] as? String).contains("Greet them."))
    }

    func testCerebrasSendsOnlyInlinePNGAndJPEGImages() async throws {
        for id in ["inkling-2-small", "qwen-3.8-27b"] {
            for type in ["image/png", "image/jpeg"] {
                let body = try json(try await request(.cerebras, id, .init(), messages: [imageMessage(type)]))
                XCTAssertEqual(try sentImageURL(in: body), "data:\(type);base64,AQI=", id)
            }
            let remote = ImageContent(mimeType: "image/png", url: URL(string: "https://example.com/image.png"))
            for message in [imageMessage("image/webp"), Message(role: .user, content: [.image(remote)])] {
                let body = try json(try await request(.cerebras, id, .init(), messages: [message]))
                XCTAssertNil(try sentImageURL(in: body), id)
                XCTAssertTrue(try serializedMessages(in: body).contains("Cerebras accepts only PNG and JPEG images"), id)
            }
        }

        let textOnly = try json(try await request(.cerebras, "gpt-oss-120b", .init(), messages: [imageMessage("image/png")]))
        XCTAssertNil(try sentImageURL(in: textOnly))
        XCTAssertTrue(try serializedMessages(in: textOnly).contains("this model does not support vision"))
    }

    // MARK: - Helpers

    private func saved(_ reasoning: ReasoningControls?) -> GenerationControls {
        GenerationControls(temperature: 0.4, maxTokens: 4_096, topP: 0.7, reasoning: reasoning)
    }

    private func assertEffort(
        _ field: EffortField, _ provider: ProviderType, _ id: String,
        _ expectations: [(ReasoningControls?, String?)],
        file: StaticString = #filePath, line: UInt = #line
    ) async throws {
        for (reasoning, expected) in expectations {
            let body = try json(try await request(provider, id, saved(reasoning)))
            let choice = reasoning.map { $0.enabled ? $0.effort?.rawValue ?? "on" : "off" } ?? "unset"
            let label = "\(provider) \(id), reasoning \(choice)"
            let nested = (body["reasoning"] as? [String: Any])?["effort"] as? String
            XCTAssertEqual(
                body["reasoning_effort"] as? String, field == .flat ? expected : nil, label, file: file, line: line
            )
            XCTAssertEqual(nested, field == .nested ? expected : nil, label, file: file, line: line)
        }
    }

    private func assertToggle(
        _ provider: ProviderType, _ id: String, file: StaticString = #filePath, line: UInt = #line
    ) async throws {
        for (reasoning, expected) in [(on, true), (off, false)] {
            let body = try json(try await request(provider, id, saved(reasoning)))
            let label = "\(provider) \(id), reasoning \(expected ? "on" : "off")"
            XCTAssertEqual(body["reasoning"] as? [String: Bool], ["enabled": expected], label, file: file, line: line)
            XCTAssertNil(body["reasoning_effort"], label, file: file, line: line)
        }
    }

    private func assertSampling(
        _ provider: ProviderType, _ id: String, temperature: Bool, topP: Bool,
        file: StaticString = #filePath, line: UInt = #line
    ) async throws {
        for reasoning in [atMax, off, nil] {
            let body = try json(try await request(provider, id, saved(reasoning)))
            let label = "\(provider) \(id)"
            XCTAssertEqual(body["temperature"] as? Double, temperature ? 0.4 : nil, label, file: file, line: line)
            XCTAssertEqual(body["top_p"] as? Double, topP ? 0.7 : nil, label, file: file, line: line)
        }
    }

    private func imageMessage(_ mimeType: String) -> Message {
        Message(role: .user, content: [.text("Look"), .image(ImageContent(mimeType: mimeType, data: Data([1, 2])))])
    }

    private func sentImageURL(in body: [String: Any]) throws -> String? {
        let message = try XCTUnwrap((body["messages"] as? [[String: Any]])?.first)
        let parts = message["content"] as? [[String: Any]] ?? []
        return parts.compactMap { ($0["image_url"] as? [String: Any])?["url"] as? String }.first
    }

    private func serializedMessages(in body: [String: Any]) throws -> String {
        let messages = try XCTUnwrap(body["messages"])
        return String(decoding: try JSONSerialization.data(withJSONObject: messages), as: UTF8.self)
    }

    private func json(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func request(
        _ provider: ProviderType, _ id: String, _ controls: GenerationControls, messages: [Message] = []
    ) async throws -> URLRequest {
        let config = ProviderConfig(
            id: provider.rawValue, name: provider.displayName, type: provider, baseURL: provider.defaultBaseURL
        )
        let key = "test-key"
        switch provider {
        case .anthropic, .kimiForCoding:
            return try await AnthropicAdapter(providerConfig: config, apiKey: key)
                .buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        case .router:
            return try await OpenAIAdapter(providerConfig: config, apiKey: key)
                .buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        case .openrouter:
            return try await OpenRouterAdapter(providerConfig: config, apiKey: key)
                .buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        case .databricks:
            return try await DatabricksAdapter(providerConfig: config, apiKey: key)
                .buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        case .fireworks:
            return try await FireworksAdapter(providerConfig: config, apiKey: key)
                .buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        case .opencodeGo:
            return try await OpenCodeGoAdapter(providerConfig: config, apiKey: key)
                .buildOpenAIRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        case .together:
            return try await TogetherAdapter(providerConfig: config, apiKey: key)
                .buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        case .sambanova:
            return try await SambaNovaAdapter(providerConfig: config, apiKey: key)
                .buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        case .cerebras:
            return try await CerebrasAdapter(providerConfig: config, apiKey: key)
                .buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        case .zyphra:
            return try await ZyphraAdapter(providerConfig: config, apiKey: key)
                .buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        case .subq:
            return try await SubQAdapter(providerConfig: config, apiKey: key)
                .buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        default:
            return try await OpenAICompatibleAdapter(providerConfig: config, apiKey: key)
                .buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        }
    }
}
