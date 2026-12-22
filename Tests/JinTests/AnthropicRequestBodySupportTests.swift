import XCTest
@testable import Jin

final class AnthropicRequestBodySupportTests: XCTestCase {
    func testApplySystemPromptAddsTextBlockWithCacheControl() throws {
        var body: [String: Any] = [:]

        AnthropicRequestBodySupport.applySystemPrompt(
            to: &body,
            from: [
                Message(role: .system, content: [.text("System rules")]),
                Message(role: .user, content: [.text("Hi")])
            ],
            cacheControl: ["type": "ephemeral", "ttl": "1h"]
        )

        let system = try XCTUnwrap(body["system"] as? [[String: Any]])
        XCTAssertEqual(system.count, 1)
        XCTAssertEqual(system[0]["type"] as? String, "text")
        XCTAssertEqual(system[0]["text"] as? String, "System rules")

        let cacheControl = try XCTUnwrap(system[0]["cache_control"] as? [String: Any])
        XCTAssertEqual(cacheControl["type"] as? String, "ephemeral")
        XCTAssertEqual(cacheControl["ttl"] as? String, "1h")
    }

    func testApplyThinkingConfigBuildsAdaptiveThinkingAndEffort() throws {
        var body: [String: Any] = [:]

        AnthropicRequestBodySupport.applyThinkingConfig(
            to: &body,
            controls: GenerationControls(
                reasoning: ReasoningControls(
                    enabled: true,
                    effort: .xhigh,
                    budgetTokens: 8192,
                    anthropicThinkingDisplay: .omitted
                )
            ),
            providerType: .anthropic,
            modelID: "claude-opus-4-7"
        )

        let thinking = try XCTUnwrap(body["thinking"] as? [String: Any])
        XCTAssertEqual(thinking["type"] as? String, "adaptive")
        XCTAssertEqual(thinking["display"] as? String, "omitted")
        XCTAssertNil(thinking["budget_tokens"])

        let outputConfig = try XCTUnwrap(body["output_config"] as? [String: Any])
        XCTAssertEqual(outputConfig["effort"] as? String, "xhigh")
    }

    func testApplyThinkingConfigForFable5UsesAdaptiveAndSummarizedDisplayNeverDisabled() throws {
        var body: [String: Any] = [:]

        AnthropicRequestBodySupport.applyThinkingConfig(
            to: &body,
            controls: GenerationControls(
                reasoning: ReasoningControls(enabled: true, effort: .high)
            ),
            providerType: .anthropic,
            modelID: "claude-fable-5"
        )

        let thinking = try XCTUnwrap(body["thinking"] as? [String: Any])
        XCTAssertEqual(thinking["type"] as? String, "adaptive")
        // Raw thinking is never returned on Fable 5; default display must be "summarized".
        XCTAssertEqual(thinking["display"] as? String, "summarized")
        XCTAssertNil(thinking["budget_tokens"])
        XCTAssertNotEqual(thinking["type"] as? String, "disabled")

        let outputConfig = try XCTUnwrap(body["output_config"] as? [String: Any])
        XCTAssertEqual(outputConfig["effort"] as? String, "high")
    }

    func testApplyThinkingConfigForSonnet5UsesAdaptiveAndSummarizedDisplayNeverDisabled() throws {
        var body: [String: Any] = [:]

        AnthropicRequestBodySupport.applyThinkingConfig(
            to: &body,
            controls: GenerationControls(
                reasoning: ReasoningControls(enabled: true, effort: .xhigh)
            ),
            providerType: .anthropic,
            modelID: "claude-sonnet-5"
        )

        let thinking = try XCTUnwrap(body["thinking"] as? [String: Any])
        XCTAssertEqual(thinking["type"] as? String, "adaptive")
        // Raw thinking is never returned on Sonnet 5; default display must be "summarized".
        XCTAssertEqual(thinking["display"] as? String, "summarized")
        XCTAssertNil(thinking["budget_tokens"])

        let outputConfig = try XCTUnwrap(body["output_config"] as? [String: Any])
        XCTAssertEqual(outputConfig["effort"] as? String, "xhigh")
    }

    func testApplyThinkingConfigForSonnet5DisabledOmitsThinkingAndSampling() throws {
        var body: [String: Any] = [:]

        // Sonnet 5 adaptive thinking is always on (model card). `{type: "disabled"}` must
        // not be sent — same omit-the-field path as Fable 5. Sampling params 400 too.
        AnthropicRequestBodySupport.applyThinkingConfig(
            to: &body,
            controls: GenerationControls(
                temperature: 0.4,
                topP: 0.8,
                reasoning: ReasoningControls(enabled: false)
            ),
            providerType: .anthropic,
            modelID: "claude-sonnet-5"
        )

        XCTAssertNil(body["thinking"], "Sonnet 5 must omit the thinking field — never send type=disabled")
        XCTAssertFalse(AnthropicModelLimits.requiresExplicitThinkingDisabled(for: "claude-sonnet-5"))
        XCTAssertNil(body["temperature"], "Sonnet 5 does not accept sampling params")
        XCTAssertNil(body["top_p"], "Sonnet 5 does not accept sampling params")
    }

    func testApplyThinkingConfigForSonnet5OmitsThinkingWhenReasoningNeverSet() throws {
        var body: [String: Any] = [:]

        // Regression: `controls.reasoning == nil` (a fresh conversation that never touched
        // reasoning controls) must NOT be treated as "explicitly disabled" — Sonnet 5 defaults
        // to adaptive-on when `thinking` is omitted, so sending `{type: "disabled"}` here would
        // silently kill the model's default reasoning for every untouched conversation.
        AnthropicRequestBodySupport.applyThinkingConfig(
            to: &body,
            controls: GenerationControls(),
            providerType: .anthropic,
            modelID: "claude-sonnet-5"
        )

        XCTAssertNil(body["thinking"], "Sonnet 5 must omit thinking (not send disabled) when no reasoning preference was ever set")
    }

    func testApplyThinkingConfigForSonnet5DropsLeftoverBudgetTokensFromPreviousModel() throws {
        var body: [String: Any] = [:]
        var controls = GenerationControls(
            reasoning: ReasoningControls(enabled: true, effort: .high, budgetTokens: 4096)
        )
        controls.providerSpecific["thinking"] = AnyCodable([
            "type": "enabled",
            "budget_tokens": 4096
        ] as [String: Any])

        AnthropicRequestBodySupport.applyThinkingConfig(
            to: &body,
            controls: controls,
            providerType: .anthropic,
            modelID: "claude-sonnet-5"
        )
        AnthropicRequestBodySupport.applyProviderSpecificOverrides(
            to: &body,
            controls: controls,
            modelID: "claude-sonnet-5",
            supportsDynamicFiltering: true
        )
        AnthropicRequestBodySupport.sanitizeAdaptiveThinking(in: &body, modelID: "claude-sonnet-5")

        let thinking = try XCTUnwrap(body["thinking"] as? [String: Any])
        XCTAssertEqual(thinking["type"] as? String, "adaptive")
        XCTAssertNil(thinking["budget_tokens"])
        XCTAssertNil(thinking["budgetTokens"])
    }

    func testSanitizeAdaptiveThinkingCoercesEnabledBudgetShapeOnPrefixedSonnet5ID() throws {
        var body: [String: Any] = [
            "thinking": [
                "type": "enabled",
                "budget_tokens": 2048
            ] as [String: Any]
        ]

        AnthropicRequestBodySupport.sanitizeAdaptiveThinking(
            in: &body,
            modelID: "anthropic/claude-sonnet-5"
        )

        let thinking = try XCTUnwrap(body["thinking"] as? [String: Any])
        XCTAssertEqual(thinking["type"] as? String, "adaptive")
        XCTAssertNil(thinking["budget_tokens"])
    }

    func testApplyThinkingConfigForFable5DisabledOmitsThinkingAndSampling() throws {
        var body: [String: Any] = [:]

        // Fable 5's adaptive thinking is always on and `thinking: {type: "disabled"}` 400s, so
        // the disabled path must omit the field entirely. Sampling params are also unsupported.
        AnthropicRequestBodySupport.applyThinkingConfig(
            to: &body,
            controls: GenerationControls(
                temperature: 0.4,
                topP: 0.8,
                reasoning: ReasoningControls(enabled: false)
            ),
            providerType: .anthropic,
            modelID: "claude-fable-5"
        )

        XCTAssertNil(body["thinking"], "Fable 5 must omit the thinking field — never send type=disabled")
        XCTAssertNil(body["temperature"], "Fable 5 does not accept sampling params")
        XCTAssertNil(body["top_p"], "Fable 5 does not accept sampling params")
    }

    func testApplyThinkingConfigForMimoAddsSamplingAndSimpleThinkingState() throws {
        var body: [String: Any] = [:]

        AnthropicRequestBodySupport.applyThinkingConfig(
            to: &body,
            controls: GenerationControls(
                temperature: 0.4,
                topP: 0.8,
                reasoning: ReasoningControls(enabled: false)
            ),
            providerType: .mimoTokenPlanAnthropic,
            modelID: "mimo-v2.5-pro"
        )

        let thinking = try XCTUnwrap(body["thinking"] as? [String: Any])
        XCTAssertEqual(thinking["type"] as? String, "disabled")
        XCTAssertEqual(body["temperature"] as? Double, 0.4)
        XCTAssertEqual(body["top_p"] as? Double, 0.8)
    }

    /// Kimi Code rejects requests without `thinking`, or serves them with another model.
    func testApplyThinkingConfigForKimiAlwaysSendsThinkingAndNeverSampling() throws {
        func body(_ modelID: String, _ reasoning: ReasoningControls?) -> [String: Any] {
            var body: [String: Any] = [:]
            AnthropicRequestBodySupport.applyThinkingConfig(
                to: &body,
                controls: GenerationControls(temperature: 0.4, topP: 0.8, reasoning: reasoning),
                providerType: .kimiForCoding,
                modelID: modelID
            )
            return body
        }

        let effortModels = ["k3.2-flash", "k3.1-pro", "k3.1-pro-highspeed", "k3", "k3-256k", "kimi-for-coding"]
        for id in effortModels + ["kimi-for-coding-highspeed", "k9-unreleased"] {
            for reasoning in [nil, ReasoningControls(enabled: false, effort: .max), ReasoningControls(enabled: true)] {
                let body = body(id, reasoning)
                XCTAssertEqual((body["thinking"] as? [String: Any])?["type"] as? String, "enabled", id)
                XCTAssertEqual(
                    (body["thinking"] as? [String: Any])?["budget_tokens"] as? Int,
                    id == "kimi-for-coding-highspeed" ? 2_048 : nil,
                    id
                )
                XCTAssertNil(body["output_config"], id)
                XCTAssertNil(body["temperature"], id)
                XCTAssertNil(body["top_p"], id)
            }
        }

        // Kimi's own mapping for levels outside low/high/max.
        for (effort, sent) in [
            (ReasoningEffort.minimal, "low"), (.low, "low"), (.medium, "high"),
            (.high, "high"), (.xhigh, "max"), (.max, "max")
        ] {
            for id in effortModels {
                let body = body(id, ReasoningControls(enabled: true, effort: effort))
                XCTAssertEqual(body["output_config"] as? [String: String], ["effort": sent], "\(id) \(effort)")
            }
            // K2.7 Code HighSpeed has no effort levels, and an unknown model's are unknown.
            for id in ["kimi-for-coding-highspeed", "k9-unreleased"] {
                XCTAssertNil(body(id, ReasoningControls(enabled: true, effort: effort))["output_config"], id)
            }
        }
    }

    func testApplyProviderSpecificOverridesFiltersSamplingWhenUnsupportedAndMergesOutputConfig() throws {
        var body: [String: Any] = [
            "output_config": ["effort": "xhigh"]
        ]

        AnthropicRequestBodySupport.applyProviderSpecificOverrides(
            to: &body,
            controls: GenerationControls(
                reasoning: ReasoningControls(enabled: true),
                providerSpecific: [
                    "anthropic_beta": AnyCodable("files-api-2025-04-14"),
                    "temperature": AnyCodable(0.2),
                    "top_p": AnyCodable(0.7),
                    "top_k": AnyCodable(5),
                    "output_format": AnyCodable(["type": "json_schema"]),
                    "output_config": AnyCodable(["reasoning_budget": 1024]),
                    "custom": AnyCodable("value")
                ]
            ),
            modelID: "claude-opus-4-7",
            supportsDynamicFiltering: true
        )

        XCTAssertNil(body["anthropic_beta"])
        XCTAssertNil(body["temperature"])
        XCTAssertNil(body["top_p"])
        XCTAssertNil(body["top_k"])
        XCTAssertEqual(body["custom"] as? String, "value")

        let outputConfig = try XCTUnwrap(body["output_config"] as? [String: Any])
        XCTAssertEqual(outputConfig["effort"] as? String, "xhigh")
        XCTAssertEqual(outputConfig["reasoning_budget"] as? Int, 1024)

        let format = try XCTUnwrap(outputConfig["format"] as? [String: Any])
        XCTAssertEqual(format["type"] as? String, "json_schema")
    }

    func testApplyToolSpecsIncludesBuiltInsAndCustomTools() throws {
        var body: [String: Any] = [:]

        AnthropicRequestBodySupport.applyToolSpecs(
            to: &body,
            controls: GenerationControls(
                webSearch: WebSearchControls(
                    enabled: true,
                    maxUses: 2,
                    dynamicFiltering: true
                )
            ),
            customTools: [["name": "lookup", "input_schema": ["type": "object"]]],
            supportsWebSearch: true,
            supportsDynamicFiltering: true,
            codeExecutionEnabled: true
        )

        let tools = try XCTUnwrap(body["tools"] as? [[String: Any]])
        XCTAssertEqual(tools.count, 3)
        XCTAssertEqual(tools[0]["type"] as? String, "web_search_20260209")
        XCTAssertEqual(tools[0]["max_uses"] as? Int, 2)
        XCTAssertEqual(tools[1]["type"] as? String, "code_execution_20250825")
        XCTAssertEqual(tools[2]["name"] as? String, "lookup")
    }

    func testCacheControlHelpersRespectPrefixWindowStrategyAndOffMode() throws {
        let contextCache = ContextCacheControls(mode: .implicit, strategy: .prefixWindow, ttl: .hour1)

        XCTAssertNil(
            AnthropicRequestBodySupport.blockCacheControl(
                from: contextCache,
                strategy: .prefixWindow
            )
        )

        let topLevel = try XCTUnwrap(
            AnthropicRequestBodySupport.topLevelCacheControl(
                from: contextCache,
                strategy: .prefixWindow
            )
        )
        XCTAssertEqual(topLevel["type"] as? String, "ephemeral")
        XCTAssertEqual(topLevel["ttl"] as? String, "1h")

        XCTAssertNil(
            AnthropicRequestBodySupport.topLevelCacheControl(
                from: ContextCacheControls(mode: .off, strategy: .prefixWindow, ttl: .hour1),
                strategy: .prefixWindow
            )
        )
    }
}
