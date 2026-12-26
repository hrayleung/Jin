import XCTest
@testable import Jin

/// What Jin sends for the models in `December26ModelSupportTests`. Every request also carries
/// sampling settings saved for an earlier model, because those outlive a model switch.
final class December26ModelRequestTests: ModelRequestTestCase {
    func testOpenRouter() async throws {
        try await assertEffort(.nested, .openrouter, "moonshotai/kimi-k3.2-flash", [(atMax, "max"), (off, "low")])
        for id in ["tencent/hy4.1-flash", "tencent/hy4.1-flash:tee"] {
            try await assertEffort(.nested, .openrouter, id, [(atMax, "high"), (off, "none")])
        }
        try await assertEffort(.nested, .openrouter, "particle-ai/particle-1:free", [(atMax, "max"), (off, "none")])
        for id in [
            "moonshotai/kimi-k3.2-flash", "tencent/hy4.1-flash", "tencent/hy4.1-flash:tee", "particle-ai/particle-1:free",
        ] {
            try await assertSampling(.openrouter, id, temperature: true, topP: true)
        }
    }

    func testVercelNeverSendsTopP() async throws {
        for (id, highest, lowest) in [
            ("moonshotai/kimi-k3.2-flash", "max", "low"),
            ("tencent/hy4.1-flash", "high", "none"),
            ("upstage/solar-mini-4.5", "max", "none"),
        ] {
            try await assertEffort(.nested, .vercelAIGateway, id, [(atMax, highest), (off, lowest)])
            try await assertSampling(.vercelAIGateway, id, temperature: true, topP: false)
        }
    }

    func testOpenCodeGoKimiK32FlashDefaultsToHighAndSendsNoSampling() async throws {
        let id = "kimi-k3.2-flash"
        try await assertEffort(.flat, .opencodeGo, id, [(atMax, "max"), (on, "high"), (off, "low"), (nil, "high")])
        for id in [id, "minimax-m4"] {
            try await assertSampling(.opencodeGo, id, temperature: false, topP: false)
        }
        var controls = saved(atMax)
        controls.providerSpecific = ["temperature": AnyCodable(0.2), "top_p": AnyCodable(0.3)]
        let request = try await request(.opencodeGo, id, controls)
        XCTAssertNil(try json(request)["temperature"])
        XCTAssertNil(try json(request)["top_p"])
        XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/inference/go/openai/v1/chat/completions")
    }

    func testOpenCodeGoSubQSavantUsesTheDocumentedResponsesEndpoint() async throws {
        let adapter = OpenAIAdapter(
            providerConfig: ProviderConfig(
                id: "go", name: "OpenCode Go", type: .opencodeGo, baseURL: OpenCodeGoAdapter.hardcodedBaseURL
            ),
            apiKey: "test-key"
        )
        for id in ["subq-savant-1.4", "subq-savant-1.5"] {
            XCTAssertTrue(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint(id), id)
            let request = try await adapter.buildRequest(
                messages: [], modelID: id, controls: saved(atMax), tools: [], streaming: true
            )
            let body = try json(request)
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/inference/go/openai/v1/responses", id)
            XCTAssertEqual((body["reasoning"] as? [String: Any])?["effort"] as? String, "max", id)
            XCTAssertNil(body["temperature"], id)
            XCTAssertNil(body["top_p"], id)
        }
        let luna = try await adapter.buildRequest(
            messages: [], modelID: "gpt-6-luna", controls: .init(), tools: [], streaming: true
        )
        XCTAssertEqual(luna.url?.absoluteString, "https://opencode.ai/zen/go/v1/responses")
    }

    func testDeepInfra() async throws {
        try await assertEffort(.nested, .deepinfra, "zai-org/GLM-5.4", [(atMax, "max"), (off, "low")])
        for id in ["tencent/Hy4.1-flash", "inclusionAI/Ling-3.3-flash"] {
            try await assertToggle(.deepinfra, id)
        }
    }

    func testFireworksOffNeverLeavesTheModelsBand() async throws {
        for id in ["accounts/fireworks/models/glm-5p4", "accounts/fireworks/routers/glm-5p3-flash-ultrafast"] {
            try await assertEffort(.flat, .fireworks, id, [(atMax, "max"), (on, nil), (off, "low")])
        }
        try await assertEffort(.flat, .fireworks, "accounts/fireworks/models/hy4p1-flash", [(on, nil), (off, "none")])
    }

    func testDatabricksUnityModels() async throws {
        for id in ["system.ai.claude-opus-5-6", "system.ai.claude-sonnet-5-6"] {
            try await assertEffort(.flat, .databricks, id, [(atMax, nil), (off, nil), (nil, nil)])
        }
        let minimal = ReasoningControls(enabled: true, effort: .minimal)
        try await assertEffort(
            .flat, .databricks, "system.ai.gemini-helium", [(atMax, "high"), (minimal, "minimal"), (off, nil)]
        )
        // A model without `minimal` in its band still gets `low`.
        try await assertEffort(.flat, .databricks, "system.ai.gemini-4-carbon", [(minimal, "low")])

        for id in ["system.ai.claude-opus-5-6", "system.ai.claude-sonnet-5-6", "system.ai.gemini-helium"] {
            try await assertSampling(.databricks, id, temperature: false, topP: false)
            let request = try await request(.databricks, id, .init())
            XCTAssertEqual(request.url?.path, "/ai-gateway/mlflow/v1/chat/completions", id)
        }
    }

    func testMorphStaysInsideEachModelsBand() async throws {
        for (id, highest) in [
            ("morph-glm54", "max"), ("morph-glm54-fast", "max"), ("morph-kimik31", "max"), ("morph-kimik31-fast", "high"),
        ] {
            try await assertEffort(.nested, .morphllm, id, [(atMax, highest), (off, "none")])
        }
        for id in ["morph-kimik31", "morph-kimik31-fast"] {
            try await assertSampling(.morphllm, id, temperature: false, topP: false)
        }
        try await assertSampling(.morphllm, "morph-glm54", temperature: true, topP: true)
    }

    func testOMPPass() async throws {
        for id in ["anthropic/claude-opus-5-6", "anthropic/claude-sonnet-5-6"] {
            for reasoning in [atMax, off, nil] {
                let request = try await request(.ompPass, id, saved(reasoning))
                let body = try json(request)
                XCTAssertEqual(request.url?.path, "/v1/messages", id)
                XCTAssertEqual((body["thinking"] as? [String: Any])?["type"] as? String, "adaptive", id)
                XCTAssertEqual(
                    (body["output_config"] as? [String: String])?["effort"], reasoning?.effort?.rawValue, id
                )
                XCTAssertNil(body["temperature"], id)
                XCTAssertNil(body["top_p"], id)
            }
        }
        let glimmer = "meta/muse-glimmer-1.5"
        try await assertEffort(.flat, .ompPass, glimmer, [(atMax, "xhigh"), (off, "low")])
        let request = try await request(.ompPass, glimmer, saved(atMax))
        XCTAssertEqual(request.url?.path, "/v1/chat/completions")
    }
}
