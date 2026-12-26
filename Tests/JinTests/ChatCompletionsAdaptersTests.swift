import Foundation
import XCTest
@testable import Jin

final class ChatCompletionsAdaptersTests: XCTestCase {
    func testFireworksAdapterBuildsRequestWithReasoningContentToolCallsAndToolResults() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "fireworks/kimi-k2p5")
            XCTAssertEqual(root["stream"] as? Bool, false)

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 4)
            XCTAssertEqual(messages[0]["role"] as? String, "system")
            XCTAssertEqual(messages[0]["content"] as? String, "sys")
            XCTAssertEqual(messages[1]["role"] as? String, "user")
            XCTAssertEqual(messages[1]["content"] as? String, "hi")

            XCTAssertEqual(messages[2]["role"] as? String, "assistant")
            XCTAssertEqual(messages[2]["content"] as? String, "answer")
            XCTAssertEqual(messages[2]["reasoning_content"] as? String, "think")

            let toolCalls = try XCTUnwrap(messages[2]["tool_calls"] as? [[String: Any]])
            XCTAssertEqual(toolCalls.count, 1)
            XCTAssertEqual(toolCalls[0]["id"] as? String, "call_1")
            let fn = try XCTUnwrap(toolCalls[0]["function"] as? [String: Any])
            XCTAssertEqual(fn["name"] as? String, "tool_name")
            XCTAssertEqual(fn["arguments"] as? String, "{\"q\":\"x\"}")

            XCTAssertEqual(messages[3]["role"] as? String, "tool")
            XCTAssertEqual(messages[3]["tool_call_id"] as? String, "call_1")
            XCTAssertEqual(messages[3]["content"] as? String, "tool result")

            // Minimal response with both content + reasoning_content.
            let response: [String: Any] = [
                "id": "cmpl_123",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                            "reasoning_content": "R"
                        ],
                        "finish_reason": "stop"
                    ]
                ],
                "usage": [
                    "prompt_tokens": 1,
                    "completion_tokens": 2,
                    "total_tokens": 3
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let tool = ToolDefinition(
            id: "t",
            name: "tool_name",
            description: "desc",
            parameters: ParameterSchema(
                properties: [
                    "q": PropertySchema(type: "string", description: "query")
                ],
                required: ["q"]
            ),
            source: .builtin
        )

        let messages: [Message] = [
            Message(role: .system, content: [.text("sys")]),
            Message(role: .user, content: [.text("hi")]),
            Message(
                role: .assistant,
                content: [.text("answer"), .thinking(ThinkingBlock(text: "think"))],
                toolCalls: [ToolCall(id: "call_1", name: "tool_name", arguments: ["q": AnyCodable("x")])]
            ),
            Message(
                role: .tool,
                content: [],
                toolResults: [ToolResult(toolCallID: "call_1", toolName: "tool_name", content: "tool result")]
            )
        ]

        let stream = try await adapter.sendMessage(
            messages: messages,
            modelID: "fireworks/kimi-k2p5",
            controls: GenerationControls(),
            tools: [tool],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)

        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_123")

        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "R")

        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")

        guard case .messageEnd(let usage) = events[3] else { return XCTFail("Expected messageEnd") }
        XCTAssertEqual(usage?.inputTokens, 1)
        XCTAssertEqual(usage?.outputTokens, 2)
    }

    func testFireworksAdapterOmitsReasoningEffortNoneForMiniMaxM2Family() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "fireworks/minimax-m2p5")
            XCTAssertNil(root["reasoning_effort"])

            let response: [String: Any] = [
                "id": "cmpl_789",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "fireworks/minimax-m2p5",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testFireworksAdapterOmitsReasoningEffortNoneForMiniMaxM2p7Family() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/chat/completions")
            XCTAssertEqual(root["model"] as? String, "fireworks/minimax-m2p7")
            XCTAssertNil(root["reasoning_effort"])

            let response: [String: Any] = [
                "id": "cmpl_m2p7",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "fireworks/minimax-m2p7",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testFireworksAdapterBuildsDeepSeekV4ProThinkingRequest() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "accounts/fireworks/models/deepseek-v4-pro")
            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")
            XCTAssertEqual(root["reasoning_effort"] as? String, "max")

            let response: [String: Any] = [
                "id": "cmpl_v4_pro",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let controls = GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max))
        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "accounts/fireworks/models/deepseek-v4-pro",
            controls: controls,
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testFireworksAdapterBuildsDeepSeekV4ProThinkingDisabledRequest() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "deepseek-ai/deepseek-v4-pro")
            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "disabled")
            XCTAssertNil(root["reasoning_effort"])

            let response: [String: Any] = [
                "id": "cmpl_v4_pro_disabled",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        var controls = GenerationControls(reasoning: ReasoningControls(enabled: false, effort: .max))
        controls.providerSpecific = ["reasoning_effort": AnyCodable("max")]

        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "deepseek-ai/deepseek-v4-pro",
            controls: controls,
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testFireworksAdapterSendsDeepSeekV4Pro0813LowHighMaxEfforts() async throws {
        for (effort, expected) in [
            (ReasoningEffort.low, "low"),
            (.high, "high"),
            (.max, "max"),
        ] {
            let (configuration, protocolType) = makeMockedSessionConfiguration()
            let networkManager = NetworkManager(configuration: configuration)

            let providerConfig = ProviderConfig(
                id: "fw",
                name: "Fireworks",
                type: .fireworks,
                apiKey: "ignored",
                baseURL: "https://example.com"
            )

            protocolType.requestHandler = { request in
                let body = try XCTUnwrap(requestBodyData(request))
                let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                let root = try XCTUnwrap(json)
                XCTAssertEqual(root["model"] as? String, "accounts/fireworks/models/deepseek-v4-pro-0813")
                XCTAssertEqual(root["reasoning_effort"] as? String, expected)
                XCTAssertNil(root["thinking"])

                let response: [String: Any] = [
                    "id": "cmpl_v4_pro_0813",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
            }

            let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hi")])],
                modelID: "accounts/fireworks/models/deepseek-v4-pro-0813",
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort)),
                tools: [],
                streaming: false
            )

            for try await _ in stream {}
        }
    }

    func testFireworksAdapterDisablesDeepSeekV4Flash0731WithThinkingEnvelope() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "accounts/fireworks/models/deepseek-v4-flash-0731")
            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "disabled")
            XCTAssertNil(root["reasoning_effort"])

            let response: [String: Any] = [
                "id": "cmpl_v4_flash_0731_off",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "accounts/fireworks/models/deepseek-v4-flash-0731",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testFireworksAdapterMapsDisabledGLM53ThinkingToLowEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "accounts/fireworks/models/glm-5p3")
            XCTAssertEqual(root["reasoning_effort"] as? String, "low")
            XCTAssertNil(root["thinking"])

            let response: [String: Any] = [
                "id": "cmpl_glm53_off",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "accounts/fireworks/models/glm-5p3",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testFireworksAdapterMapsDisabledGLM53FlashThinkingToLowEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "accounts/fireworks/models/glm-5p3-flash")
            XCTAssertEqual(root["reasoning_effort"] as? String, "low")
            XCTAssertNil(root["thinking"])

            let response: [String: Any] = [
                "id": "cmpl_glm53_flash_off",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "accounts/fireworks/models/glm-5p3-flash",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testFireworksAdapterSendsQwen38XHighReasoningEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "accounts/fireworks/models/qwen3p8-2p4t-a95b")
            XCTAssertEqual(root["reasoning_effort"] as? String, "xhigh")

            let response: [String: Any] = [
                "id": "cmpl_qwen38",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "accounts/fireworks/models/qwen3p8-2p4t-a95b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testFireworksAdapterSanitizesMiniMaxProviderSpecificReasoningOverrides() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            // `none` is invalid for MiniMax M2 family; adapter should keep control-driven effort.
            XCTAssertEqual(root["reasoning_effort"] as? String, "high")
            // MiniMax M2 family does not support preserved history.
            XCTAssertNil(root["reasoning_history"])

            let response: [String: Any] = [
                "id": "cmpl_790",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        var controls = GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .high))
        controls.providerSpecific = [
            "reasoning_effort": AnyCodable("none"),
            "reasoning_history": AnyCodable("preserved")
        ]

        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "fireworks/minimax-m2p5",
            controls: controls,
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testFireworksAdapterFetchModelsPrefersServerlessCatalogListing() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        var requestedURLs: [String] = []
        protocolType.requestHandler = { request in
            let url = try XCTUnwrap(request.url?.absoluteString)
            requestedURLs.append(url)
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let response: [String: Any]
            let components = try XCTUnwrap(URLComponents(url: request.url!, resolvingAgainstBaseURL: false))
            let queryItems = Dictionary(
                uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") }
            )

            switch (components.path, queryItems["pageToken"]) {
            case ("/v1/accounts/fireworks/models", nil):
                XCTAssertEqual(queryItems["filter"], "supports_serverless=true")
                XCTAssertEqual(queryItems["pageSize"], "200")
                response = [
                    "models": [
                        ["name": "  accounts/fireworks/models/qwen3p6-plus  "],
                        ["name": "accounts/fireworks/models/DeepSeek-V4-Pro"],
                        ["name": "accounts/fireworks/models/deepseek-v3p2"],
                        ["name": "accounts/fireworks/models/kimi-k2-instruct-0905"],
                        ["name": "accounts/fireworks/models/kimi-k2p6"],
                        ["name": "accounts/fireworks/models/glm-5"]
                    ],
                    "nextPageToken": " page-2\n"
                ]
            case ("/v1/accounts/fireworks/models", "page-2"):
                XCTAssertEqual(queryItems["filter"], "supports_serverless=true")
                XCTAssertEqual(queryItems["pageSize"], "200")
                response = [
                    "models": [
                        ["name": "accounts/fireworks/models/minimax-m2p1"],
                        ["name": "accounts/fireworks/models/qwen3-235b-a22b"],
                        ["name": "accounts/fireworks/models/glm-preview"],
                        ["name": "accounts/fireworks/models/glm-5p3-flash"],
                        ["name": "accounts/fireworks/models/qwen4-max"],
                        ["name": "accounts/fireworks/models/other"]
                    ]
                ]
            default:
                return (
                    HTTPURLResponse(url: request.url!, statusCode: 404, httpVersion: nil, headerFields: nil)!,
                    Data()
                )
            }

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let byID = Dictionary(uniqueKeysWithValues: models.map { ($0.id, $0) })

        XCTAssertEqual(
            requestedURLs,
            [
                "https://example.com/v1/accounts/fireworks/models?filter=supports_serverless%3Dtrue&pageSize=200",
                "https://example.com/v1/accounts/fireworks/models?filter=supports_serverless%3Dtrue&pageSize=200&pageToken=page-2"
            ]
        )

        let qwen36 = try XCTUnwrap(byID["fireworks/qwen3p6-plus"])
        XCTAssertEqual(qwen36.name, "Qwen3.6 Plus")
        XCTAssertEqual(qwen36.contextWindow, 128_000)
        XCTAssertTrue(qwen36.capabilities.contains(.vision))
        XCTAssertFalse(qwen36.capabilities.contains(.reasoning))

        let deepSeekV4Pro = try XCTUnwrap(byID["accounts/fireworks/models/deepseek-v4-pro"])
        XCTAssertEqual(deepSeekV4Pro.name, "DeepSeek V4 Pro")
        XCTAssertEqual(deepSeekV4Pro.contextWindow, 1_048_600)
        XCTAssertEqual(deepSeekV4Pro.capabilities, [.streaming, .toolCalling, .reasoning])
        XCTAssertEqual(deepSeekV4Pro.reasoningConfig?.defaultEffort, .high)

        let deepSeek = try XCTUnwrap(byID["fireworks/deepseek-v3p2"])
        XCTAssertEqual(deepSeek.name, "DeepSeek V3.2")
        XCTAssertEqual(deepSeek.contextWindow, 163_800)
        XCTAssertFalse(deepSeek.capabilities.contains(.vision))
        XCTAssertFalse(deepSeek.capabilities.contains(.reasoning))

        let kimiInstruct = try XCTUnwrap(byID["fireworks/kimi-k2-instruct-0905"])
        XCTAssertEqual(kimiInstruct.name, "Kimi K2 Instruct 0905")
        XCTAssertEqual(kimiInstruct.contextWindow, 262_100)
        XCTAssertFalse(kimiInstruct.capabilities.contains(.vision))
        XCTAssertFalse(kimiInstruct.capabilities.contains(.reasoning))

        let kimiK26 = try XCTUnwrap(byID["fireworks/kimi-k2p6"])
        XCTAssertEqual(kimiK26.name, "Kimi K2.6")
        XCTAssertEqual(kimiK26.contextWindow, 262_100)
        XCTAssertTrue(kimiK26.capabilities.contains(.vision))
        XCTAssertTrue(kimiK26.capabilities.contains(.reasoning))
        XCTAssertEqual(kimiK26.reasoningConfig?.defaultEffort, .medium)

        let glm5 = try XCTUnwrap(byID["fireworks/glm-5"])
        XCTAssertEqual(glm5.name, "GLM-5")
        XCTAssertEqual(glm5.contextWindow, 202_800)
        XCTAssertTrue(glm5.capabilities.contains(.reasoning))
        XCTAssertFalse(glm5.capabilities.contains(.vision))

        let minimaxM2p1 = try XCTUnwrap(byID["fireworks/minimax-m2p1"])
        XCTAssertEqual(minimaxM2p1.name, "MiniMax M2.1")
        XCTAssertEqual(minimaxM2p1.contextWindow, 204_800)
        XCTAssertTrue(minimaxM2p1.capabilities.contains(.reasoning))
        XCTAssertFalse(minimaxM2p1.capabilities.contains(.vision))

        let qwen235 = try XCTUnwrap(byID["fireworks/qwen3-235b-a22b"])
        XCTAssertEqual(qwen235.name, "Qwen3 235B A22B")
        XCTAssertEqual(qwen235.contextWindow, 131_100)
        XCTAssertFalse(qwen235.capabilities.contains(.vision))
        XCTAssertFalse(qwen235.capabilities.contains(.reasoning))

        let glmPreview = try XCTUnwrap(byID["fireworks/glm-preview"])
        XCTAssertFalse(glmPreview.capabilities.contains(.reasoning))
        XCTAssertNil(glmPreview.reasoningConfig)
        XCTAssertEqual(glmPreview.contextWindow, 128_000)

        let glm53Flash = try XCTUnwrap(byID["accounts/fireworks/models/glm-5p3-flash"])
        XCTAssertEqual(glm53Flash.name, "GLM-5.3-Flash")
        XCTAssertEqual(glm53Flash.contextWindow, 1_040_000)
        XCTAssertEqual(glm53Flash.maxOutputTokens, 131_072)
        XCTAssertTrue(glm53Flash.capabilities.contains(.vision))
        XCTAssertTrue(glm53Flash.capabilities.contains(.reasoning))
        XCTAssertTrue(glm53Flash.capabilities.contains(.promptCaching))
        XCTAssertEqual(glm53Flash.reasoningConfig?.defaultEffort, .max)
        XCTAssertNil(byID["fireworks/glm-5p3-flash"])

        // Cataloged only under its full ID, so shortening it would lose the metadata.
        let qwen4Max = try XCTUnwrap(byID["accounts/fireworks/models/qwen4-max"])
        XCTAssertEqual(qwen4Max.name, "Qwen4 Max")
        XCTAssertEqual(qwen4Max.contextWindow, 262_144)

        let other = try XCTUnwrap(byID["fireworks/other"])
        XCTAssertEqual(other.name, "fireworks/other")
        XCTAssertEqual(other.contextWindow, 128_000)
    }

    func testFireworksAdapterFetchModelsDoesNotFallBackToOpenAICompatibleModelsEndpoint() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "fw",
            name: "Fireworks",
            type: .fireworks,
            apiKey: "ignored",
            baseURL: "https://example.com/inference/v1"
        )

        var requestedURLs: [String] = []
        protocolType.requestHandler = { request in
            let url = try XCTUnwrap(request.url?.absoluteString)
            requestedURLs.append(url)

            if let components = URLComponents(url: request.url!, resolvingAgainstBaseURL: false),
               components.path == "/v1/accounts/fireworks/models" {
                let queryItems = Dictionary(
                    uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") }
                )
                XCTAssertEqual(queryItems["filter"], "supports_serverless=true")
                XCTAssertEqual(queryItems["pageSize"], "200")
                let invalidJSON = Data("{".utf8)
                return (
                    HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    invalidJSON
                )
            }

            return (
                HTTPURLResponse(url: request.url!, statusCode: 404, httpVersion: nil, headerFields: nil)!,
                Data()
            )
        }

        let adapter = FireworksAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        do {
            _ = try await adapter.fetchAvailableModels()
            XCTFail("Expected fetchAvailableModels to fail when the Fireworks catalog response is invalid.")
        } catch is DecodingError {
            // Expected: Fireworks model discovery should fail rather than silently falling back.
        } catch {
            XCTFail("Expected DecodingError, got \(error).")
        }

        XCTAssertEqual(
            requestedURLs,
            ["https://example.com/v1/accounts/fireworks/models?filter=supports_serverless%3Dtrue&pageSize=200"]
        )
    }

    func testSambaNovaAdapterMapsReasoningOffToLowEffortForGptOss() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "sn",
            name: "SambaNova",
            type: .sambanova,
            apiKey: "ignored",
            baseURL: "https://example.com/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "gpt-oss-120b")
            XCTAssertEqual(root["reasoning_effort"] as? String, "low")
            XCTAssertNil(root["chat_template_kwargs"])

            let response: [String: Any] = [
                "id": "cmpl_sn_gpt_oss",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = SambaNovaAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "gpt-oss-120b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testSambaNovaAdapterUsesEnableThinkingToggleForDeepSeekV31() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "sn",
            name: "SambaNova",
            type: .sambanova,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "DeepSeek-V3.1")
            XCTAssertNil(root["reasoning_effort"])
            let template = try XCTUnwrap(root["chat_template_kwargs"] as? [String: Any])
            XCTAssertEqual(template["enable_thinking"] as? Bool, false)

            let response: [String: Any] = [
                "id": "cmpl_sn_v31",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = SambaNovaAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "DeepSeek-V3.1",
            controls: GenerationControls(
                temperature: 0.6,
                topP: 0.9,
                reasoning: ReasoningControls(enabled: false)
            ),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testSambaNovaAdapterOmitsReasoningToggleForDeepSeekR1Family() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "sn",
            name: "SambaNova",
            type: .sambanova,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "DeepSeek-R1-Distill-Llama-70B")
            XCTAssertNil(root["chat_template_kwargs"])
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["temperature"])
            XCTAssertNil(root["top_p"])

            let response: [String: Any] = [
                "id": "cmpl_sn_r1",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = SambaNovaAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "DeepSeek-R1-Distill-Llama-70B",
            controls: GenerationControls(
                temperature: 0.6,
                topP: 0.9,
                reasoning: ReasoningControls(enabled: false)
            ),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testSambaNovaAdapterFetchModelsMarksDeepSeekR1DistillAsToolCallable() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "sn",
            name: "SambaNova",
            type: .sambanova,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/models")
            let response: [String: Any] = [
                "data": [
                    ["id": "DeepSeek-R1-Distill-Llama-70B"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = SambaNovaAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let r1Distill = try XCTUnwrap(models.first)
        XCTAssertEqual(r1Distill.id, "DeepSeek-R1-Distill-Llama-70B")
        XCTAssertEqual(r1Distill.name, "DeepSeek R1 Distill Llama 70B")
        XCTAssertTrue(r1Distill.capabilities.contains(.toolCalling))
        XCTAssertTrue(r1Distill.capabilities.contains(.reasoning))
    }

    func testSambaNovaAdapterFetchModelsUsesCatalogDisplayNameForKnownModel() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "sn",
            name: "SambaNova",
            type: .sambanova,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/models")
            let response: [String: Any] = [
                "data": [
                    ["id": "MiniMax-M2.5"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = SambaNovaAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let miniMax = try XCTUnwrap(models.first)
        XCTAssertEqual(miniMax.id, "MiniMax-M2.5")
        XCTAssertEqual(miniMax.name, "MiniMax M2.5")
        XCTAssertEqual(miniMax.contextWindow, 160_000)
    }

    func testSambaNovaAdapterFetchModelsIncludesDeepSeekV32() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "sn",
            name: "SambaNova",
            type: .sambanova,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/models")
            let response: [String: Any] = [
                "data": [
                    ["id": "DeepSeek-V3.2"],
                    ["id": "DeepSeek-V3.1"],
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = SambaNovaAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let deepSeekV32 = try XCTUnwrap(models.first(where: { $0.id.caseInsensitiveCompare("DeepSeek-V3.2") == .orderedSame }))
        XCTAssertEqual(deepSeekV32.contextWindow, 8_192)
        XCTAssertEqual(deepSeekV32.capabilities, [.streaming])
        XCTAssertTrue(models.contains(where: { $0.id == "DeepSeek-V3.1" }))
    }

    func testOpenAIAdapterFetchModelsAddsNativePDFForVisionFamilies() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "openai",
            name: "OpenAI",
            type: .openai,
            apiKey: "ignored",
            baseURL: "https://example.com/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/models")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let payload: [String: Any] = [
                "data": [
                    ["id": "gpt-5.2", "max_tokens": 128_000, "context_window": 400_000],
                    ["id": "gpt-5.3-codex", "max_tokens": 128_000, "context_window": 400_000],
                    ["id": "gpt-5.3-chat-latest", "max_tokens": 32_000, "context_window": 128_000],
                    ["id": "gpt-4o", "max_tokens": 16_384, "context_window": 128_000],
                    ["id": "gpt-4.1-mini", "max_tokens": 32_000, "context_window": 128_000]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAIAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let byID = Dictionary(uniqueKeysWithValues: models.map { ($0.id, $0) })

        let gpt52 = try XCTUnwrap(byID["gpt-5.2"])
        XCTAssertEqual(gpt52.contextWindow, 400_000)
        XCTAssertEqual(gpt52.maxOutputTokens, 128_000)
        XCTAssertTrue(gpt52.capabilities.contains(.vision))
        XCTAssertTrue(gpt52.capabilities.contains(.reasoning))
        XCTAssertTrue(gpt52.capabilities.contains(.nativePDF))
        XCTAssertEqual(ModelSettingsResolver.resolve(model: gpt52, providerType: .openai).maxOutputTokens, 128_000)

        let gpt53 = try XCTUnwrap(byID["gpt-5.3-codex"])
        XCTAssertEqual(gpt53.contextWindow, 400_000)
        XCTAssertEqual(gpt53.maxOutputTokens, 128_000)
        XCTAssertTrue(gpt53.capabilities.contains(.vision))
        XCTAssertTrue(gpt53.capabilities.contains(.reasoning))
        XCTAssertTrue(gpt53.capabilities.contains(.nativePDF))
        XCTAssertEqual(ModelSettingsResolver.resolve(model: gpt53, providerType: .openai).maxOutputTokens, 128_000)

        let gpt53ChatLatest = try XCTUnwrap(byID["gpt-5.3-chat-latest"])
        XCTAssertEqual(gpt53ChatLatest.contextWindow, 128_000)
        XCTAssertEqual(gpt53ChatLatest.maxOutputTokens, 32_000)
        XCTAssertTrue(gpt53ChatLatest.capabilities.contains(.vision))
        XCTAssertFalse(gpt53ChatLatest.capabilities.contains(.reasoning))
        XCTAssertFalse(gpt53ChatLatest.capabilities.contains(.nativePDF))
        XCTAssertEqual(ModelSettingsResolver.resolve(model: gpt53ChatLatest, providerType: .openai).maxOutputTokens, 32_000)

        let gpt4o = try XCTUnwrap(byID["gpt-4o"])
        XCTAssertEqual(gpt4o.contextWindow, 128_000)
        XCTAssertEqual(gpt4o.maxOutputTokens, 16_384)
        XCTAssertTrue(gpt4o.capabilities.contains(.vision))
        XCTAssertFalse(gpt4o.capabilities.contains(.reasoning))
        XCTAssertTrue(gpt4o.capabilities.contains(.nativePDF))
        XCTAssertEqual(ModelSettingsResolver.resolve(model: gpt4o, providerType: .openai).maxOutputTokens, 16_384)

        let gpt41mini = try XCTUnwrap(byID["gpt-4.1-mini"])
        XCTAssertEqual(gpt41mini.contextWindow, 128_000)
        XCTAssertEqual(gpt41mini.maxOutputTokens, 32_000)
        XCTAssertFalse(gpt41mini.capabilities.contains(.nativePDF))
        XCTAssertEqual(ModelSettingsResolver.resolve(model: gpt41mini, providerType: .openai).maxOutputTokens, 32_000)
    }

    func testOpenAIAdapterFetchModelsPreservesAudioMetadataForKnownAudioIDs() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "openai",
            name: "OpenAI",
            type: .openai,
            apiKey: "ignored",
            baseURL: "https://example.com/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/models")
            let payload: [String: Any] = [
                "data": [
                    ["id": "gpt-4o-audio-preview"],
                    ["id": "gpt-realtime-mini"],
                    ["id": "gpt-4.1-mini"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAIAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let byID = Dictionary(uniqueKeysWithValues: models.map { ($0.id, $0) })

        XCTAssertTrue(try XCTUnwrap(byID["gpt-4o-audio-preview"]).capabilities.contains(.audio))
        XCTAssertTrue(try XCTUnwrap(byID["gpt-realtime-mini"]).capabilities.contains(.audio))
        XCTAssertFalse(try XCTUnwrap(byID["gpt-4.1-mini"]).capabilities.contains(.audio))
    }

    func testVertexAIAdapterFetchModelsUsesKnownContextWindows() async throws {
        let (configuration, _) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "vertex",
            name: "Vertex AI",
            type: .vertexai,
            apiKey: "ignored"
        )

        let credentials = ServiceAccountCredentials(
            type: "service_account",
            projectID: "project",
            privateKeyID: "key-id",
            privateKey: "-----BEGIN PRIVATE KEY-----\\nFAKE\\n-----END PRIVATE KEY-----\\n",
            clientEmail: "svc@example.com",
            clientID: "1234567890",
            authURI: "https://accounts.google.com/o/oauth2/auth",
            tokenURI: "https://oauth2.googleapis.com/token",
            authProviderX509CertURL: "https://www.googleapis.com/oauth2/v1/certs",
            clientX509CertURL: "https://www.googleapis.com/robot/v1/metadata/x509/svc%40example.com",
            location: "global"
        )

        let adapter = VertexAIAdapter(providerConfig: providerConfig, serviceAccountJSON: credentials, networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let byID = Dictionary(uniqueKeysWithValues: models.map { ($0.id, $0) })

        XCTAssertEqual(try XCTUnwrap(byID["gemini-3-pro-image"]).contextWindow, 65_536)
        XCTAssertEqual(try XCTUnwrap(byID["gemini-3.1-flash-image"]).contextWindow, 131_072)
        XCTAssertEqual(try XCTUnwrap(byID["gemini-3.1-flash-lite"]).contextWindow, 1_048_576)
        // Retired preview IDs remain discoverable for legacy persisted model selection.
        XCTAssertEqual(try XCTUnwrap(byID["gemini-3-pro-image-preview"]).contextWindow, 65_536)
        XCTAssertEqual(try XCTUnwrap(byID["gemini-3.1-flash-image-preview"]).contextWindow, 131_072)
        XCTAssertEqual(try XCTUnwrap(byID["gemini-3.1-flash-lite-preview"]).contextWindow, 1_048_576)
        XCTAssertEqual(try XCTUnwrap(byID["gemini-2.5-flash-image"]).contextWindow, 32_768)
    }

    func testCerebrasAdapterClampsTemperatureAndSendsReasoningField() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "c",
            name: "Cerebras",
            type: .cerebras,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "zai-glm-4.7")
            XCTAssertEqual(root["max_completion_tokens"] as? Int, 123)
            XCTAssertEqual(root["temperature"] as? Double, 1.5)

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 1)
            XCTAssertEqual(messages[0]["role"] as? String, "assistant")
            XCTAssertEqual(messages[0]["content"] as? String, "answer")
            XCTAssertNil(messages[0]["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_456",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                            "reasoning": "R"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = CerebrasAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(role: .assistant, content: [.text("answer"), .thinking(ThinkingBlock(text: "think"))])
            ],
            modelID: "zai-glm-4.7",
            controls: GenerationControls(temperature: 2.0, maxTokens: 123),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_456")
        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "R")
        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd = events[3] else { return XCTFail("Expected messageEnd") }
    }

    func testCerebrasAdapterSerializesReasoningEffortForSupportedModels() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "c",
            name: "Cerebras",
            type: .cerebras,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        var capturedBody: [String: Any]?
        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            capturedBody = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let response: [String: Any] = [
                "id": "cmpl_789",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "Done"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = CerebrasAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        // Test high effort
        _ = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "qwen-3.8-27b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .high)),
            tools: [],
            streaming: false
        )
        XCTAssertNil(capturedBody?["disable_reasoning"])
        XCTAssertEqual(capturedBody?["reasoning_format"] as? String, "parsed")
        XCTAssertEqual(capturedBody?["reasoning_effort"] as? String, "high")

        // Test none effort
        _ = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "qwen-3.8-27b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: ReasoningEffort.none)),
            tools: [],
            streaming: false
        )
        XCTAssertNil(capturedBody?["disable_reasoning"])
        XCTAssertNil(capturedBody?["reasoning_format"])
        XCTAssertEqual(capturedBody?["reasoning_effort"] as? String, "none")

        // Test disabled reasoning
        _ = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "qwen-3.8-27b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )
        XCTAssertNil(capturedBody?["disable_reasoning"])
        XCTAssertNil(capturedBody?["reasoning_format"])
        XCTAssertEqual(capturedBody?["reasoning_effort"] as? String, "none")
    }

    func testCerebrasAdapterReplaysThinkingOnlyWhenClearThinkingIsDisabled() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "c",
            name: "Cerebras",
            type: .cerebras,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages[0]["content"] as? String, "<think>think</think>\nanswer")
            XCTAssertEqual(root["clear_thinking"] as? Bool, false)

            let response: [String: Any] = [
                "id": "cmpl_456",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = CerebrasAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(role: .assistant, content: [.text("answer"), .thinking(ThinkingBlock(text: "think"))])
            ],
            modelID: "zai-glm-4.7",
            controls: GenerationControls(
                providerSpecific: ["clear_thinking": AnyCodable(false)]
            ),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }
        XCTAssertFalse(events.isEmpty)
    }

    func testCerebrasAdapterFetchModelsUsesCatalogMetadataWhenKnown() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "c",
            name: "Cerebras",
            type: .cerebras,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/models")
            let payload: [String: Any] = [
                "data": [
                    ["id": "qwen-3-235b-a22b-instruct-2507"],
                    ["id": "zai-glm-4.7"],
                    ["id": "unknown-model"],
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = CerebrasAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let byID = Dictionary(uniqueKeysWithValues: models.map { ($0.id, $0) })

        let qwen235 = try XCTUnwrap(byID["qwen-3-235b-a22b-instruct-2507"])
        XCTAssertEqual(qwen235.contextWindow, 65_000)
        XCTAssertEqual(qwen235.maxOutputTokens, 32_000)
        XCTAssertFalse(qwen235.capabilities.contains(.reasoning))

        let glm47 = try XCTUnwrap(byID["zai-glm-4.7"])
        XCTAssertEqual(glm47.contextWindow, 64_000)
        XCTAssertEqual(glm47.maxOutputTokens, 40_000)
        XCTAssertTrue(glm47.capabilities.contains(.reasoning))

        let unknown = try XCTUnwrap(byID["unknown-model"])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testDeepSeekAdapterUsesV1RouteAndParsesReasoningAndToolCalls() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "ds",
            name: "DeepSeek",
            type: .deepseek,
            apiKey: "ignored",
            baseURL: "https://api.deepseek.com/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.deepseek.com/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "deepseek-chat")
            XCTAssertEqual(root["stream"] as? Bool, false)

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 1)
            XCTAssertEqual(messages[0]["role"] as? String, "user")
            XCTAssertEqual(messages[0]["content"] as? String, "hello")

            let response: [String: Any] = [
                "id": "cmpl_ds_1",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "Answer",
                            "reasoning_content": "Reason",
                            "tool_calls": [
                                [
                                    "id": "call_1",
                                    "type": "function",
                                    "function": [
                                        "name": "search_docs",
                                        "arguments": "{\"q\":\"swift\"}"
                                    ]
                                ]
                            ]
                        ],
                        "finish_reason": "stop"
                    ]
                ],
                "usage": [
                    "prompt_tokens": 4,
                    "completion_tokens": 7,
                    "total_tokens": 11
                ]
            ]

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = DeepSeekAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "deepseek-chat",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 6)

        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_ds_1")

        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "Reason")

        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "Answer")

        guard case .toolCallStart(let startCall) = events[3] else { return XCTFail("Expected toolCallStart") }
        XCTAssertEqual(startCall.id, "call_1")
        XCTAssertEqual(startCall.name, "search_docs")

        guard case .toolCallEnd(let endCall) = events[4] else { return XCTFail("Expected toolCallEnd") }
        XCTAssertEqual(endCall.id, "call_1")
        XCTAssertEqual(endCall.name, "search_docs")
        XCTAssertEqual(endCall.arguments["q"]?.value as? String, "swift")

        guard case .messageEnd(let usage) = events[5] else { return XCTFail("Expected messageEnd") }
        XCTAssertEqual(usage?.inputTokens, 4)
        XCTAssertEqual(usage?.outputTokens, 7)
    }

    func testDeepSeekAdapterUsesBetaRouteForV32ExpModelOnDefaultHost() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "ds",
            name: "DeepSeek",
            type: .deepseek,
            apiKey: "ignored",
            baseURL: "https://api.deepseek.com/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.deepseek.com/beta/chat/completions")

            let response: [String: Any] = [
                "id": "cmpl_ds_2",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = DeepSeekAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "deepseek-v3.2-exp",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 3)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_ds_2")
        guard case .contentDelta(.text(let content)) = events[1] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd = events[2] else { return XCTFail("Expected messageEnd") }
    }

    func testDeepSeekReasonerOmitsUnsupportedThinkingParameter() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "ds",
            name: "DeepSeek",
            type: .deepseek,
            apiKey: "ignored",
            baseURL: "https://api.deepseek.com/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "deepseek-reasoner")
            XCTAssertNil(root["thinking"])
            XCTAssertNil(root["reasoning_effort"])

            let response: [String: Any] = [
                "id": "cmpl_ds_reasoner",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = DeepSeekAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "deepseek-reasoner",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .high)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testDeepSeekAdapterUsesV4ThinkingAndReasoningEffortControls() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "ds",
            name: "DeepSeek",
            type: .deepseek,
            apiKey: "ignored",
            baseURL: "https://api.deepseek.com/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.deepseek.com/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "deepseek-v4-pro")
            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")
            XCTAssertEqual(root["reasoning_effort"] as? String, "max")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_ds_v4",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = DeepSeekAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "deepseek-v4-pro",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testDeepSeekAdapterSendsLowReasoningEffortForV4() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "ds",
            name: "DeepSeek",
            type: .deepseek,
            apiKey: "ignored",
            baseURL: "https://api.deepseek.com/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")
            XCTAssertEqual(root["reasoning_effort"] as? String, "low")

            let response: [String: Any] = [
                "id": "cmpl_ds_v4_low",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = DeepSeekAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "deepseek-v4-flash",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .low)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testDeepSeekAdapterMapsXHighReasoningEffortToHighForV4() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "ds",
            name: "DeepSeek",
            type: .deepseek,
            apiKey: "ignored",
            baseURL: "https://api.deepseek.com/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            // Official thinking-mode table maps requested xhigh → high, not max.
            XCTAssertEqual(root["reasoning_effort"] as? String, "high")

            let response: [String: Any] = [
                "id": "cmpl_ds_v4_xhigh",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = DeepSeekAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "deepseek-v4-pro",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testDeepSeekAdapterDisablesV4ThinkingWithoutLegacyReasoningField() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "ds",
            name: "DeepSeek",
            type: .deepseek,
            apiKey: "ignored",
            baseURL: "https://api.deepseek.com/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "deepseek-v4-flash")
            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "disabled")
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_ds_v4_off",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = DeepSeekAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "deepseek-v4-flash",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testDeepSeekAdapterFetchModelsUsesCatalogMetadataForV4Models() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "ds",
            name: "DeepSeek",
            type: .deepseek,
            apiKey: "ignored",
            baseURL: "https://api.deepseek.com/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.deepseek.com/v1/models")
            let response: [String: Any] = [
                "object": "list",
                "data": [
                    ["id": "deepseek-v4-flash", "object": "model"],
                    ["id": "deepseek-v4-pro", "object": "model"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = DeepSeekAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let flash = try XCTUnwrap(models.first(where: { $0.id == "deepseek-v4-flash" }))
        XCTAssertEqual(flash.contextWindow, 1_000_000)
        XCTAssertEqual(flash.maxOutputTokens, 384_000)
        XCTAssertTrue(flash.capabilities.contains(.promptCaching))
        XCTAssertEqual(flash.reasoningConfig?.type, .effort)

        let pro = try XCTUnwrap(models.first(where: { $0.id == "deepseek-v4-pro" }))
        XCTAssertEqual(pro.contextWindow, 1_000_000)
        XCTAssertEqual(pro.maxOutputTokens, 384_000)
        XCTAssertEqual(pro.reasoningConfig?.defaultEffort, .high)
    }

    func testDeepSeekVisionExpSendsImageURLOnUserMessages() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "ds",
            name: "DeepSeek",
            type: .deepseek,
            apiKey: "ignored",
            baseURL: "https://api.deepseek.com/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "deepseek-v4-flash-vision-exp")
            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")
            XCTAssertEqual(root["reasoning_effort"] as? String, "high")

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 1)
            let content = try XCTUnwrap(messages[0]["content"] as? [[String: Any]])
            XCTAssertEqual(content[0]["type"] as? String, "text")
            XCTAssertEqual(content[0]["text"] as? String, "What is in this image?")
            XCTAssertEqual(content[1]["type"] as? String, "image_url")
            let imageURL = try XCTUnwrap(content[1]["image_url"] as? [String: Any])
            XCTAssertEqual(imageURL["url"] as? String, "https://example.com/image.jpg")

            let response: [String: Any] = [
                "id": "cmpl_ds_vision",
                "choices": [["message": ["role": "assistant", "content": "A cat"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = DeepSeekAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(
                    role: .user,
                    content: [
                        .text("What is in this image?"),
                        .image(ImageContent(
                            mimeType: "image/jpeg",
                            data: nil,
                            url: URL(string: "https://example.com/image.jpg")
                        ))
                    ]
                )
            ],
            modelID: "deepseek-v4-flash-vision-exp",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .high)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testDeepSeekFlashOmitsImagesInsteadOfSendingVisionBlocks() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "ds",
            name: "DeepSeek",
            type: .deepseek,
            apiKey: "ignored",
            baseURL: "https://api.deepseek.com/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "deepseek-v4-flash")
            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 1)
            let content = try XCTUnwrap(messages[0]["content"] as? String)
            XCTAssertTrue(content.contains("What is in this image?"))
            XCTAssertTrue(content.contains("Image attachment omitted"))

            let response: [String: Any] = [
                "id": "cmpl_ds_no_vision",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = DeepSeekAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(
                    role: .user,
                    content: [
                        .text("What is in this image?"),
                        .image(ImageContent(
                            mimeType: "image/jpeg",
                            data: nil,
                            url: URL(string: "https://example.com/image.jpg")
                        ))
                    ]
                )
            ],
            modelID: "deepseek-v4-flash",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterBuildsChatCompletionsRequestWithReasoningAndWebPlugin() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "openai/gpt-5")
            XCTAssertEqual(root["stream"] as? Bool, false)

            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "medium")
            XCTAssertEqual(root["include_reasoning"] as? Bool, true)

            let plugins = try XCTUnwrap(root["plugins"] as? [[String: Any]])
            XCTAssertEqual(plugins.count, 1)
            XCTAssertEqual(plugins[0]["id"] as? String, "web")

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 1)
            XCTAssertEqual(messages[0]["role"] as? String, "assistant")
            XCTAssertEqual(messages[0]["content"] as? String, "answer")
            XCTAssertEqual(messages[0]["reasoning"] as? String, "think")

            let response: [String: Any] = [
                "id": "cmpl_or_1",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                            "reasoning": "R"
                        ],
                        "finish_reason": "stop"
                    ]
                ],
                "usage": [
                    "prompt_tokens": 3,
                    "completion_tokens": 5,
                    "total_tokens": 8
                ]
            ]

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .assistant, content: [.text("answer"), .thinking(ThinkingBlock(text: "think"))])],
            modelID: "openai/gpt-5",
            controls: GenerationControls(
                reasoning: ReasoningControls(enabled: true, effort: .medium),
                webSearch: WebSearchControls(enabled: true)
            ),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_or_1")
        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "R")
        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd(let usage) = events[3] else { return XCTFail("Expected messageEnd") }
        XCTAssertEqual(usage?.inputTokens, 3)
        XCTAssertEqual(usage?.outputTokens, 5)
    }

    /// OpenRouter publishes `supported_parameters` per model on GET /api/v1/models.
    /// Every ID in the denied list omits `temperature`/`top_p` there (verified
    /// 2026-09-23), so forwarding them can fail upstream — including through the
    /// providerSpecific backdoor. `anthropic/claude-opus-5.5` (non-batch) does list
    /// `temperature`, so it must keep working.
    func testOpenRouterOmitsSamplingOnlyForVerifiedNoSamplingModelIDs() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        var currentModelID = ""
        var currentExpectsSampling = false
        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])

            XCTAssertEqual(root["model"] as? String, currentModelID)
            if currentExpectsSampling {
                XCTAssertEqual(root["temperature"] as? Double, 0.4, currentModelID)
                XCTAssertEqual(root["top_p"] as? Double, 0.8, currentModelID)
            } else {
                XCTAssertNil(root["temperature"], "\(currentModelID) must omit temperature")
                XCTAssertNil(root["top_p"], "\(currentModelID) must omit top_p")
            }

            let response: [String: Any] = [
                "id": "cmpl_or_sampling",
                "choices": [
                    [
                        "message": ["role": "assistant", "content": "OK"],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        // (modelID, samplingSupported). The :batch slugs publish their own
        // supported_parameters and are covered deliberately.
        let cases: [(String, Bool)] = [
            ("openai/gpt-6-sol", false),
            ("openai/gpt-6-sol:batch", false),
            ("openai/gpt-6-sol-pro", false),
            ("openai/gpt-6-luna", false),
            ("openai/gpt-6-luna-pro:batch", false),
            ("openai/gpt-6-astra-pro", false),
            ("anthropic/claude-opus-5.5:batch", false),
            ("anthropic/claude-fable-5.1", false),
            ("anthropic/claude-opus-4.7", false),
            ("anthropic/claude-opus-5.5", true),
            ("qwen/qwen3.8-omni-flash", true),
            ("cohere/command-a-plus", true),
        ]

        for (modelID, expectsSampling) in cases {
            currentModelID = modelID
            currentExpectsSampling = expectsSampling
            var controls = GenerationControls(
                temperature: 0.4,
                reasoning: ReasoningControls(enabled: true, effort: .medium)
            )
            controls.topP = 0.8
            if !expectsSampling {
                // The providerSpecific backdoor must be stripped too — it is
                // applied after the structured controls.
                controls.providerSpecific = ["temperature": AnyCodable(0.9), "top_p": AnyCodable(0.5)]
            }

            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hi")])],
                modelID: modelID,
                controls: controls,
                tools: [],
                streaming: false
            )
            for try await _ in stream {}
        }
    }

    func testOpenCodeGoAdapterBuildsMiMoV25RequestWithNativeWebSearchTool() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "opencode",
            name: "OpenCode Go",
            type: .opencodeGo,
            apiKey: "ignored"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "mimo-v2.5")
            XCTAssertEqual(root["stream"] as? Bool, false)
            XCTAssertEqual(root["max_tokens"] as? Int, 2048)

            XCTAssertEqual(root["reasoning_effort"] as? String, "medium")
            XCTAssertNil(root["reasoning"])

            let toolObjects = try XCTUnwrap(root["tools"] as? [[String: Any]])
            XCTAssertEqual(toolObjects.count, 2)

            let webSearchTool = try XCTUnwrap(toolObjects.first { ($0["type"] as? String) == "web_search" })
            XCTAssertEqual(webSearchTool["limit"] as? Int, 2)
            let userLocation = try XCTUnwrap(webSearchTool["user_location"] as? [String: Any])
            XCTAssertEqual(userLocation["type"] as? String, "approximate")
            XCTAssertEqual(userLocation["city"] as? String, "Tokyo")
            XCTAssertEqual(userLocation["region"] as? String, "Tokyo")
            XCTAssertEqual(userLocation["country"] as? String, "JP")

            let functionTool = try XCTUnwrap(toolObjects.first { ($0["type"] as? String) == "function" })
            XCTAssertEqual(functionTool["type"] as? String, "function")
            let function = try XCTUnwrap(functionTool["function"] as? [String: Any])
            XCTAssertEqual(function["name"] as? String, "lookup_status")

            let response: [String: Any] = [
                "id": "cmpl_opencode_mimo",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                            "reasoning_content": "R"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("Search and summarize")])],
            modelID: "mimo-v2.5",
            controls: GenerationControls(
                maxTokens: 2048,
                reasoning: ReasoningControls(enabled: true, effort: .medium),
                webSearch: WebSearchControls(
                    enabled: true,
                    maxUses: 2,
                    userLocation: WebSearchUserLocation(
                        city: " Tokyo ",
                        region: " Tokyo ",
                        country: " JP "
                    )
                )
            ),
            tools: [
                ToolDefinition(
                    id: "tool_1",
                    name: "lookup_status",
                    description: "Lookup a project status by ID.",
                    parameters: ParameterSchema(
                        properties: [
                            "id": PropertySchema(type: "string", description: "Project ID")
                        ],
                        required: ["id"]
                    ),
                    source: .builtin
                )
            ],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_opencode_mimo")
        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "R")
        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd = events[3] else { return XCTFail("Expected messageEnd") }
    }

    func testOpenCodeGoAdapterOmitsWebSearchForUnsupportedMiMoPreview() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "opencode",
            name: "OpenCode Go",
            type: .opencodeGo,
            apiKey: "ignored"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "mimo-v2.5-preview")
            XCTAssertEqual(root["stream"] as? Bool, false)
            XCTAssertEqual(root["max_tokens"] as? Int, 2048)

            XCTAssertEqual(root["reasoning_effort"] as? String, "medium")
            XCTAssertNil(root["reasoning"])

            let toolObjects = try XCTUnwrap(root["tools"] as? [[String: Any]])
            XCTAssertEqual(toolObjects.count, 1)
            XCTAssertNil(toolObjects.first { ($0["type"] as? String) == "web_search" })

            let functionTool = try XCTUnwrap(toolObjects.first { ($0["type"] as? String) == "function" })
            XCTAssertEqual(functionTool["type"] as? String, "function")
            let function = try XCTUnwrap(functionTool["function"] as? [String: Any])
            XCTAssertEqual(function["name"] as? String, "lookup_status")

            let response: [String: Any] = [
                "id": "cmpl_opencode_mimo_preview",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                            "reasoning_content": "R"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("Search and summarize")])],
            modelID: "mimo-v2.5-preview",
            controls: GenerationControls(
                maxTokens: 2048,
                reasoning: ReasoningControls(enabled: true, effort: .medium),
                webSearch: WebSearchControls(enabled: true, maxUses: 2)
            ),
            tools: [
                ToolDefinition(
                    id: "tool_1",
                    name: "lookup_status",
                    description: "Lookup a project status by ID.",
                    parameters: ParameterSchema(
                        properties: [
                            "id": PropertySchema(type: "string", description: "Project ID")
                        ],
                        required: ["id"]
                    ),
                    source: .builtin
                )
            ],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_opencode_mimo_preview")
        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "R")
        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd = events[3] else { return XCTFail("Expected messageEnd") }
    }

    func testMiMoTokenPlanOpenAIAdapterBuildsDocumentedRequestShape() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "mimo-openai",
            name: "Xiaomi MiMo Token Plan (OpenAI)",
            type: .mimoTokenPlanOpenAI,
            apiKey: "ignored",
            baseURL: "https://token-plan-sgp.xiaomimimo.com/v1"
        )

        let audioURL = try XCTUnwrap(URL(string: "https://cdn.example.com/audio.wav"))
        let videoData = Data([0x00, 0x01, 0x02])

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://token-plan-sgp.xiaomimimo.com/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "api-key"), "test-key")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "mimo-v2.5")
            XCTAssertEqual(root["stream"] as? Bool, false)
            XCTAssertEqual(root["max_completion_tokens"] as? Int, 2048)
            XCTAssertNil(root["max_tokens"])

            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 2)

            let userContent = try XCTUnwrap(messages[0]["content"] as? [[String: Any]])
            XCTAssertEqual(userContent.count, 3)
            XCTAssertEqual(userContent[0]["type"] as? String, "text")

            let inputAudio = try XCTUnwrap(userContent.first { ($0["type"] as? String) == "input_audio" })
            let inputAudioPayload = try XCTUnwrap(inputAudio["input_audio"] as? [String: Any])
            XCTAssertEqual(inputAudioPayload["data"] as? String, audioURL.absoluteString)
            XCTAssertNil(inputAudioPayload["format"])

            let video = try XCTUnwrap(userContent.first { ($0["type"] as? String) == "video_url" })
            let videoPayload = try XCTUnwrap(video["video_url"] as? [String: Any])
            XCTAssertEqual(videoPayload["url"] as? String, mediaDataURI(mimeType: "video/mp4", data: videoData))
            XCTAssertEqual(video["fps"] as? Int, 2)
            XCTAssertEqual(video["media_resolution"] as? String, "default")

            XCTAssertEqual(messages[1]["role"] as? String, "assistant")
            XCTAssertEqual(messages[1]["content"] as? String, "answer")
            XCTAssertEqual(messages[1]["reasoning_content"] as? String, "thinking trace")

            let toolObjects = try XCTUnwrap(root["tools"] as? [[String: Any]])
            XCTAssertEqual(toolObjects.count, 2)

            let webSearch = try XCTUnwrap(toolObjects.first { ($0["type"] as? String) == "web_search" })
            XCTAssertEqual(webSearch["limit"] as? Int, 3)
            XCTAssertEqual(webSearch["max_keyword"] as? Int, 3)
            let location = try XCTUnwrap(webSearch["user_location"] as? [String: Any])
            XCTAssertEqual(location["type"] as? String, "approximate")
            XCTAssertEqual(location["country"] as? String, "US")
            XCTAssertEqual(location["region"] as? String, "California")
            XCTAssertEqual(location["city"] as? String, "San Francisco")
            XCTAssertEqual(location["timezone"] as? String, "America/Los_Angeles")

            let functionTool = try XCTUnwrap(toolObjects.first { ($0["type"] as? String) == "function" })
            let function = try XCTUnwrap(functionTool["function"] as? [String: Any])
            XCTAssertEqual(function["name"] as? String, "lookup_status")

            let response: [String: Any] = [
                "id": "cmpl_mimo_token_plan",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                            "reasoning_content": "R"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(
                    role: .user,
                    content: [
                        .text("Describe these inputs"),
                        .audio(AudioContent(mimeType: "audio/wav", data: nil, url: audioURL)),
                        .video(VideoContent(mimeType: "video/mp4", data: videoData, url: nil))
                    ]
                ),
                Message(
                    role: .assistant,
                    content: [
                        .text("answer"),
                        .thinking(ThinkingBlock(text: "thinking trace"))
                    ]
                )
            ],
            modelID: "mimo-v2.5",
            controls: GenerationControls(
                maxTokens: 2048,
                reasoning: ReasoningControls(enabled: true, effort: .medium),
                webSearch: WebSearchControls(
                    enabled: true,
                    maxUses: 3,
                    userLocation: WebSearchUserLocation(
                        city: "San Francisco",
                        region: "California",
                        country: "US",
                        timezone: "America/Los_Angeles"
                    )
                )
            ),
            tools: [
                ToolDefinition(
                    id: "tool_1",
                    name: "lookup_status",
                    description: "Lookup a project status by ID.",
                    parameters: ParameterSchema(
                        properties: [
                            "id": PropertySchema(type: "string", description: "Project ID")
                        ],
                        required: ["id"]
                    ),
                    source: .builtin
                )
            ],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_mimo_token_plan")
        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "R")
        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd = events[3] else { return XCTFail("Expected messageEnd") }
    }

    func testMiMoTokenPlanOpenAIAdapterOmitsWebSearchForUnsupportedPreview() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "mimo-openai",
            name: "Xiaomi MiMo Token Plan (OpenAI)",
            type: .mimoTokenPlanOpenAI,
            apiKey: "ignored",
            baseURL: "https://token-plan-sgp.xiaomimimo.com/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "mimo-v2.5-preview")
            XCTAssertNil(root["tools"])

            let response: [String: Any] = [
                "id": "cmpl_mimo_preview",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("Search")])],
            modelID: "mimo-v2.5-preview",
            controls: GenerationControls(webSearch: WebSearchControls(enabled: true, maxUses: 3)),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 3)
    }

    func testMiMoTokenPlanOpenAIAdapterFetchModelsUsesAPIKeyAndFiltersTTSModels() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "mimo-openai",
            name: "Xiaomi MiMo Token Plan (OpenAI)",
            type: .mimoTokenPlanOpenAI,
            apiKey: "ignored",
            baseURL: "https://token-plan-sgp.xiaomimimo.com/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://token-plan-sgp.xiaomimimo.com/v1/models")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "api-key"), "test-key")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))

            let payload: [String: Any] = [
                "data": [
                    ["id": "mimo-v2.5-pro"],
                    ["id": "mimo-v2.5"],
                    ["id": "mimo-v2.5-tts"],
                    ["id": "mimo-v2.5-tts-voicedesign"],
                    ["id": "mimo-v2-tts"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()

        XCTAssertEqual(models.map(\.id), ["mimo-v2.5-pro", "mimo-v2.5"])
        let pro = try XCTUnwrap(models.first(where: { $0.id == "mimo-v2.5-pro" }))
        XCTAssertEqual(pro.contextWindow, 1_048_576)
        XCTAssertEqual(pro.maxOutputTokens, 131_072)

        let omni = try XCTUnwrap(models.first(where: { $0.id == "mimo-v2.5" }))
        XCTAssertTrue(omni.capabilities.contains(.vision))
        XCTAssertTrue(omni.capabilities.contains(.audio))
        XCTAssertTrue(omni.capabilities.contains(.videoInput))
    }

    func testMiMoTokenPlanAnthropicAdapterBuildsDocumentedRequestShape() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "mimo-anthropic",
            name: "Xiaomi MiMo Token Plan (Anthropic)",
            type: .mimoTokenPlanAnthropic,
            apiKey: "ignored",
            baseURL: "https://token-plan-sgp.xiaomimimo.com/anthropic"
        )

        let imageData = Data([0x89, 0x50, 0x4e, 0x47])

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://token-plan-sgp.xiaomimimo.com/anthropic/v1/messages")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "api-key"), "test-key")
            XCTAssertNil(request.value(forHTTPHeaderField: "x-api-key"))
            XCTAssertNil(request.value(forHTTPHeaderField: "anthropic-version"))
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "mimo-v2.5")
            XCTAssertEqual(root["stream"] as? Bool, false)
            XCTAssertEqual(root["max_tokens"] as? Int, 4096)
            XCTAssertEqual(root["temperature"] as? Double, 0.7)
            XCTAssertEqual(root["top_p"] as? Double, 0.8)

            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")
            XCTAssertNil(thinking["budget_tokens"])

            XCTAssertNil(root["tools"])

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 1)
            XCTAssertEqual(messages[0]["role"] as? String, "user")

            let content = try XCTUnwrap(messages[0]["content"] as? [[String: Any]])
            XCTAssertEqual(content.count, 2)
            XCTAssertEqual(content[0]["type"] as? String, "text")
            XCTAssertEqual(content[0]["text"] as? String, "describe this image")

            let image = try XCTUnwrap(content.first { ($0["type"] as? String) == "image" })
            let source = try XCTUnwrap(image["source"] as? [String: Any])
            XCTAssertEqual(source["type"] as? String, "base64")
            XCTAssertEqual(source["media_type"] as? String, "image/png")
            XCTAssertEqual(source["data"] as? String, imageData.base64EncodedString())

            let sse = """
            event: message_start
            data: {"type":"message_start","message":{"id":"msg_mimo_token_plan","type":"message","role":"assistant","content":[],"model":"mimo-v2.5","stop_reason":null,"stop_sequence":null,"usage":{"input_tokens":9,"output_tokens":0}}}

            event: content_block_delta
            data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"R"}}

            event: content_block_delta
            data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"OK"}}

            event: message_stop
            data: {"type":"message_stop"}

            """
            let data = try XCTUnwrap(sse.data(using: .utf8))
            return (
                HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "text/event-stream"]
                )!,
                data
            )
        }

        let adapter = AnthropicAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(
                    role: .user,
                    content: [
                        .text("describe this image"),
                        .image(ImageContent(mimeType: "image/png", data: imageData))
                    ]
                )
            ],
            modelID: "mimo-v2.5",
            controls: GenerationControls(
                temperature: 0.7,
                maxTokens: 4096,
                topP: 0.8,
                reasoning: ReasoningControls(enabled: true),
                webSearch: WebSearchControls(enabled: true, maxUses: 3)
            ),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "msg_mimo_token_plan")
        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "R")
        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd = events[3] else { return XCTFail("Expected messageEnd") }
    }

    func testOpenCodeGoAdapterRoutesDeepSeekV4ToOpenAIChatCompletionsEndpoint() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "opencode",
            name: "OpenCode Go",
            type: .opencodeGo,
            apiKey: "ignored"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
            XCTAssertNil(request.value(forHTTPHeaderField: "x-api-key"))

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "deepseek-v4-pro")
            XCTAssertEqual(root["stream"] as? Bool, false)
            XCTAssertEqual(root["max_tokens"] as? Int, 2048)

            XCTAssertEqual(root["reasoning_effort"] as? String, "max")
            XCTAssertNil(root["reasoning"])

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 1)
            XCTAssertEqual(messages[0]["role"] as? String, "user")
            XCTAssertEqual(messages[0]["content"] as? String, "hi")

            let toolObjects = try XCTUnwrap(root["tools"] as? [[String: Any]])
            XCTAssertEqual(toolObjects.count, 1)
            let functionTool = try XCTUnwrap(toolObjects.first)
            XCTAssertEqual(functionTool["type"] as? String, "function")
            let function = try XCTUnwrap(functionTool["function"] as? [String: Any])
            XCTAssertEqual(function["name"] as? String, "lookup_status")

            let response: [String: Any] = [
                "id": "cmpl_opencode_deepseek",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "deepseek-v4-pro",
            controls: GenerationControls(
                maxTokens: 2048,
                reasoning: ReasoningControls(enabled: true, effort: .max)
            ),
            tools: [
                ToolDefinition(
                    id: "tool_1",
                    name: "lookup_status",
                    description: "Lookup a project status by ID.",
                    parameters: ParameterSchema(
                        properties: [
                            "id": PropertySchema(type: "string", description: "Project ID")
                        ],
                        required: ["id"]
                    ),
                    source: .builtin
                )
            ],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 3)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_opencode_deepseek")
        guard case .contentDelta(.text(let content)) = events[1] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd = events[2] else { return XCTFail("Expected messageEnd") }
    }

    func testOpenCodeGoAdapterSendsReasoningEffortStringForGLM52() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "opencode",
            name: "OpenCode Go",
            type: .opencodeGo,
            apiKey: "ignored"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])

            XCTAssertEqual(root["model"] as? String, "glm-5.2")
            // Regression: OpenCode Go's strict gateway 400s on a nested {"reasoning":{…}} object
            // ("Extra inputs are not permitted, field: 'reasoning'"). Reasoning must be the
            // top-level OpenAI-standard `reasoning_effort` STRING, with no `reasoning` object.
            XCTAssertEqual(root["reasoning_effort"] as? String, "high")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_opencode_glm52",
                "choices": [
                    ["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "glm-5.2",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .high)),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }
        XCTAssertEqual(events.count, 3)
    }

    func testOpenCodeGoAdapterMapsGLM52MaxEffortToMaxReasoningEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            // GLM-5.2 only honors high/max, so .max must serialize to "max" (not clamped to "high").
            XCTAssertEqual(root["reasoning_effort"] as? String, "max")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_opencode_glm52_max",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "glm-5.2",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoAdapterSendsLowHighMaxReasoningEffortForGLM53() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        let cases: [(ReasoningEffort, String)] = [
            (.low, "low"),
            (.medium, "high"),
            (.high, "high"),
            (.max, "max"),
        ]

        for (effort, expected) in cases {
            protocolType.requestHandler = { request in
                XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
                let body = try XCTUnwrap(requestBodyData(request))
                let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
                XCTAssertEqual(root["model"] as? String, "glm-5.3")
                XCTAssertEqual(root["reasoning_effort"] as? String, expected)
                XCTAssertNil(root["reasoning"])
                XCTAssertNil(root["thinking"])

                let response: [String: Any] = [
                    "id": "cmpl_opencode_glm53",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
                return (
                    HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    try JSONSerialization.data(withJSONObject: response)
                )
            }

            let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hi")])],
                modelID: "glm-5.3",
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort)),
                tools: [],
                streaming: false
            )
            for try await _ in stream {}
        }
    }

    func testOpenCodeGoAdapterMapsDisabledGLM53ThinkingToLowEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            // Official GLM-5.3 rejects thinking.type=disabled; Off must become low.
            XCTAssertEqual(root["reasoning_effort"] as? String, "low")
            XCTAssertNil(root["thinking"])

            let response: [String: Any] = [
                "id": "cmpl_opencode_glm53_off",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "glm-5.3",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoAdapterSendsLowHighMaxReasoningEffortForOxAlphaFree() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        let cases: [(ReasoningEffort, String)] = [
            (.low, "low"),
            (.medium, "high"),
            (.high, "high"),
            (.max, "max"),
        ]

        for (effort, expected) in cases {
            protocolType.requestHandler = { request in
                XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
                let body = try XCTUnwrap(requestBodyData(request))
                let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
                XCTAssertEqual(root["model"] as? String, "ox-alpha-free")
                XCTAssertEqual(root["reasoning_effort"] as? String, expected)
                XCTAssertNil(root["reasoning"])
                XCTAssertNil(root["thinking"])

                let response: [String: Any] = [
                    "id": "cmpl_opencode_ox_alpha",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
                return (
                    HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    try JSONSerialization.data(withJSONObject: response)
                )
            }

            let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hi")])],
                modelID: "ox-alpha-free",
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort)),
                tools: [],
                streaming: false
            )
            for try await _ in stream {}
        }
    }

    func testOpenCodeGoAdapterMapsDisabledOxAlphaFreeThinkingToLowEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["reasoning_effort"] as? String, "low")
            XCTAssertNil(root["thinking"])
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_opencode_ox_alpha_off",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "ox-alpha-free",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    /// Video input on OpenCode Go is per-model, and the models that *advertise* it are not
    /// the models that *accept* it. Kimi K3 really decodes a base64 `video_url` (probed
    /// 2026-08-22); `ox-alpha-free` answers `[1210] Invalid API parameter` for every video
    /// shape despite models.dev listing video; GLM-5.3 is text-only. The two that cannot
    /// take video must still tell the model an attachment was dropped — silently omitting
    /// it is what made Ox Alpha reply "I don't see anything".
    func testOpenCodeGoAdapterSendsVideoURLOnlyForVideoCapableModels() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")
        let videoData = Data([0x00, 0x01, 0x02])
        let messages = [
            Message(
                role: .user,
                content: [
                    .text("describe this"),
                    .video(VideoContent(mimeType: "video/mp4", data: videoData))
                ]
            )
        ]

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "kimi-k3")
            let encodedMessages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            let userContent = try XCTUnwrap(encodedMessages[0]["content"] as? [[String: Any]])
            XCTAssertEqual(userContent[0]["type"] as? String, "text")
            let video = try XCTUnwrap(userContent.first { ($0["type"] as? String) == "video_url" })
            let videoPayload = try XCTUnwrap(video["video_url"] as? [String: Any])
            XCTAssertEqual(videoPayload["url"] as? String, mediaDataURI(mimeType: "video/mp4", data: videoData))
            XCTAssertNil(video["fps"])
            XCTAssertNil(video["media_resolution"])
            XCTAssertFalse(
                userContent.contains { ($0["text"] as? String)?.contains("Video attachment omitted") == true },
                "A model that accepts video must not also be told the video was omitted"
            )

            let response: [String: Any] = [
                "id": "cmpl_opencode_kimi_k3_video",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let kimiStream = try await adapter.sendMessage(
            messages: messages,
            modelID: "kimi-k3",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )
        for try await _ in kimiStream {}

        for modelID in ["ox-alpha-free", "glm-5.3", "glm-5.3-flash"] {
            protocolType.requestHandler = { request in
                let body = try XCTUnwrap(requestBodyData(request))
                let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
                XCTAssertEqual(root["model"] as? String, modelID)
                let encodedMessages = try XCTUnwrap(root["messages"] as? [[String: Any]])
                let content = try XCTUnwrap(encodedMessages[0]["content"] as? String)
                XCTAssertTrue(content.hasPrefix("describe this\n"), "\(modelID): \(content)")
                XCTAssertTrue(
                    content.contains("Video attachment omitted (video/mp4, 3 bytes)"),
                    "\(modelID) must report the dropped attachment rather than swallow it: \(content)"
                )
                XCTAssertFalse(
                    String(decoding: body, as: UTF8.self).contains("video_url"),
                    "\(modelID) must not emit a video_url part"
                )

                let response: [String: Any] = [
                    "id": "cmpl_opencode_\(modelID)_novideo",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
                return (
                    HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    try JSONSerialization.data(withJSONObject: response)
                )
            }

            let stream = try await adapter.sendMessage(
                messages: messages,
                modelID: modelID,
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
                tools: [],
                streaming: false
            )
            for try await _ in stream {}
        }
    }

    /// The shared `OpenAICompatibleAdapter` used to hardcode video input to MiMo, so
    /// DeepInfra's Nemotron Omni record claimed `.videoInput` while the request builder threw
    /// the clip away. Video support is now catalog-driven for every provider behind this
    /// adapter, and non-MiMo providers get the plain documented `video_url` part.
    func testOpenAICompatibleAdapterSendsVideoForCatalogVideoModels() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(
            id: "deepinfra",
            name: "DeepInfra",
            type: .deepinfra,
            apiKey: "ignored",
            baseURL: "https://api.deepinfra.com/v1/openai"
        )
        let videoData = Data([0x00, 0x01, 0x02])
        let messages = [
            Message(role: .user, content: [.text("describe this"), .video(VideoContent(mimeType: "video/mp4", data: videoData))])
        ]

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            let encodedMessages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            let userContent = try XCTUnwrap(encodedMessages[0]["content"] as? [[String: Any]])
            let video = try XCTUnwrap(userContent.first { ($0["type"] as? String) == "video_url" })
            XCTAssertEqual(
                (video["video_url"] as? [String: Any])?["url"] as? String,
                mediaDataURI(mimeType: "video/mp4", data: videoData)
            )
            XCTAssertNil(video["fps"], "fps / media_resolution are MiMo-only")
            XCTAssertNil(video["media_resolution"])

            let response: [String: Any] = [
                "id": "cmpl_deepinfra_nemotron_video",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let adapter = OpenAICompatibleAdapter(
            providerConfig: providerConfig,
            apiKey: "test-key",
            networkManager: networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: messages,
            modelID: "nvidia/Nemotron-3-Nano-Omni-30B-A3B-Reasoning",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertFalse(String(decoding: body, as: UTF8.self).contains("video_url"))
            let encodedMessages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            let content = try XCTUnwrap(encodedMessages[0]["content"] as? String)
            XCTAssertTrue(content.contains("Video attachment omitted (video/mp4, 3 bytes)"), content)

            let response: [String: Any] = [
                "id": "cmpl_deepinfra_text_novideo",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let textOnly = try await adapter.sendMessage(
            messages: messages,
            modelID: "deepseek-ai/DeepSeek-V3",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )
        for try await _ in textOnly {}
    }

    func testOpenCodeGoAdapterDropsProviderSpecificReasoningObject() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            // A stray providerSpecific `reasoning` object must NOT reach the gateway (it 400s);
            // the top-level reasoning_effort from controls is preserved.
            XCTAssertNil(root["reasoning"])
            XCTAssertEqual(root["reasoning_effort"] as? String, "high")

            let response: [String: Any] = [
                "id": "cmpl_opencode_glm52_ps",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        var controls = GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .high))
        controls.providerSpecific = ["reasoning": AnyCodable(["effort": "high"])]

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "glm-5.2",
            controls: controls,
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoAdapterRoutesRingFreeToZenChatCompletionsEndpoint() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "opencode",
            name: "OpenCode Go",
            type: .opencodeGo,
            apiKey: "ignored"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
            XCTAssertNil(request.value(forHTTPHeaderField: "x-api-key"))

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "ring-2.6-1t-free")
            XCTAssertEqual(root["stream"] as? Bool, false)

            XCTAssertEqual(root["reasoning_effort"] as? String, "medium")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_opencode_ring",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "ring-2.6-1t-free",
            controls: GenerationControls(
                reasoning: ReasoningControls(enabled: true, effort: .medium)
            ),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 3)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_opencode_ring")
        guard case .contentDelta(.text(let content)) = events[1] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd = events[2] else { return XCTFail("Expected messageEnd") }
    }

    func testOpenCodeGoValidateAPIKeyUsesMessagesEndpointForAnthropicRoutedModel() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "opencode",
            name: "OpenCode Go",
            type: .opencodeGo,
            apiKey: "ignored",
            models: [
                ModelInfo(
                    id: "claude-sonnet-4-6",
                    name: "Claude Sonnet 4.6",
                    capabilities: [.streaming, .toolCalling, .reasoning],
                    contextWindow: 200_000
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/messages")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "test-key")
            XCTAssertEqual(request.value(forHTTPHeaderField: "anthropic-version"), "2023-06-01")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "claude-sonnet-4-6")
            XCTAssertEqual(root["max_tokens"] as? Int, 1)
            XCTAssertEqual(root["stream"] as? Bool, false)

            let response = ["id": "msg_validation"]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "ignored", networkManager: networkManager)
        let isValid = try await adapter.validateAPIKey("test-key")
        XCTAssertTrue(isValid)
    }

    func testOpenCodeGoRoutesMiniMaxAndQwenToAnthropicMessagesEndpoint() {
        // OpenCode Go serves MiniMax + Qwen via the Anthropic /messages endpoint
        // (@ai-sdk/anthropic); DeepSeek/GLM/Kimi/MiMo/Hy3 use OpenAI /chat/completions.
        for id in ["minimax-m3", "minimax-m2.7", "qwen4-max", "qwen3.8-max", "qwen3.8-flash", "qwen3.7-max", "qwen3.7-plus", "qwen3.6-plus", "claude-opus-4-8"] {
            XCTAssertTrue(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint(id), "\(id) should route to /messages")
        }
        for id in ["deepseek-v4-pro", "deepseek-v4-flash-vision-exp", "glm-5", "kimi-k3", "kimi-k2.6", "kimi-k2.7-code", "mimo-v2.5-pro", "hy3-preview", "hy4-preview", "longcat-2.0"] {
            XCTAssertFalse(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint(id), "\(id) should route to /chat/completions")
        }
        // Routing is exact-ID, not prefix: unknown minimax-/qwen IDs must NOT auto-route.
        for id in ["minimax-future-x", "qwen-experimental", "qwen4-max-custom"] {
            XCTAssertFalse(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint(id), "\(id) is unknown and must not prefix-match to /messages")
        }
    }

    func testOpenCodeGoValidateAPIKeyUsesMessagesEndpointForMiniMaxModel() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "opencode",
            name: "OpenCode Go",
            type: .opencodeGo,
            apiKey: "ignored",
            models: [
                ModelInfo(
                    id: "minimax-m3",
                    name: "MiniMax M3",
                    capabilities: [.streaming, .toolCalling, .reasoning],
                    contextWindow: 1_048_576
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/messages")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "test-key")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "minimax-m3")

            let response = ["id": "msg_validation"]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "ignored", networkManager: networkManager)
        let isValid = try await adapter.validateAPIKey("test-key")
        XCTAssertTrue(isValid)
    }

    func testOpenCodeGoEndpointRoutingMatrixMatchesPublishedDocsTable() {
        // opencode.ai/docs/go publishes a per-model endpoint table. Every model must land on
        // exactly one of the three routes, matched by exact ID.
        for id in ["grok-4.5", "hy3", "hy4-preview", "glm-5.3", "glm-5.3-flash", "glm-5.2", "glm-5.1", "ox-alpha-free", "kimi-k3", "kimi-k2.7-code",
                   "kimi-k2.6", "deepseek-v4-pro", "deepseek-v4-flash", "deepseek-v4-flash-vision-exp", "mimo-v2.6-pro", "mimo-v2.6-flash", "mimo-v2.5", "mimo-v2.5-pro", "longcat-2.0"] {
            XCTAssertFalse(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint(id), "\(id) → /chat/completions")
            XCTAssertFalse(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint(id), "\(id) → /chat/completions")
        }
        // grok-4.6 replaced grok-4.5 at the top of opencode.ai/docs/go and moved to /responses.
        XCTAssertTrue(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint("grok-4.7"))
        XCTAssertTrue(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint("grok-4.6"))
        XCTAssertTrue(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint("Grok-4.6"))
        XCTAssertFalse(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint("grok-4.7-fast"))
        XCTAssertFalse(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint("grok-4.6"))
        XCTAssertFalse(OpenCodeGoAdapter.usesMuseSparkResponsesEndpoint("grok-4.6"))
        for id in ["minimax-m3", "minimax-m2.7", "minimax-m2.5", "qwen3.8-max", "qwen3.8-flash", "qwen3.7-max", "qwen3.7-plus", "qwen3.6-plus"] {
            XCTAssertTrue(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint(id), "\(id) → /messages")
            XCTAssertFalse(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint(id), "\(id) → /messages")
        }
        XCTAssertTrue(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint("gpt-5.6-luna"))
        XCTAssertTrue(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint("GPT-5.6-Luna"))
        XCTAssertFalse(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint("gpt-5.6-luna"))
        // Muse Spark 1.2 Contributor is the second Go Responses model (opencode.ai/docs/go,
        // page updated 2026-08-19). Exact ID only — Standard-tier Muse Spark is not on Go.
        for id in ["muse-spark-1.2", "muse-spark-1.2-contributor", "muse-spark-1.3", "muse-spark-1.3-contributor"] {
            XCTAssertTrue(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint(id), "\(id) → /responses")
            XCTAssertTrue(OpenCodeGoAdapter.usesMuseSparkResponsesEndpoint(id), "\(id) → MetaAdapter replay")
            XCTAssertFalse(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint(id), "\(id) must not inherit /messages")
        }
        XCTAssertTrue(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint("Muse-Spark-1.2"))
        XCTAssertTrue(OpenCodeGoAdapter.usesMuseSparkResponsesEndpoint("Muse-Spark-1.2"))
        XCTAssertFalse(OpenCodeGoAdapter.usesMuseSparkResponsesEndpoint("gpt-5.6-luna"))
        for id in ["muse-spark-1.1", "muse-spark-1.2-custom"] {
            XCTAssertFalse(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint(id), "\(id) must not prefix-match")
            XCTAssertFalse(OpenCodeGoAdapter.usesMuseSparkResponsesEndpoint(id), "\(id) must not prefix-match")
            XCTAssertFalse(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint(id), "\(id) must not inherit /messages")
        }
        // Exact-ID only: the sibling GPT-5.6 tiers are not on OpenCode Go.
        for id in ["gpt-5.6-sol", "gpt-5.6-terra", "gpt-5.6", "gpt-5.6-luna-pro"] {
            XCTAssertFalse(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint(id), "\(id) must not prefix-match")
        }
        // grok-4.5 stays on /chat/completions; near-miss grok-4.6 IDs must not inherit /responses.
        for id in ["grok-4.6-custom", "grok-4.6-fast", "grok-4.5"] {
            XCTAssertFalse(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint(id), "\(id) must not prefix-match")
        }
        // Routing stays exact-ID for the new flagship too: qwen3.8-max is served, but a
        // near-miss sibling must not inherit its route.
        XCTAssertTrue(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint("qwen3.8-max"))
        XCTAssertTrue(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint("Qwen3.8-Max"))
        XCTAssertTrue(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint("qwen3.8-flash"))
        XCTAssertTrue(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint("Qwen3.8-Flash"))
        for id in ["qwen3.8-max-preview", "qwen3.8-plus", "qwen3.8", "qwen3.8-flash-preview"] {
            XCTAssertFalse(OpenCodeGoAdapter.usesAnthropicMessagesEndpoint(id), "\(id) must not prefix-match")
        }
    }

    /// Go rejects inference calls that omit `x-opencode-session` with 400 MissingSessionID.
    /// The value has to stay stable per conversation and differ across conversations.
    func testOpenCodeGoSendsConversationSessionHeaderOnEveryRoute() async throws {
        let routes: [(modelID: String, endpoint: String, streaming: Bool)] = [
            ("glm-5.3", "https://opencode.ai/zen/go/v1/chat/completions", false),
            ("qwen3.8-max", "https://opencode.ai/zen/go/v1/messages", true),
            ("grok-4.7", "https://opencode.ai/zen/go/v1/responses", false),
            ("muse-spark-1.3-contributor", "https://opencode.ai/zen/go/v1/responses", false),
        ]

        final class ExpectedRequest: @unchecked Sendable {
            var sessionID: String?
            var endpoint = ""
        }
        let expected = ExpectedRequest()

        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, expected.endpoint)
            XCTAssertEqual(
                request.value(forHTTPHeaderField: OpenCodeGoAdapter.sessionHeaderField),
                expected.sessionID
            )
            let userAgent = try XCTUnwrap(request.value(forHTTPHeaderField: "User-Agent"))
            XCTAssertTrue(userAgent == jinUserAgent || userAgent.hasPrefix("Jin/"), userAgent)
            XCTAssertFalse(userAgent.localizedCaseInsensitiveContains("alamofire"), userAgent)

            if expected.endpoint.hasSuffix("/messages") {
                XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "test-key")
                XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
                return (
                    HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    Data("data: [DONE]\n\n".utf8)
                )
            }

            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
            let payload: [String: Any]
            if expected.endpoint.hasSuffix("/responses") {
                payload = [
                    "id": "resp_session",
                    "output": [["type": "message", "content": [["type": "output_text", "text": "OK"]]]]
                ]
            } else {
                payload = [
                    "id": "cmpl_session",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
            }
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: payload)
            )
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        for route in routes {
            for sessionID in ["conversation-one", "conversation-two"] {
                expected.sessionID = sessionID
                expected.endpoint = route.endpoint
                try await NetworkDebugLogScope.$current.withValue(
                    NetworkDebugLogContext(conversationID: sessionID)
                ) {
                    let stream = try await adapter.sendMessage(
                        messages: [Message(role: .user, content: [.text("hi")])],
                        modelID: route.modelID,
                        controls: GenerationControls(),
                        tools: [],
                        streaming: route.streaming
                    )
                    for try await _ in stream {}
                }
            }
        }

        expected.sessionID = nil
        expected.endpoint = "https://opencode.ai/zen/go/v1/chat/completions"
        let unscoped = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "glm-5.3",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )
        for try await _ in unscoped {}

        expected.sessionID = OpenCodeGoAdapter.keyValidationSessionID
        expected.endpoint = "https://opencode.ai/zen/go/v1/messages"
        let messagesProvider = ProviderConfig(
            id: "opencode",
            name: "OpenCode Go",
            type: .opencodeGo,
            apiKey: "ignored",
            models: [
                ModelInfo(id: "minimax-m3", name: "MiniMax M3", capabilities: [.streaming], contextWindow: 1_048_576)
            ]
        )
        let messagesAdapter = OpenCodeGoAdapter(
            providerConfig: messagesProvider,
            apiKey: "ignored",
            networkManager: networkManager
        )
        let isValid = try await messagesAdapter.validateAPIKey("test-key")
        XCTAssertTrue(isValid)
    }

    func testOpenCodeGoAdapterSendsQwen38MaxOverAnthropicMessagesWithThinkingBudget() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            // opencode.ai/docs/go's endpoint table routes qwen3.8-max to @ai-sdk/anthropic,
            // and a live probe agrees (/responses answers "Model qwen3.8-max is not supported
            // for format openai"), so this send must carry x-api-key — never a Bearer token.
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/messages")
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "test-key")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "qwen3.8-max")

            // Reasoning on this route is an Anthropic thinking budget, not an OpenAI effort
            // string — sending either OpenAI reasoning shape here would be wrong.
            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")
            XCTAssertEqual(thinking["budget_tokens"] as? Int, 10_000)
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["reasoning"])

            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                Data("data: [DONE]\n\n".utf8)
            )
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "qwen3.8-max",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, budgetTokens: 10_000)),
            tools: [],
            streaming: true
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoAdapterSendsQwen38FlashOverAnthropicMessagesWithThinkingBudget() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/messages")
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "test-key")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "qwen3.8-flash")
            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")
            XCTAssertEqual(thinking["budget_tokens"] as? Int, 10_000)
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["reasoning"])

            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                Data("data: [DONE]\n\n".utf8)
            )
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "qwen3.8-flash",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, budgetTokens: 10_000)),
            tools: [],
            streaming: true
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoAdapterSendsDeepSeekV4FlashVisionExpImageURLOnChatCompletions() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")
        let imageData = Data([0x89, 0x50, 0x4E, 0x47])

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
            XCTAssertNil(request.value(forHTTPHeaderField: "x-api-key"))

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "deepseek-v4-flash-vision-exp")
            XCTAssertEqual(root["reasoning_effort"] as? String, "max")
            XCTAssertNil(root["reasoning"])
            XCTAssertNil(root["thinking"])

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 1)
            let userContent = try XCTUnwrap(messages[0]["content"] as? [[String: Any]])
            XCTAssertEqual(userContent[0]["type"] as? String, "text")
            let image = try XCTUnwrap(userContent.first { ($0["type"] as? String) == "image_url" })
            let imagePayload = try XCTUnwrap(image["image_url"] as? [String: Any])
            XCTAssertEqual(imagePayload["url"] as? String, mediaDataURI(mimeType: "image/png", data: imageData))

            let response: [String: Any] = [
                "id": "cmpl_opencode_deepseek_vision",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(
                    role: .user,
                    content: [
                        .text("describe this"),
                        .image(ImageContent(mimeType: "image/png", data: imageData))
                    ]
                )
            ],
            modelID: "deepseek-v4-flash-vision-exp",
            controls: GenerationControls(
                maxTokens: 2048,
                reasoning: ReasoningControls(enabled: true, effort: .max)
            ),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoAdapterOmitsReasoningEffortForLongCat20() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "longcat-2.0")
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["reasoning"])
            XCTAssertNil(root["thinking"])

            let response: [String: Any] = [
                "id": "cmpl_opencode_longcat",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "longcat-2.0",
            controls: GenerationControls(
                reasoning: ReasoningControls(enabled: true, effort: .high)
            ),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoAdapterRoutesGPT56LunaToResponsesEndpointWithoutPlatformOnlyFields() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            // opencode.ai/docs/go endpoint table: gpt-5.6-luna → /zen/go/v1/responses.
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/responses")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])

            XCTAssertEqual(root["model"] as? String, "gpt-5.6-luna")
            XCTAssertNotNil(root["input"])
            XCTAssertNil(root["messages"])  // Responses shape, not chat/completions
            XCTAssertEqual(root["max_output_tokens"] as? Int, 4096)
            XCTAssertNil(root["max_tokens"])

            // On /responses the NESTED reasoning object is the correct shape — the top-level
            // `reasoning_effort` string is the /chat/completions-only workaround.
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "xhigh")
            XCTAssertNil(root["reasoning_effort"])

            // OpenAI-platform-only fields must never reach the strict Go gateway.
            XCTAssertNil(reasoning["summary"])
            XCTAssertNil(reasoning["mode"])
            XCTAssertNil(reasoning["context"])
            XCTAssertNil(root["service_tier"])
            XCTAssertNil(root["prompt_cache_key"])
            XCTAssertNil(root["prompt_cache_retention"])
            XCTAssertNil(root["text"])          // no text.verbosity
            XCTAssertNil(root["include"])
            XCTAssertNil(root["temperature"])   // models.dev marks this model temperature:false
            XCTAssertNil(root["top_p"])
            let toolTypes = (root["tools"] as? [[String: Any]] ?? []).compactMap { $0["type"] as? String }
            XCTAssertFalse(toolTypes.contains("code_interpreter"))
            XCTAssertFalse(toolTypes.contains("web_search"))

            let response: [String: Any] = [
                "id": "resp_opencode_luna",
                "output": [["type": "message", "content": [["type": "output_text", "text": "OK"]]]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        var controls = GenerationControls(
            temperature: 0.7,
            maxTokens: 4096,
            reasoning: ReasoningControls(
                enabled: true,
                effort: .xhigh,
                summary: .auto,
                mode: .pro,
                context: .allTurns
            )
        )
        controls.topP = 0.9
        controls.textVerbosity = .high
        controls.openAIServiceTier = .priority
        controls.contextCache = ContextCacheControls(mode: .implicit, ttl: .hour1, cacheKey: "k")
        controls.codeExecution = CodeExecutionControls(enabled: true)
        controls.webSearch = WebSearchControls(enabled: true)
        controls.providerSpecific = ["reasoning": AnyCodable(["effort": "low"])]

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "gpt-5.6-luna",
            controls: controls,
            tools: [],
            streaming: false
        )

        var messageID: String?
        for try await event in stream {
            if case .messageStart(let value) = event { messageID = value }
        }
        XCTAssertEqual(messageID, "resp_opencode_luna")
    }

    func testOpenCodeGoAdapterRoutesGrok46ToResponsesWithXHighEffortAndSampling() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            // opencode.ai/docs/go endpoint table: grok-4.6 → /zen/go/v1/responses via @ai-sdk/openai.
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/responses")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])

            XCTAssertEqual(root["model"] as? String, "grok-4.6")
            XCTAssertNotNil(root["input"])
            XCTAssertNil(root["messages"])
            XCTAssertEqual(root["max_output_tokens"] as? Int, 4096)
            XCTAssertNil(root["max_tokens"])

            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "xhigh")
            XCTAssertNil(root["reasoning_effort"])

            // OpenAI-platform-only fields must never reach the strict Go gateway.
            XCTAssertNil(reasoning["summary"])
            XCTAssertNil(reasoning["mode"])
            XCTAssertNil(reasoning["context"])
            XCTAssertNil(root["service_tier"])
            XCTAssertNil(root["prompt_cache_key"])
            XCTAssertNil(root["prompt_cache_retention"])
            XCTAssertNil(root["text"])
            XCTAssertNil(root["include"])
            // Unlike gpt-5.6-luna, grok-4.6 accepts sampling with reasoning enabled
            // (models.dev `opencode-go` temperature:true; docs.x.ai lists no sampling lock).
            XCTAssertEqual(root["temperature"] as? Double, 0.7)
            XCTAssertEqual(root["top_p"] as? Double, 0.9)
            let toolTypes = (root["tools"] as? [[String: Any]] ?? []).compactMap { $0["type"] as? String }
            XCTAssertFalse(toolTypes.contains("code_interpreter"))
            XCTAssertFalse(toolTypes.contains("web_search"))

            let response: [String: Any] = [
                "id": "resp_opencode_grok46",
                "output": [["type": "message", "content": [["type": "output_text", "text": "OK"]]]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        var controls = GenerationControls(
            temperature: 0.7,
            maxTokens: 4096,
            reasoning: ReasoningControls(
                enabled: true,
                effort: .xhigh,
                summary: .auto,
                mode: .pro,
                context: .allTurns
            )
        )
        controls.topP = 0.9
        controls.textVerbosity = .high
        controls.openAIServiceTier = .priority
        controls.contextCache = ContextCacheControls(mode: .implicit, ttl: .hour1, cacheKey: "k")
        controls.codeExecution = CodeExecutionControls(enabled: true)
        controls.webSearch = WebSearchControls(enabled: true)
        controls.providerSpecific = ["reasoning": AnyCodable(["effort": "low"])]

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "grok-4.6",
            controls: controls,
            tools: [],
            streaming: false
        )

        var messageID: String?
        for try await event in stream {
            if case .messageStart(let value) = event { messageID = value }
        }
        XCTAssertEqual(messageID, "resp_opencode_grok46")
    }

    func testOpenCodeGoAdapterOmitsReasoningObjectForDisabledGrok46() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/responses")
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "grok-4.6")
            // Always-on: Off omits the object rather than sending effort "none" (HTTP 400).
            XCTAssertNil(root["reasoning"])
            XCTAssertNil(root["reasoning_effort"])

            let response: [String: Any] = [
                "id": "resp_opencode_grok46_off",
                "output": [["type": "message", "content": [["type": "output_text", "text": "OK"]]]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "grok-4.6",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false, effort: ReasoningEffort.none)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoAdapterMapsHy3EffortsToLowHighOnly() async throws {
        // Hy3 accepts only low/high — "medium" is not a valid reasoning_effort for the family.
        for (effort, expected) in [(ReasoningEffort.low, "low"), (.medium, "high"), (.high, "high")] {
            let (configuration, protocolType) = makeMockedSessionConfiguration()
            let networkManager = NetworkManager(configuration: configuration)
            let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

            protocolType.requestHandler = { request in
                XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
                let body = try XCTUnwrap(requestBodyData(request))
                let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
                XCTAssertEqual(root["model"] as? String, "hy3")
                XCTAssertEqual(root["reasoning_effort"] as? String, expected)
                XCTAssertNil(root["reasoning"])

                let response: [String: Any] = [
                    "id": "cmpl_opencode_hy3",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
            }

            let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hi")])],
                modelID: "hy3",
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort)),
                tools: [],
                streaming: false
            )
            for try await _ in stream {}
        }
    }

    func testOpenCodeGoAdapterOmitsReasoningEffortForHy3WhenReasoningDisabled() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            // "none" is expressed by omitting the field — the gateway rejects an invalid value.
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_opencode_hy3_off",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "hy3",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoAdapterMapsHy4PreviewEffortsToHighOnly() async throws {
        for effort in [ReasoningEffort.low, .medium, .high] {
            let (configuration, protocolType) = makeMockedSessionConfiguration()
            let networkManager = NetworkManager(configuration: configuration)
            let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

            protocolType.requestHandler = { request in
                XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
                let body = try XCTUnwrap(requestBodyData(request))
                let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
                XCTAssertEqual(root["model"] as? String, "hy4-preview")
                XCTAssertEqual(root["reasoning_effort"] as? String, "high")
                XCTAssertNil(root["reasoning"])

                let response: [String: Any] = [
                    "id": "cmpl_opencode_hy4",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
            }

            let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hi")])],
                modelID: "hy4-preview",
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort)),
                tools: [],
                streaming: false
            )
            for try await _ in stream {}
        }
    }

    func testOpenCodeGoAdapterOmitsReasoningEffortForHy4PreviewWhenReasoningDisabled() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_opencode_hy4_off",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "hy4-preview",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoAdapterSendsGrok45OnChatCompletionsWithStandardEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            // The Go gateway rejects grok-4.5 on /messages ("not supported for format anthropic").
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "grok-4.5")
            XCTAssertEqual(root["reasoning_effort"] as? String, "medium")
            XCTAssertNil(root["reasoning"])
            // Unlike gpt-5.6-luna, Grok 4.5 does accept sampling parameters.
            XCTAssertEqual(root["temperature"] as? Double, 0.1)

            let response: [String: Any] = [
                "id": "cmpl_opencode_grok45",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "grok-4.5",
            controls: GenerationControls(
                temperature: 0.1,
                reasoning: ReasoningControls(enabled: true, effort: .medium)
            ),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoAdapterOmitsTemperatureForFixedTempKimiModels() async throws {
        // Kimi K3 / K2.7 Code (and K2.5 / K2.6) reject non-default temperatures with
        // HTTP 400 ("invalid temperature: only 1 is allowed for this model"). Assistant
        // defaults of 0.1 must never reach the gateway — omit the field entirely so the
        // upstream applies the only legal value.
        let fixedTempModelIDs = ["kimi-k3", "kimi-k2.7-code", "kimi-k2.6", "kimi-k2.5"]
        for modelID in fixedTempModelIDs {
            XCTAssertFalse(
                OpenCodeGoAdapter.supportsCustomTemperature(modelID),
                "\(modelID) must be treated as fixed-temperature"
            )
        }
        XCTAssertTrue(OpenCodeGoAdapter.supportsCustomTemperature("glm-5.2"))
        XCTAssertTrue(OpenCodeGoAdapter.supportsCustomTemperature("glm-5.3"))
        XCTAssertTrue(OpenCodeGoAdapter.supportsCustomTemperature("ox-alpha-free"))
        XCTAssertTrue(OpenCodeGoAdapter.supportsCustomTemperature("grok-4.5"))
        // Unknown kimi-* IDs must not prefix-match into the fixed-temp set.
        XCTAssertTrue(OpenCodeGoAdapter.supportsCustomTemperature("kimi-k4"))

        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")
        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        for modelID in fixedTempModelIDs {
            protocolType.requestHandler = { request in
                XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/chat/completions")
                let body = try XCTUnwrap(requestBodyData(request))
                let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
                XCTAssertEqual(root["model"] as? String, modelID)
                XCTAssertNil(root["temperature"], "\(modelID) must omit temperature (gateway rejects non-default)")
                // Go's live model list says `top_p: false` for K3; the older models still take it.
                XCTAssertEqual(root["top_p"] as? Double, modelID == "kimi-k3" ? nil : 0.95)
                XCTAssertEqual(root["max_tokens"] as? Int, 256)

                let response: [String: Any] = [
                    "id": "cmpl_opencode_\(modelID)",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
            }

            var controls = GenerationControls(
                temperature: 0.1,
                maxTokens: 256
            )
            controls.topP = 0.95
            // Stale providerSpecific temperature must also be stripped.
            controls.providerSpecific = ["temperature": AnyCodable(0.7)]

            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hi")])],
                modelID: modelID,
                controls: controls,
                tools: [],
                streaming: false
            )
            for try await _ in stream {}
        }
    }

    func testOpenCodeGoValidateAPIKeyUsesResponsesEndpointForGPT56Luna() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "opencode",
            name: "OpenCode Go",
            type: .opencodeGo,
            apiKey: "ignored",
            models: [
                ModelInfo(
                    id: "gpt-5.6-luna",
                    name: "GPT-5.6 Luna",
                    capabilities: [.streaming, .toolCalling, .reasoning],
                    contextWindow: 1_050_000
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/responses")
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "gpt-5.6-luna")
            XCTAssertEqual(root["input"] as? String, "hi")
            XCTAssertNil(root["messages"])

            let data = try JSONSerialization.data(withJSONObject: ["id": "resp_validation"])
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "ignored", networkManager: networkManager)
        let isValid = try await adapter.validateAPIKey("test-key")
        XCTAssertTrue(isValid)
    }

    func testOpenCodeGoValidateAPIKeyUsesResponsesEndpointForGrok46() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "opencode",
            name: "OpenCode Go",
            type: .opencodeGo,
            apiKey: "ignored",
            models: [
                ModelInfo(
                    id: "grok-4.6",
                    name: "Grok 4.6",
                    capabilities: [.streaming, .toolCalling, .reasoning],
                    contextWindow: 500_000
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/responses")
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "grok-4.6")
            XCTAssertEqual(root["input"] as? String, "hi")
            XCTAssertNil(root["messages"])

            let data = try JSONSerialization.data(withJSONObject: ["id": "resp_validation_grok46"])
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "ignored", networkManager: networkManager)
        let isValid = try await adapter.validateAPIKey("test-key")
        XCTAssertTrue(isValid)
    }

    func testOpenCodeGoMuseSparkMapsReasoningEffortBandAndOmitsMax() {
        for id in ["muse-spark-1.2", "muse-spark-1.2-contributor", "muse-spark-1.3", "muse-spark-1.3-contributor"] {
            XCTAssertEqual(
                OpenAIResponsesRequestSupport.mappedReasoningEffort(
                    .minimal,
                    providerType: .opencodeGo,
                    modelID: id
                ),
                "minimal",
                id
            )
            XCTAssertEqual(
                OpenAIResponsesRequestSupport.mappedReasoningEffort(
                    .max,
                    providerType: .opencodeGo,
                    modelID: id
                ),
                "xhigh",
                id
            )
        }
        // GPT-5.6 Luna dropped `minimal`; a stale Minimal control still folds to low.
        XCTAssertEqual(
            OpenAIResponsesRequestSupport.mappedReasoningEffort(
                .minimal,
                providerType: .opencodeGo,
                modelID: "gpt-5.6-luna"
            ),
            "low"
        )
        // grok-4.6 accepts xhigh verbatim and clamps max (not a Grok value) to xhigh.
        XCTAssertEqual(
            OpenAIResponsesRequestSupport.mappedReasoningEffort(
                .xhigh,
                providerType: .opencodeGo,
                modelID: "grok-4.6"
            ),
            "xhigh"
        )
        XCTAssertEqual(
            OpenAIResponsesRequestSupport.mappedReasoningEffort(
                .max,
                providerType: .opencodeGo,
                modelID: "grok-4.6"
            ),
            "xhigh"
        )
        XCTAssertEqual(
            OpenAIResponsesRequestSupport.mappedReasoningEffort(
                .minimal,
                providerType: .opencodeGo,
                modelID: "grok-4.6"
            ),
            "low"
        )
    }

    func testOpenCodeGoAdapterRoutesMuseSparkContributorToResponsesWithMetaSamplingAndNativePDF() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/responses")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
            XCTAssertFalse(
                request.url?.absoluteString.contains("/files") == true,
                "Go must not attempt a hosted /files upload"
            )

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])

            XCTAssertEqual(root["model"] as? String, "muse-spark-1.2-contributor")
            XCTAssertNotNil(root["input"])
            XCTAssertNil(root["messages"])
            XCTAssertEqual(root["max_output_tokens"] as? Int, 4096)
            XCTAssertNil(root["max_tokens"])

            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "minimal")
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(reasoning["summary"])
            XCTAssertNil(reasoning["mode"])
            XCTAssertNil(reasoning["context"])
            XCTAssertNil(root["service_tier"])
            XCTAssertNil(root["prompt_cache_key"])
            XCTAssertNil(root["prompt_cache_retention"])
            XCTAssertNil(root["text"])
            XCTAssertEqual(root["store"] as? Bool, false)
            let include = try XCTUnwrap(root["include"] as? [String])
            XCTAssertTrue(include.contains("reasoning.encrypted_content"))
            XCTAssertFalse(include.contains("web_search_call.results"))
            XCTAssertEqual(root["temperature"] as? Double, 0.8)
            // Meta documents temperature XOR top_p; both knobs were set, so top_p drops.
            XCTAssertNil(root["top_p"])

            let toolTypes = (root["tools"] as? [[String: Any]] ?? []).compactMap { $0["type"] as? String }
            XCTAssertFalse(toolTypes.contains("code_interpreter"))
            XCTAssertFalse(toolTypes.contains("web_search"))

            let input = try XCTUnwrap(root["input"] as? [[String: Any]])
            XCTAssertEqual(input.count, 1)
            let content = try XCTUnwrap(input[0]["content"] as? [[String: Any]])
            XCTAssertTrue(content.contains(where: { ($0["type"] as? String) == "input_text" }))
            XCTAssertTrue(content.contains(where: { ($0["type"] as? String) == "input_image" }))
            let filePart = try XCTUnwrap(content.first(where: { ($0["type"] as? String) == "input_file" }))
            XCTAssertEqual(filePart["filename"] as? String, "notes.pdf")
            let fileData = try XCTUnwrap(filePart["file_data"] as? String)
            XCTAssertTrue(fileData.hasPrefix("data:application/pdf"))
            XCTAssertNil(filePart["file_id"], "inline file_data, not a hosted file_id")

            let response: [String: Any] = [
                "id": "resp_opencode_muse",
                "output": [["type": "message", "content": [["type": "output_text", "text": "OK"]]]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        var controls = GenerationControls(
            temperature: 0.8,
            maxTokens: 4096,
            reasoning: ReasoningControls(
                enabled: true,
                effort: .minimal,
                summary: .auto,
                mode: .pro,
                context: .allTurns
            )
        )
        controls.topP = 0.9
        controls.pdfProcessingMode = .native
        controls.textVerbosity = .high
        controls.openAIServiceTier = .priority
        controls.contextCache = ContextCacheControls(mode: .implicit, ttl: .hour1, cacheKey: "k")
        controls.codeExecution = CodeExecutionControls(enabled: true)
        controls.webSearch = WebSearchControls(enabled: true)

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(role: .user, content: [
                    .text("hi"),
                    .image(ImageContent(mimeType: "image/png", data: Data("PNG".utf8), url: nil)),
                    .file(FileContent(
                        mimeType: "application/pdf",
                        filename: "notes.pdf",
                        data: Data("%PDF-1.7".utf8)
                    ))
                ])
            ],
            modelID: "muse-spark-1.2-contributor",
            controls: controls,
            tools: [],
            streaming: false
        )

        var messageID: String?
        for try await event in stream {
            if case .messageStart(let value) = event { messageID = value }
        }
        XCTAssertEqual(messageID, "resp_opencode_muse")
    }

    func testOpenCodeGoAdapterRoutesMuseSpark12StandardToResponsesWithEffort() async throws {
        // The live Go catalog's Standard ID is what the picker shows as `muse-spark-1.2`.
        // It must hit /responses and send Meta's effort string, not /chat/completions.
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/responses")
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "muse-spark-1.2")
            XCTAssertNil(root["messages"])
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "high")
            XCTAssertNil(root["reasoning_effort"])

            let response: [String: Any] = [
                "id": "resp_opencode_muse_12",
                "output": [["type": "message", "content": [["type": "output_text", "text": "OK"]]]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "muse-spark-1.2",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .high)),
            tools: [],
            streaming: false
        )
        var messageID: String?
        for try await event in stream {
            if case .messageStart(let value) = event { messageID = value }
        }
        XCTAssertEqual(messageID, "resp_opencode_muse_12")
    }

    func testOpenCodeGoMuseSparkReplaysEncryptedReasoningTaggedAsOpenCodeGo() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(id: "opencode", name: "OpenCode Go", type: .opencodeGo, apiKey: "ignored")

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/responses")
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            let input = try XCTUnwrap(root["input"] as? [[String: Any]])

            XCTAssertEqual(input.count, 5)
            XCTAssertEqual(input[0]["role"] as? String, "user")
            XCTAssertEqual(input[1]["type"] as? String, "reasoning")
            XCTAssertEqual(input[1]["encrypted_content"] as? String, "enc_go_tool_loop")
            XCTAssertEqual(input[1]["id"] as? String, "rs_go")
            XCTAssertEqual(input[2]["role"] as? String, "assistant")
            XCTAssertEqual(input[3]["type"] as? String, "function_call")
            XCTAssertEqual(input[4]["type"] as? String, "function_call_output")
            XCTAssertEqual(
                input.filter { ($0["type"] as? String) == "reasoning" }.count,
                1,
                "foreign Anthropic redacted must not be replayed"
            )

            let response: [String: Any] = [
                "id": "resp_go_replay",
                "output": [["type": "message", "content": [["type": "output_text", "text": "ok"]]]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let priorAssistant = Message(
            role: .assistant,
            content: [
                .redactedThinking(RedactedThinkingBlock(
                    data: "enc_go_tool_loop",
                    provider: ProviderType.opencodeGo.rawValue,
                    id: "rs_go"
                )),
                .redactedThinking(RedactedThinkingBlock(
                    data: "anthropic-blob",
                    provider: ProviderType.anthropic.rawValue
                )),
                .text("calling tool")
            ],
            toolCalls: [
                ToolCall(id: "call_1", name: "lookup", arguments: ["q": AnyCodable("x")])
            ]
        )
        let toolResult = Message(
            role: .tool,
            content: [.text("result")],
            toolResults: [
                ToolResult(toolCallID: "call_1", toolName: "lookup", content: "result")
            ]
        )

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(role: .user, content: [.text("go")]),
                priorAssistant,
                toolResult
            ],
            modelID: "muse-spark-1.2",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .high)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenCodeGoValidateAPIKeyUsesResponsesEndpointForMuseSparkContributor() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "opencode",
            name: "OpenCode Go",
            type: .opencodeGo,
            apiKey: "ignored",
            models: [
                ModelInfo(
                    id: "muse-spark-1.2-contributor",
                    name: "Muse Spark 1.2 Contributor",
                    capabilities: [.streaming, .toolCalling, .reasoning],
                    contextWindow: 1_048_576
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/zen/go/v1/responses")
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "muse-spark-1.2-contributor")
            XCTAssertEqual(root["input"] as? String, "hi")
            XCTAssertNil(root["messages"])

            let data = try JSONSerialization.data(withJSONObject: ["id": "resp_validation_muse"])
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenCodeGoAdapter(providerConfig: providerConfig, apiKey: "ignored", networkManager: networkManager)
        let isValid = try await adapter.validateAPIKey("test-key")
        XCTAssertTrue(isValid)
    }

    func testOpenRouterAdapterOmitsSamplingForGemini37Flash() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])

            XCTAssertEqual(root["model"] as? String, "google/gemini-3.7-flash")
            // Google's 3.7 migration guide says to strip temperature/top_p/top_k; the proxied
            // path has to honour that too, not just the native Gemini/Vertex builders.
            XCTAssertNil(root["temperature"])
            XCTAssertNil(root["top_p"])
            XCTAssertEqual(root["max_tokens"] as? Int, 1024)

            let response: [String: Any] = [
                "id": "cmpl_or_gemini",
                "choices": [
                    ["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "google/gemini-3.7-flash",
            controls: GenerationControls(temperature: 0.1, maxTokens: 1024, topP: 0.9),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterOmitsWebPluginWhenModelWebSearchOverrideIsDisabled() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelInfo(
                    id: "openai/gpt-5",
                    name: "openai/gpt-5",
                    capabilities: [.streaming, .toolCalling, .reasoning],
                    contextWindow: 128_000,
                    reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
                    overrides: ModelOverrides(webSearchSupported: false)
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertNil(root["plugins"])

            let response: [String: Any] = [
                "id": "cmpl_or_no_web_plugin",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "openai/gpt-5",
            controls: GenerationControls(webSearch: WebSearchControls(enabled: true)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterSendsXHighEffortForGPT52Models() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "xhigh")

            let response: [String: Any] = [
                "id": "cmpl_or_xhigh",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "openai/gpt-5.2",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterSendsBooleanReasoningForToggleOnlyModels() async throws {
        // Toggle-only models (poolside/laguna-xs-2.1, nex-agi/nex-n2-mini) have a nil
        // effort by normalization; the adapter must send OpenRouter's boolean form
        // instead of misreading nil as "none" and silently disabling reasoning.
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )
        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let stubResponse: [String: Any] = [
            "id": "cmpl_or_toggle",
            "choices": [
                [
                    "message": ["role": "assistant", "content": "OK"],
                    "finish_reason": "stop"
                ]
            ]
        ]

        // Enabled toggle (effort nil) -> reasoning: {enabled: true}.
        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "poolside/laguna-xs-2.1")
            XCTAssertEqual(root["include_reasoning"] as? Bool, true)
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["enabled"] as? Bool, true)
            XCTAssertNil(reasoning["effort"])
            // Toggle models keep sampling controls (temperature is supported).
            XCTAssertEqual(root["temperature"] as? Double, 0.7)

            let data = try JSONSerialization.data(withJSONObject: stubResponse)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let enabledStream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "poolside/laguna-xs-2.1",
            controls: GenerationControls(
                temperature: 0.7,
                reasoning: ReasoningControls(enabled: true)
            ),
            tools: [],
            streaming: false
        )
        for try await _ in enabledStream {}

        // Disabled toggle -> reasoning: {enabled: false}, no effort string.
        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "nex-agi/nex-n2-mini")
            XCTAssertEqual(root["include_reasoning"] as? Bool, false)
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["enabled"] as? Bool, false)
            XCTAssertNil(reasoning["effort"])

            let data = try JSONSerialization.data(withJSONObject: stubResponse)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let disabledStream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "nex-agi/nex-n2-mini",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )
        for try await _ in disabledStream {}
    }

    func testOpenRouterAdapterSendsToggleReasoningAndToolsForDots3NotePreview() async throws {
        // OpenRouter's live dots3-note preview endpoint accepts reasoning / include_reasoning
        // / tools / temperature / top_p, but not reasoning_effort (verified 2026-08-15).
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )
        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let stubResponse: [String: Any] = [
            "id": "cmpl_or_dots3",
            "choices": [
                [
                    "message": ["role": "assistant", "content": "OK"],
                    "finish_reason": "stop"
                ]
            ]
        ]

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "dots-studio/dots-3-note-preview:free")
            XCTAssertEqual(root["include_reasoning"] as? Bool, true)
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["enabled"] as? Bool, true)
            XCTAssertNil(reasoning["effort"])
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertEqual(root["temperature"] as? Double, 1.0)
            XCTAssertEqual(root["top_p"] as? Double, 0.95)
            XCTAssertEqual(root["max_tokens"] as? Int, 81_920)

            let tools = try XCTUnwrap(root["tools"] as? [[String: Any]])
            XCTAssertEqual(tools.count, 1)
            let function = try XCTUnwrap(tools[0]["function"] as? [String: Any])
            XCTAssertEqual(function["name"] as? String, "lookup_status")

            let data = try JSONSerialization.data(withJSONObject: stubResponse)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let tool = ToolDefinition(
            id: "tool_1",
            name: "lookup_status",
            description: "Lookup a project status.",
            parameters: ParameterSchema(
                properties: [
                    "id": PropertySchema(type: "string", description: "Project ID")
                ],
                required: ["id"]
            ),
            source: .builtin
        )

        let enabledStream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "dots-studio/dots-3-note-preview:free",
            controls: GenerationControls(
                temperature: 1.0,
                maxTokens: 81_920,
                topP: 0.95,
                reasoning: ReasoningControls(enabled: true)
            ),
            tools: [tool],
            streaming: false
        )
        for try await _ in enabledStream {}

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "dots-studio/dots-3-note-preview:free")
            XCTAssertEqual(root["include_reasoning"] as? Bool, false)
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["enabled"] as? Bool, false)
            XCTAssertNil(reasoning["effort"])

            let data = try JSONSerialization.data(withJSONObject: stubResponse)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let disabledStream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "dots-studio/dots-3-note-preview:free",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )
        for try await _ in disabledStream {}
    }

    func testOpenRouterAdapterOmitsReasoningShapeForKimiK3() async throws {
        // Kimi K3 is reasoning-mandatory with a max-only effort, so its catalog
        // record keeps reasoningConfig nil: even when stale persisted controls carry
        // ReasoningControls(enabled: true), the adapter must send NO reasoning shape
        // at all and let OpenRouter apply its default max effort.
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelInfo(
                    id: "moonshotai/kimi-k3",
                    name: "Kimi K3",
                    capabilities: [.streaming, .toolCalling, .reasoning],
                    contextWindow: 1_048_576,
                    reasoningConfig: nil
                )
            ]
        )
        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "moonshotai/kimi-k3")
            XCTAssertNil(root["reasoning"])
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["include_reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_or_kimi_k3",
                "choices": [
                    [
                        "message": ["role": "assistant", "content": "OK"],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "moonshotai/kimi-k3",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenRouterAdapterSendsNestedXHighEffortForDeepSeekV4Models() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "deepseek/deepseek-v4-pro")
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertEqual(root["include_reasoning"] as? Bool, true)

            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "xhigh")

            let response: [String: Any] = [
                "id": "cmpl_or_deepseek_v4",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "deepseek/deepseek-v4-pro",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterSendsMaxEffortForDeepSeekV4Pro0813() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "deepseek/deepseek-v4-pro-0813")
            XCTAssertNil(root["reasoning_effort"])
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "max")

            let response: [String: Any] = [
                "id": "cmpl_or_deepseek_v4_0813",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "deepseek/deepseek-v4-pro-0813",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    /// A model whose catalog record claims `.videoInput` must get both flavours of
    /// `video_url`: local bytes inlined as a base64 data URL, and an already-remote clip
    /// forwarded by URL. `qwen/qwen3.8-27b` was verified live on 2026-08-22.
    func testOpenRouterAdapterSendsInlineAndRemoteVideoURLForVideoCapableModel() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )
        let videoData = Data([0x00, 0x01, 0x02])
        let remoteVideo = try XCTUnwrap(URL(string: "https://cdn.example.com/clip.mp4"))

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "qwen/qwen3.8-27b")

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            let userContent = try XCTUnwrap(messages[0]["content"] as? [[String: Any]])
            XCTAssertEqual(userContent[0]["type"] as? String, "text")
            let inlineVideo = try XCTUnwrap(userContent.first {
                ($0["type"] as? String) == "video_url"
                    && (($0["video_url"] as? [String: Any])?["url"] as? String)?.hasPrefix("data:") == true
            })
            let inlinePayload = try XCTUnwrap(inlineVideo["video_url"] as? [String: Any])
            XCTAssertEqual(inlinePayload["url"] as? String, mediaDataURI(mimeType: "video/mp4", data: videoData))
            XCTAssertNil(inlineVideo["fps"])
            XCTAssertNotNil(userContent.first {
                ($0["type"] as? String) == "video_url"
                    && (($0["video_url"] as? [String: Any])?["url"] as? String) == remoteVideo.absoluteString
            })
            XCTAssertFalse(
                userContent.contains { ($0["text"] as? String)?.contains("Video attachment omitted") == true }
            )

            let response: [String: Any] = [
                "id": "cmpl_or_qwen38_27b_video",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(
                    role: .user,
                    content: [
                        .text("look"),
                        .video(VideoContent(mimeType: "video/mp4", data: videoData)),
                        .video(VideoContent(mimeType: "video/mp4", url: remoteVideo))
                    ]
                )
            ],
            modelID: "qwen/qwen3.8-27b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    /// Ox Alpha keeps its mandatory max effort, but must NOT be sent video: OpenRouter's
    /// `input_modalities` advertises it while the upstream answers `400 Provider returned
    /// error` for a `video_url` part (live, 2026-08-22). Each dropped clip has to surface
    /// as its own notice so the model knows something was attached.
    func testOpenRouterAdapterSendsMaxEffortAndOmitsVideoForOxAlpha() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )
        let videoData = Data([0x00, 0x01, 0x02])
        let remoteVideo = try XCTUnwrap(URL(string: "https://cdn.example.com/clip.mp4"))

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "stealth/ox-alpha")
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertEqual(root["include_reasoning"] as? Bool, true)
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "max")
            XCTAssertNotEqual(reasoning["effort"] as? String, "xhigh")
            XCTAssertNil(reasoning["enabled"])

            XCTAssertFalse(
                String(decoding: body, as: UTF8.self).contains("video_url"),
                "stealth/ox-alpha rejects video_url upstream; Jin must not send it"
            )
            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            let content = try XCTUnwrap(messages[0]["content"] as? String)
            XCTAssertTrue(content.hasPrefix("look\n"), content)
            XCTAssertTrue(content.contains("Video attachment omitted (video/mp4, 3 bytes)"), content)
            XCTAssertTrue(
                content.contains("Video attachment omitted (video/mp4, \(remoteVideo.absoluteString))"),
                content
            )

            let response: [String: Any] = [
                "id": "cmpl_or_ox_alpha",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(
                    role: .user,
                    content: [
                        .text("look"),
                        .video(VideoContent(mimeType: "video/mp4", data: videoData)),
                        .video(VideoContent(mimeType: "video/mp4", url: remoteVideo))
                    ]
                )
            ],
            modelID: "stealth/ox-alpha",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterMapsDisabledOxAlphaReasoningToLowEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["include_reasoning"] as? Bool, true)
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "low")
            XCTAssertNotEqual(reasoning["effort"] as? String, "none")

            let response: [String: Any] = [
                "id": "cmpl_or_ox_alpha_off",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "stealth/ox-alpha",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    /// A text-only OpenRouter model must not receive `video_url`, and — the regression that
    /// started this — must not receive a message that quietly pretends no attachment existed.
    func testOpenRouterAdapterReplacesVideoWithNoticeForModelsWithoutVideoInput() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )
        let videoData = Data([0x00, 0x01, 0x02])

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "qwen/qwen3.8-2.4t-a95b")
            XCTAssertFalse(String(decoding: body, as: UTF8.self).contains("video_url"))
            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(
                messages[0]["content"] as? String,
                "look\nVideo attachment omitted (video/mp4, 3 bytes): the selected model does not accept video input."
            )

            let response: [String: Any] = [
                "id": "cmpl_or_qwen24t_novideo",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(
                    role: .user,
                    content: [
                        .text("look"),
                        .video(VideoContent(mimeType: "video/mp4", data: videoData))
                    ]
                )
            ],
            modelID: "qwen/qwen3.8-2.4t-a95b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    /// The mixed case: an image the model *can* see plus a video it cannot. The content
    /// becomes a parts array, so the notice has to be injected there too — otherwise the
    /// video vanishes exactly as it did on the plain-string path.
    func testOpenRouterAdapterNoticesVideoAlongsideSupportedImage() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertFalse(String(decoding: body, as: UTF8.self).contains("video_url"))
            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            let userContent = try XCTUnwrap(messages[0]["content"] as? [[String: Any]])
            XCTAssertNotNil(userContent.first { ($0["type"] as? String) == "image_url" })
            let notice = try XCTUnwrap(userContent.first {
                ($0["text"] as? String)?.contains("Video attachment omitted") == true
            })
            XCTAssertEqual(notice["type"] as? String, "text")
            XCTAssertEqual(
                notice["text"] as? String,
                "Video attachment omitted (video/mp4, 3 bytes): the selected model does not accept video input."
            )

            let response: [String: Any] = [
                "id": "cmpl_or_mixed_media",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(
                    role: .user,
                    content: [
                        .text("look"),
                        .image(ImageContent(mimeType: "image/png", data: Data([0x10, 0x11]))),
                        .video(VideoContent(mimeType: "video/mp4", data: Data([0x00, 0x01, 0x02])))
                    ]
                )
            ],
            modelID: "stealth/ox-alpha",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterClampsUnsupportedXHighEffortToHigh() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "high")

            let response: [String: Any] = [
                "id": "cmpl_or_high",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "openai/gpt-5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterParsesReasoningDetailsWhenReasoningFieldIsMissing() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")

            let response: [String: Any] = [
                "id": "cmpl_or_reasoning_details",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "reasoning_details": [
                            [
                                "type": "reasoning.text",
                                "text": "R"
                            ]
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "google/gemini-3-pro-preview",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .low)),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)
        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else {
            return XCTFail("Expected thinkingDelta")
        }
        XCTAssertEqual(reasoning, "R")
    }

    func testOpenRouterImageGenerationModelBuildsModalitiesSeedAndParsesImages() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "openai/gpt-5.4-image-2")
            XCTAssertEqual(root["stream"] as? Bool, false)
            XCTAssertEqual(root["seed"] as? Int, 42)
            XCTAssertNil(root["temperature"])
            XCTAssertNil(root["top_p"])
            XCTAssertNil(root["top_k"])
            XCTAssertNil(root["min_p"])
            XCTAssertNil(root["repetition_penalty"])
            XCTAssertNil(root["tools"])
            XCTAssertNil(root["plugins"])

            let modalities = try XCTUnwrap(root["modalities"] as? [String])
            XCTAssertEqual(modalities, ["image"])

            let response: [String: Any] = [
                "id": "cmpl_or_img_1",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "images": [
                                [
                                    "type": "image_url",
                                    "image_url": "data:image/png;base64,AQID"
                                ]
                            ]
                        ],
                        "finish_reason": "stop"
                    ]
                ],
                "usage": [
                    "prompt_tokens": 4,
                    "completion_tokens": 6,
                    "total_tokens": 10
                ]
            ]

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("draw a lantern")])],
            modelID: "openai/gpt-5.4-image-2",
            controls: GenerationControls(
                temperature: 0.7,
                topP: 0.9,
                imageGeneration: ImageGenerationControls(
                    responseMode: .imageOnly,
                    aspectRatio: .ratio16x9,
                    seed: 42
                ),
                providerSpecific: [
                    "temperature": AnyCodable(0.3),
                    "top_p": AnyCodable(0.4),
                    "top_k": AnyCodable(50),
                    "min_p": AnyCodable(0.2),
                    "repetition_penalty": AnyCodable(1.1)
                ]
            ),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        guard events.count == 3 else {
            return XCTFail("Expected 3 events, got \(events.count)")
        }
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_or_img_1")

        guard case .contentDelta(.image(let image)) = events[1] else { return XCTFail("Expected image delta") }
        XCTAssertEqual(image.mimeType, "image/png")
        XCTAssertEqual(image.data, Data([0x01, 0x02, 0x03]))

        guard case .messageEnd(let usage) = events[2] else { return XCTFail("Expected messageEnd") }
        XCTAssertEqual(usage?.inputTokens, 4)
        XCTAssertEqual(usage?.outputTokens, 6)
    }

    func testOpenRouterImageGenerationModelStreamingParsesDeltaImages() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            let modalities = try XCTUnwrap(root["modalities"] as? [String])
            XCTAssertEqual(modalities, ["text", "image"])

            let sse = """
            data: {"id":"cmpl_or_img_stream","choices":[{"index":0,"delta":{"content":"Rendered","images":[{"type":"image_url","image_url":"data:image/png;base64,BAUG"}]}}]}

            data: [DONE]
            """

            return (
                HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "text/event-stream"]
                )!,
                Data(sse.utf8)
            )
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("draw a lantern")])],
            modelID: "openai/gpt-5.4-image-2",
            controls: GenerationControls(),
            tools: [],
            streaming: true
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        guard events.count == 4 else {
            return XCTFail("Expected 4 events, got \(events.count)")
        }
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_or_img_stream")

        guard case .contentDelta(.text(let text)) = events[1] else { return XCTFail("Expected text delta") }
        XCTAssertEqual(text, "Rendered")

        guard case .contentDelta(.image(let image)) = events[2] else { return XCTFail("Expected image delta") }
        XCTAssertEqual(image.mimeType, "image/png")
        XCTAssertEqual(image.data, Data([0x04, 0x05, 0x06]))

        guard case .messageEnd = events[3] else { return XCTFail("Expected messageEnd") }
    }

    func testOpenAICompatibleStreamingRequestsUsageAndParsesTrailingUsageChunk() async throws {
        // Regression: streaming requests must set stream_options.include_usage so providers
        // that don't volunteer usage (e.g. Z.ai/Zhipu GLM) still return token counts, and the
        // trailing empty-choices usage chunk must be parsed into messageEnd.
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "zhipu-coding-plan",
            name: "Zhipu Coding Plan",
            type: .zhipuCodingPlan,
            apiKey: "ignored",
            baseURL: "https://open.bigmodel.cn/api/coding/paas/v4"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["stream"] as? Bool, true)
            let streamOptions = try XCTUnwrap(root["stream_options"] as? [String: Any])
            XCTAssertEqual(streamOptions["include_usage"] as? Bool, true)

            let sse = """
            data: {"id":"cmpl_glm","choices":[{"index":0,"delta":{"content":"Hi"}}]}

            data: {"id":"cmpl_glm","choices":[],"usage":{"prompt_tokens":11,"completion_tokens":5,"total_tokens":16}}

            data: [DONE]
            """

            return (
                HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "text/event-stream"]
                )!,
                Data(sse.utf8)
            )
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "glm-5.2",
            controls: GenerationControls(),
            tools: [],
            streaming: true
        )

        var finalUsage: Usage?
        for try await event in stream {
            if case .messageEnd(let usage) = event { finalUsage = usage }
        }
        XCTAssertEqual(finalUsage?.inputTokens, 11)
        XCTAssertEqual(finalUsage?.outputTokens, 5)
    }

    func testOpenRouterImageGenerationModelRejectsNonHTTPRemoteImageURLSchemes() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            let response: [String: Any] = [
                "id": "cmpl_or_img_scheme",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "images": [
                                [
                                    "type": "image_url",
                                    "image_url": "file:///etc/passwd"
                                ]
                            ]
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("draw a lantern")])],
            modelID: "openai/gpt-5.4-image-2",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        guard events.count == 2 else {
            return XCTFail("Expected 2 events, got \(events.count)")
        }
        guard case .messageStart = events[0] else { return XCTFail("Expected messageStart") }
        guard case .messageEnd = events[1] else { return XCTFail("Expected messageEnd") }
    }

    func testOpenRouterImageGenerationModelParsesDataURLsWithoutExplicitMediaType() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1"
        )

        protocolType.requestHandler = { request in
            let response: [String: Any] = [
                "id": "cmpl_or_img_data_url",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "images": [
                                [
                                    "type": "image_url",
                                    "image_url": "data:;base64,AQID"
                                ],
                                [
                                    "type": "image_url",
                                    "image_url": "data:,hello%20world"
                                ]
                            ]
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("draw a lantern")])],
            modelID: "openai/gpt-5.4-image-2",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        guard events.count == 4 else {
            return XCTFail("Expected 4 events, got \(events.count)")
        }
        guard case .contentDelta(.image(let firstImage)) = events[1] else {
            return XCTFail("Expected first image delta")
        }
        XCTAssertEqual(firstImage.mimeType, "image/png")
        XCTAssertEqual(firstImage.data, Data([0x01, 0x02, 0x03]))

        guard case .contentDelta(.image(let secondImage)) = events[2] else {
            return XCTFail("Expected second image delta")
        }
        XCTAssertEqual(secondImage.mimeType, "image/png")
        XCTAssertEqual(secondImage.data, Data("hello world".utf8))
    }


    func testOpenAICompatibleAdapterNormalizesRootBaseURLAndParsesReasoningContent() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "oac",
            name: "Third Party",
            type: .openaiCompatible,
            apiKey: "ignored",
            baseURL: "https://example-compat.ai"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example-compat.ai/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "foo-reasoning")

            let response: [String: Any] = [
                "id": "cmpl_oac_1",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                            "reasoning_content": "R"
                        ],
                        "finish_reason": "stop"
                    ]
                ],
                "usage": [
                    "prompt_tokens": 2,
                    "completion_tokens": 3,
                    "total_tokens": 5
                ]
            ]

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "foo-reasoning",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .medium)),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_oac_1")
        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "R")
        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd(let usage) = events[3] else { return XCTFail("Expected messageEnd") }
        XCTAssertEqual(usage?.inputTokens, 2)
        XCTAssertEqual(usage?.outputTokens, 3)
    }

    func testOpenAICompatibleAdapterSendsXHighEffortForGPT52Models() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "oac",
            name: "Third Party",
            type: .openaiCompatible,
            apiKey: "ignored",
            baseURL: "https://example-compat.ai"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example-compat.ai/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "xhigh")

            let response: [String: Any] = [
                "id": "cmpl_oac_xhigh",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "openai/gpt-5.2",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenAICompatibleAdapterClampsUnsupportedXHighEffortToHigh() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "oac",
            name: "Third Party",
            type: .openaiCompatible,
            apiKey: "ignored",
            baseURL: "https://example-compat.ai"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example-compat.ai/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "high")

            let response: [String: Any] = [
                "id": "cmpl_oac_high",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "openai/gpt-5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenAICompatibleGroqGPTOSSSendsTopLevelReasoningFields() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "groq",
            name: "Groq",
            type: .groq,
            apiKey: "ignored",
            baseURL: "https://api.groq.com/openai/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.groq.com/openai/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "openai/gpt-oss-120b")
            XCTAssertEqual(root["reasoning_effort"] as? String, "high")
            XCTAssertEqual(root["include_reasoning"] as? Bool, true)
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_groq_gpt_oss",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "openai/gpt-oss-120b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenAICompatibleGroqQwen38SendsTopLevelReasoningEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "groq",
            name: "Groq",
            type: .groq,
            apiKey: "ignored",
            baseURL: "https://api.groq.com/openai/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "qwen/qwen3.8-27b")
            XCTAssertEqual(root["reasoning_effort"] as? String, "high")
            XCTAssertEqual(
                root["max_tokens"] as? Int,
                OpenAICompatibleRequestSupport.groqTPMSafeDefaultMaxTokens
            )
            XCTAssertNil(root["reasoning"])
            XCTAssertNil(root["include_reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_groq_qwen38",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "qwen/qwen3.8-27b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenAICompatibleGroqQwen36OmitsEffortWhenThinkingOn() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "groq",
            name: "Groq",
            type: .groq,
            apiKey: "ignored",
            baseURL: "https://api.groq.com/openai/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "qwen/qwen3.6-27b")
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_groq_qwen36",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "qwen/qwen3.6-27b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testOpenAICompatibleGroqGPTOSSReasoningOffOmitsEffortAndDisablesInclusion() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "groq",
            name: "Groq",
            type: .groq,
            apiKey: "ignored",
            baseURL: "https://api.groq.com/openai/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "openai/gpt-oss-20b")
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertEqual(root["include_reasoning"] as? Bool, false)
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_groq_gpt_oss_off",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "openai/gpt-oss-20b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenAICompatibleAdapterDoesNotInferAnthropicShapeFromModelName() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "oac",
            name: "Third Party",
            type: .openaiCompatible,
            apiKey: "ignored",
            baseURL: "https://example-compat.ai",
            models: [
                ModelInfo(
                    id: "anthropic/claude-sonnet-4-6",
                    name: "anthropic/claude-sonnet-4-6",
                    capabilities: [.streaming, .reasoning],
                    contextWindow: 128_000,
                    reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium)
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example-compat.ai/v1/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["temperature"] as? Double, 0.7)
            XCTAssertEqual(root["top_p"] as? Double, 0.9)
            XCTAssertNil(root["thinking"])
            XCTAssertNil(root["output_config"])
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "high")

            let response: [String: Any] = [
                "id": "cmpl_oac_2",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "anthropic/claude-sonnet-4-6",
            controls: GenerationControls(
                temperature: 0.7,
                topP: 0.9,
                reasoning: ReasoningControls(enabled: true, effort: .high)
            ),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenAICompatibleAdapterOmitsReasoningWhenModelOverrideDisablesReasoning() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "oac",
            name: "Third Party",
            type: .openaiCompatible,
            apiKey: "ignored",
            baseURL: "https://example-compat.ai",
            models: [
                ModelInfo(
                    id: "openai/gpt-oss-120b",
                    name: "openai/gpt-oss-120b",
                    capabilities: [.streaming, .toolCalling, .reasoning],
                    contextWindow: 128_000,
                    reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
                    overrides: ModelOverrides(
                        capabilities: [.streaming, .toolCalling],
                        reasoningConfig: ModelReasoningConfig(type: .none)
                    )
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example-compat.ai/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertNil(root["reasoning"])
            XCTAssertNil(root["thinking"])
            XCTAssertNil(root["include_reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_oac_disabled_reasoning",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "OpenAI/GPT-OSS-120B",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .medium)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenAICompatibleAdapterOmitsReasoningForUnrecognizedNonReasoningModel() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "oac",
            name: "Third Party",
            type: .openaiCompatible,
            apiKey: "ignored",
            baseURL: "https://example-compat.ai",
            models: []
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example-compat.ai/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertNil(root["reasoning"])
            XCTAssertNil(root["thinking"])
            XCTAssertNil(root["include_reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_oac_unrecognized_non_reasoning",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "openai/gpt-oss-120b:free",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .medium)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testCloudflareAIGatewayAdapterDefaultsPromptCacheTTLToFiveMinutes() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "cf",
            name: "Cloudflare AI Gateway",
            type: .cloudflareAIGateway,
            apiKey: "ignored",
            baseURL: "https://gateway.ai.cloudflare.com/v1/account/gateway/compat"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://gateway.ai.cloudflare.com/v1/account/gateway/compat/chat/completions")
            XCTAssertEqual(request.value(forHTTPHeaderField: "cf-aig-cache-ttl"), "300")
            XCTAssertNil(request.value(forHTTPHeaderField: "cf-aig-skip-cache"))

            let response: [String: Any] = [
                "id": "cmpl_cf_default_ttl",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "@cf/meta/llama-3.1-8b-instruct",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testCloudflareAIGatewayAdapterNormalizesLegacyProviderPlaceholderToCompat() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "cf",
            name: "Cloudflare AI Gateway",
            type: .cloudflareAIGateway,
            apiKey: "ignored",
            baseURL: "https://gateway.ai.cloudflare.com/v1/account/gateway/{provider}"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://gateway.ai.cloudflare.com/v1/account/gateway/compat/chat/completions")
            XCTAssertEqual(request.value(forHTTPHeaderField: "cf-aig-cache-ttl"), "300")

            let response: [String: Any] = [
                "id": "cmpl_cf_legacy_provider_placeholder",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "@cf/meta/llama-3.1-8b-instruct",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testCloudflareAIGatewayAdapterMapsContextCacheTTLToHeader() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "cf",
            name: "Cloudflare AI Gateway",
            type: .cloudflareAIGateway,
            apiKey: "ignored",
            baseURL: "https://gateway.ai.cloudflare.com/v1/account/gateway/openai"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "cf-aig-cache-ttl"), "3600")
            XCTAssertNil(request.value(forHTTPHeaderField: "cf-aig-skip-cache"))

            let response: [String: Any] = [
                "id": "cmpl_cf_hour",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "@cf/meta/llama-3.1-8b-instruct",
            controls: GenerationControls(
                contextCache: ContextCacheControls(mode: .implicit, ttl: .hour1)
            ),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testCloudflareAIGatewayAdapterUsesKimiK26ThinkingToggleWhenReasoningEnabled() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "cf",
            name: "Cloudflare AI Gateway",
            type: .cloudflareAIGateway,
            apiKey: "ignored",
            baseURL: "https://gateway.ai.cloudflare.com/v1/account/gateway/compat"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "@cf/moonshotai/kimi-k2.6")
            XCTAssertNil(root["reasoning"])
            XCTAssertEqual(root["reasoning_effort"] as? String, "medium")

            let template = try XCTUnwrap(root["chat_template_kwargs"] as? [String: Any])
            XCTAssertEqual(template["thinking"] as? Bool, true)
            XCTAssertEqual(template["existing"] as? String, "value")

            let response: [String: Any] = [
                "id": "cmpl_cf_k26_enabled",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        var controls = GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .medium))
        controls.providerSpecific = [
            "chat_template_kwargs": AnyCodable(["existing": "value"])
        ]

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "@cf/moonshotai/kimi-k2.6",
            controls: controls,
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testCloudflareAIGatewayAdapterUsesKimiK26ThinkingToggleWhenReasoningDisabled() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "cf",
            name: "Cloudflare AI Gateway",
            type: .cloudflareAIGateway,
            apiKey: "ignored",
            baseURL: "https://gateway.ai.cloudflare.com/v1/account/gateway/compat"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "@cf/moonshotai/kimi-k2.6")
            XCTAssertNil(root["reasoning"])
            XCTAssertNil(root["reasoning_effort"])

            let template = try XCTUnwrap(root["chat_template_kwargs"] as? [String: Any])
            XCTAssertEqual(template["thinking"] as? Bool, false)

            let response: [String: Any] = [
                "id": "cmpl_cf_k26_disabled",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "@cf/moonshotai/kimi-k2.6",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testCloudflareAIGatewayAdapterParsesKimiK26ReasoningField() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "cf",
            name: "Cloudflare AI Gateway",
            type: .cloudflareAIGateway,
            apiKey: "ignored",
            baseURL: "https://gateway.ai.cloudflare.com/v1/account/gateway/compat"
        )

        protocolType.requestHandler = { request in
            let response: [String: Any] = [
                "id": "cmpl_cf_reasoning",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                            "reasoning": "R"
                        ],
                        "finish_reason": "stop"
                    ]
                ],
                "usage": [
                    "prompt_tokens": 5,
                    "completion_tokens": 7,
                    "total_tokens": 12
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "@cf/moonshotai/kimi-k2.6",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)

        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_cf_reasoning")

        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else {
            return XCTFail("Expected thinkingDelta")
        }
        XCTAssertEqual(reasoning, "R")

        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")

        guard case .messageEnd(let usage) = events[3] else { return XCTFail("Expected messageEnd") }
        XCTAssertEqual(usage?.inputTokens, 5)
        XCTAssertEqual(usage?.outputTokens, 7)
    }

    func testCloudflareAIGatewayAdapterSendsSkipCacheHeaderWhenContextCacheOff() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "cf",
            name: "Cloudflare AI Gateway",
            type: .cloudflareAIGateway,
            apiKey: "ignored",
            baseURL: "https://gateway.ai.cloudflare.com/v1/account/gateway/openai"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "cf-aig-skip-cache"), "true")
            XCTAssertNil(request.value(forHTTPHeaderField: "cf-aig-cache-ttl"))

            let response: [String: Any] = [
                "id": "cmpl_cf_skip",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "@cf/meta/llama-3.1-8b-instruct",
            controls: GenerationControls(
                contextCache: ContextCacheControls(mode: .off)
            ),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenAICompatibleAdapterFetchModelsNormalizesAPIBaseURL() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "oac",
            name: "Third Party",
            type: .openaiCompatible,
            apiKey: "ignored",
            baseURL: "https://example-compat.ai/api"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example-compat.ai/api/v1/models")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let payload: [String: Any] = [
                "data": [
                    ["id": "foo-chat"],
                    ["id": "foo-reasoning"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()

        XCTAssertEqual(models.map(\.id), ["foo-chat", "foo-reasoning"])
        XCTAssertTrue(models.allSatisfy(\.isEnabled))
    }

    func testOpenAICompatibleAdapterFetchModelsForVercelUsesCatalogWhenKnown() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "vercel",
            name: "Vercel AI Gateway",
            type: .vercelAIGateway,
            apiKey: "ignored",
            baseURL: "https://ai-gateway.vercel.sh"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://ai-gateway.vercel.sh/v1/models")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let payload: [String: Any] = [
                "data": [
                    [
                        "id": "openai/gpt-5.2",
                        "name": "GPT 5.2 (Gateway)",
                        "context_window": 400_000,
                        "max_tokens": 128_000,
                        "type": "language",
                        "tags": ["tool-use", "reasoning", "vision", "implicit-caching"],
                    ],
                    [
                        "id": "moonshotai/kimi-k2.6",
                        "name": "Kimi K2.6 (Gateway)",
                        "context_window": 262_144,
                        "max_tokens": 262_144,
                        "type": "language",
                        "tags": ["tool-use", "reasoning", "vision", "implicit-caching"],
                    ],
                ],
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let byID = Dictionary(uniqueKeysWithValues: models.map { ($0.id, $0) })
        let model = try XCTUnwrap(byID["openai/gpt-5.2"])

        XCTAssertEqual(model.id, "openai/gpt-5.2")
        XCTAssertEqual(model.name, "GPT-5.2")
        XCTAssertEqual(model.contextWindow, 400_000)
        XCTAssertTrue(model.capabilities.contains(.reasoning))
        XCTAssertTrue(model.capabilities.contains(.promptCaching))
        XCTAssertEqual(model.reasoningConfig?.type, .effort)

        let kimi = try XCTUnwrap(byID["moonshotai/kimi-k2.6"])
        XCTAssertEqual(kimi.name, "Kimi K2.6")
        XCTAssertEqual(kimi.contextWindow, 262_144)
        XCTAssertEqual(kimi.maxOutputTokens, 262_144)
        XCTAssertTrue(kimi.capabilities.contains(.vision))
        XCTAssertTrue(kimi.capabilities.contains(.reasoning))
        XCTAssertTrue(kimi.capabilities.contains(.promptCaching))
        XCTAssertEqual(kimi.reasoningConfig?.defaultEffort, .medium)
    }

    func testZyphraAdapterValidateAPIKeyUsesAuthenticatedChatCompletionsEndpoint() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "zyphra",
            name: "Zyphra",
            type: .zyphra,
            apiKey: "ignored",
            baseURL: "https://api.zyphracloud.com/api/v1",
            models: [
                ModelInfo(
                    id: "zyphra/zaya1-8b",
                    name: "ZAYA1-8B",
                    capabilities: [.streaming, .toolCalling, .reasoning],
                    contextWindow: 128_000
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.zyphracloud.com/api/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "zyphra/ZAYA1-8B")
            XCTAssertEqual(root["max_tokens"] as? Int, 1)
            XCTAssertEqual(root["stream"] as? Bool, false)

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 1)
            XCTAssertEqual(messages.first?["role"] as? String, "user")
            XCTAssertEqual(messages.first?["content"] as? String, "ping")

            let response: [String: Any] = ["id": "chatcmpl_validation"]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = ZyphraAdapter(providerConfig: providerConfig, apiKey: "ignored", networkManager: networkManager)
        let isValid = try await adapter.validateAPIKey("test-key")
        XCTAssertTrue(isValid)
    }

    func testZyphraAdapterValidateAPIKeyRejectsInvalidKeyFromChatCompletionsEndpoint() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "zyphra",
            name: "Zyphra",
            type: .zyphra,
            apiKey: "ignored",
            baseURL: "https://api.zyphracloud.com/api/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.zyphracloud.com/api/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer invalid-key")

            let data = Data(#"{"error":"Unauthorized"}"#.utf8)
            return (HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = ZyphraAdapter(providerConfig: providerConfig, apiKey: "ignored", networkManager: networkManager)
        let isValid = try await adapter.validateAPIKey("invalid-key")
        XCTAssertFalse(isValid)
    }

    func testZyphraAdapterPreservesMaxReasoningEffortOnTheWire() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "zyphra",
            name: "Zyphra",
            type: .zyphra,
            apiKey: "ignored",
            baseURL: "https://api.zyphracloud.com/api/v1"
        )

        var capturedBody: [String: Any]?
        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            capturedBody = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let response: [String: Any] = [
                "id": "cmpl_zyphra_1",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "Done"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = ZyphraAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        _ = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("solve")])],
            modelID: "zai-org/GLM-5.3",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )
        XCTAssertEqual(capturedBody?["reasoning_effort"] as? String, "max")
    }

    func testOpenAICompatibleAdapterFetchModelsForDeepInfraUsesCatalogMetadataWhenKnown() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "deepinfra",
            name: "DeepInfra",
            type: .deepinfra,
            apiKey: "ignored",
            baseURL: "https://api.deepinfra.com/v1/openai"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.deepinfra.com/v1/openai/models")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let payload: [String: Any] = [
                "data": [
                    ["id": "zai-org/GLM-5.1"],
                    ["id": "Qwen/Qwen3.6-35B-A3B"],
                    ["id": "nvidia/Nemotron-3-Nano-Omni-30B-A3B-Reasoning"],
                    ["id": "zai-org/GLM-5"],
                    ["id": "Qwen/Qwen3.5-397B-A17B"],
                    ["id": "deepseek-ai/DeepSeek-V4-Flash"],
                    ["id": "deepseek-ai/DeepSeek-V4-Pro"],
                    ["id": "unknown-model"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let byID = Dictionary(uniqueKeysWithValues: models.map { ($0.id, $0) })

        let glm51 = try XCTUnwrap(byID["zai-org/GLM-5.1"])
        XCTAssertEqual(glm51.name, "GLM-5.1")
        XCTAssertEqual(glm51.contextWindow, 202_752)
        XCTAssertTrue(glm51.capabilities.contains(.toolCalling))
        XCTAssertTrue(glm51.capabilities.contains(.reasoning))

        let qwen36 = try XCTUnwrap(byID["Qwen/Qwen3.6-35B-A3B"])
        XCTAssertEqual(qwen36.name, "Qwen3.6 35B A3B")
        XCTAssertEqual(qwen36.contextWindow, 262_144)
        XCTAssertTrue(qwen36.capabilities.contains(.toolCalling))
        XCTAssertTrue(qwen36.capabilities.contains(.vision))
        XCTAssertTrue(qwen36.capabilities.contains(.reasoning))

        let nemotronOmni = try XCTUnwrap(byID["nvidia/Nemotron-3-Nano-Omni-30B-A3B-Reasoning"])
        XCTAssertEqual(nemotronOmni.name, "Nemotron 3 Nano Omni 30B A3B Reasoning")
        XCTAssertEqual(nemotronOmni.contextWindow, 262_144)
        XCTAssertTrue(nemotronOmni.capabilities.contains(.toolCalling))
        XCTAssertTrue(nemotronOmni.capabilities.contains(.vision))
        XCTAssertTrue(nemotronOmni.capabilities.contains(.audio))
        XCTAssertTrue(nemotronOmni.capabilities.contains(.videoInput))
        XCTAssertTrue(nemotronOmni.capabilities.contains(.reasoning))

        let glm5 = try XCTUnwrap(byID["zai-org/GLM-5"])
        XCTAssertEqual(glm5.name, "GLM-5")
        XCTAssertEqual(glm5.contextWindow, 202_752)
        XCTAssertTrue(glm5.capabilities.contains(.toolCalling))
        XCTAssertTrue(glm5.capabilities.contains(.reasoning))

        let qwen397 = try XCTUnwrap(byID["Qwen/Qwen3.5-397B-A17B"])
        XCTAssertEqual(qwen397.name, "Qwen3.5 397B A17B")
        XCTAssertEqual(qwen397.contextWindow, 262_144)
        XCTAssertTrue(qwen397.capabilities.contains(.toolCalling))
        XCTAssertTrue(qwen397.capabilities.contains(.vision))
        XCTAssertFalse(qwen397.capabilities.contains(.reasoning))

        let deepSeekV4Flash = try XCTUnwrap(byID["deepseek-ai/DeepSeek-V4-Flash"])
        XCTAssertEqual(deepSeekV4Flash.name, "DeepSeek V4 Flash")
        XCTAssertEqual(deepSeekV4Flash.contextWindow, 1_048_576)
        XCTAssertNil(deepSeekV4Flash.maxOutputTokens)
        XCTAssertEqual(deepSeekV4Flash.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(deepSeekV4Flash.reasoningConfig?.type, .effort)
        XCTAssertEqual(deepSeekV4Flash.reasoningConfig?.defaultEffort, .high)

        let deepSeekV4Pro = try XCTUnwrap(byID["deepseek-ai/DeepSeek-V4-Pro"])
        XCTAssertEqual(deepSeekV4Pro.name, "DeepSeek V4 Pro")
        XCTAssertEqual(deepSeekV4Pro.contextWindow, 65_536)
        XCTAssertNil(deepSeekV4Pro.maxOutputTokens)
        XCTAssertEqual(deepSeekV4Pro.capabilities, [.streaming, .toolCalling, .reasoning, .promptCaching])
        XCTAssertEqual(deepSeekV4Pro.reasoningConfig?.type, .effort)
        XCTAssertEqual(deepSeekV4Pro.reasoningConfig?.defaultEffort, .high)

        let unknown = try XCTUnwrap(byID["unknown-model"])
        XCTAssertEqual(unknown.name, "unknown-model")
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testOpenAICompatibleAdapterBuildsDeepInfraDeepSeekV4ReasoningRequest() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "deepinfra",
            name: "DeepInfra",
            type: .deepinfra,
            apiKey: "ignored",
            baseURL: "https://api.deepinfra.com/v1/openai"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.deepinfra.com/v1/openai/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "deepseek-ai/DeepSeek-V4-Flash")
            XCTAssertEqual(root["stream"] as? Bool, false)
            XCTAssertNil(root["reasoning_effort"])

            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "high")

            let toolObjects = try XCTUnwrap(root["tools"] as? [[String: Any]])
            XCTAssertEqual(toolObjects.count, 1)
            XCTAssertEqual(toolObjects[0]["type"] as? String, "function")

            let response: [String: Any] = [
                "id": "cmpl_deepinfra_deepseek_v4",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                            "reasoning_content": "R"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "deepseek-ai/DeepSeek-V4-Flash",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [
                ToolDefinition(
                    id: "tool_1",
                    name: "lookup_status",
                    description: "Lookup a project status by ID.",
                    parameters: ParameterSchema(
                        properties: [
                            "id": PropertySchema(type: "string", description: "Project ID")
                        ],
                        required: ["id"]
                    ),
                    source: .builtin
                )
            ],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_deepinfra_deepseek_v4")
        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "R")
        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd = events[3] else { return XCTFail("Expected messageEnd") }
    }

    func testOpenAICompatibleAdapterSendsMaxEffortForDeepInfraDeepSeekV4Pro0813() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "deepinfra",
            name: "DeepInfra",
            type: .deepinfra,
            apiKey: "ignored",
            baseURL: "https://api.deepinfra.com/v1/openai"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "deepseek-ai/DeepSeek-V4-Pro-0813")
            XCTAssertNil(root["reasoning_effort"])
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "max")

            let response: [String: Any] = [
                "id": "cmpl_deepinfra_deepseek_v4_0813",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "deepseek-ai/DeepSeek-V4-Pro-0813",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenAICompatibleAdapterFetchModelsForVercelDerivesConservativeMetadataWhenUnknown() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "vercel",
            name: "Vercel AI Gateway",
            type: .vercelAIGateway,
            apiKey: "ignored",
            baseURL: "https://ai-gateway.vercel.sh/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://ai-gateway.vercel.sh/v1/models")

            let payload: [String: Any] = [
                "data": [
                    [
                        "id": "example/unknown-thinking-model",
                        "context_window": 321_000,
                        "type": "language",
                        "tags": ["reasoning", "implicit-caching"],
                    ],
                    [
                        "id": "example/unknown-image-model",
                        "name": "Unknown Image",
                        "context_window": 8_192,
                        "type": "image",
                        "tags": ["image-generation"],
                    ],
                ],
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()

        XCTAssertEqual(models.map(\.id), ["example/unknown-thinking-model", "example/unknown-image-model"])

        let thinking = try XCTUnwrap(models.first(where: { $0.id == "example/unknown-thinking-model" }))
        XCTAssertEqual(thinking.name, "example/unknown-thinking-model")
        XCTAssertEqual(thinking.contextWindow, 321_000)
        XCTAssertTrue(thinking.capabilities.contains(.streaming))
        XCTAssertTrue(thinking.capabilities.contains(.toolCalling))
        XCTAssertTrue(thinking.capabilities.contains(.reasoning))
        XCTAssertTrue(thinking.capabilities.contains(.promptCaching))
        XCTAssertEqual(thinking.reasoningConfig?.type, .effort)

        let image = try XCTUnwrap(models.first(where: { $0.id == "example/unknown-image-model" }))
        XCTAssertEqual(image.name, "Unknown Image")
        XCTAssertEqual(image.contextWindow, 8_192)
        XCTAssertEqual(image.capabilities, [.imageGeneration])
        XCTAssertNil(image.reasoningConfig)
    }

    func testMorphLLMAdapterBuildsChatRequestWithRootBaseURLAndProviderSpecificOverrides() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "morph",
            name: "MorphLLM",
            type: .morphllm,
            apiKey: "ignored",
            baseURL: "https://api.morphllm.com/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.morphllm.com/v1/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "morph-v3-large")
            XCTAssertEqual(root["stream"] as? Bool, false)
            XCTAssertEqual(root["temperature"] as? Double, 0.3)
            XCTAssertEqual(root["max_tokens"] as? Int, 64)
            XCTAssertEqual(root["custom_option"] as? String, "enabled")
            XCTAssertNil(root["tools"])

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 2)
            XCTAssertEqual(messages[0]["role"] as? String, "system")
            XCTAssertEqual(messages[0]["content"] as? String, "Apply edits carefully.")
            XCTAssertEqual(messages[1]["role"] as? String, "user")
            XCTAssertEqual(messages[1]["content"] as? String, "Rewrite this function.")

            let response: [String: Any] = [
                "id": "cmpl_morph",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                        ],
                        "finish_reason": "stop",
                    ],
                ],
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = MorphLLMAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(role: .system, content: [.text("Apply edits carefully.")]),
                Message(role: .user, content: [.text("Rewrite this function.")]),
            ],
            modelID: "morph-v3-large",
            controls: GenerationControls(
                temperature: 0.3,
                maxTokens: 64,
                providerSpecific: ["custom_option": AnyCodable("enabled")]
            ),
            tools: [
                ToolDefinition(
                    id: "tool_1",
                    name: "lookup",
                    description: "Should not be emitted for MorphLLM.",
                    parameters: ParameterSchema(properties: [:], required: []),
                    source: .builtin
                )
            ],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testTogetherAdapterFetchModelsUsesArrayShapeWithoutFilteringByModelType() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "together",
            name: "Together AI",
            type: .together,
            apiKey: "ignored",
            baseURL: "https://api.together.xyz"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.together.xyz/v1/models")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let payload: [[String: Any]] = [
                [
                    "id": "deepseek-ai/DeepSeek-V3.1",
                    "type": "chat",
                    "display_name": "DeepSeek V3.1",
                ],
                [
                    "id": "openai/gpt-oss-20b",
                    "type": "chat",
                    "display_name": "GPT-OSS 20B",
                ],
                [
                    "id": "Qwen/Qwen3-235B-A22B-Instruct-2507-tput",
                    "type": "chat",
                    "display_name": "Qwen3 235B A22B Instruct 2507",
                ],
                [
                    "id": "Qwen/Qwen3-Coder-Next-FP8",
                    "type": "chat",
                    "display_name": "Qwen3 Coder Next",
                ],
                [
                    "id": "black-forest-labs/flux",
                    "type": "image",
                    "display_name": "FLUX",
                ],
            ]

            let data = try JSONSerialization.data(withJSONObject: payload)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = TogetherAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()

        XCTAssertEqual(
            models.map(\.id),
            [
                "deepseek-ai/DeepSeek-V3.1",
                "openai/gpt-oss-20b",
                "Qwen/Qwen3-235B-A22B-Instruct-2507-tput",
                "Qwen/Qwen3-Coder-Next-FP8",
                "black-forest-labs/flux",
            ]
        )
        XCTAssertEqual(models[0].contextWindow, 128_000)
        XCTAssertTrue(models[0].capabilities.contains(.reasoning))
        XCTAssertEqual(models[0].reasoningConfig?.type, .toggle)
        XCTAssertEqual(models[1].reasoningConfig?.type, .effort)
        XCTAssertEqual(models[2].contextWindow, 262_144)
        XCTAssertFalse(models[2].capabilities.contains(.reasoning))
        XCTAssertEqual(models[3].contextWindow, 262_144)
        XCTAssertFalse(models[3].capabilities.contains(.reasoning))
        XCTAssertEqual(models[4].capabilities, [.streaming, .toolCalling])
    }

    func testTogetherAdapterAppliesReasoningTogglePayloadForToggleModels() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "together",
            name: "Together AI",
            type: .together,
            apiKey: "ignored",
            baseURL: "https://api.together.xyz/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.together.xyz/v1/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["enabled"] as? Bool, false)
            XCTAssertNil(root["reasoning_effort"])

            let response: [String: Any] = [
                "id": "cmpl_together_toggle",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                        ],
                        "finish_reason": "stop",
                    ],
                ],
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = TogetherAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "zai-org/GLM-5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testTogetherAdapterAppliesReasoningEffortPayloadForEffortModels() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "together",
            name: "Together AI",
            type: .together,
            apiKey: "ignored",
            baseURL: "https://api.together.xyz/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.together.xyz/v1/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["reasoning_effort"] as? String, "high")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_together_effort",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                        ],
                        "finish_reason": "stop",
                    ],
                ],
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = TogetherAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "openai/gpt-oss-20b",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testTogetherAdapterNormalizesDeepSeekV4ProReasoningEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "together",
            name: "Together AI",
            type: .together,
            apiKey: "ignored",
            baseURL: "https://api.together.xyz/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.together.xyz/v1/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "deepseek-ai/DeepSeek-V4-Pro")
            XCTAssertEqual(root["reasoning_effort"] as? String, "high")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_together_deepseek_v4",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                        ],
                        "finish_reason": "stop",
                    ],
                ],
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = TogetherAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "deepseek-ai/DeepSeek-V4-Pro",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testTogetherAdapterSendsDeepSeekV4GALowAndMaxReasoningEffort() async throws {
        for (modelID, effort, expected) in [
            ("deepseek-ai/DeepSeek-V4-Pro-0813", ReasoningEffort.low, "low"),
            ("deepseek-ai/DeepSeek-V4-Pro-0813", .max, "max"),
            ("deepseek-ai/DeepSeek-V4-Flash-0731", .max, "max"),
        ] {
            let (configuration, protocolType) = makeMockedSessionConfiguration()
            let networkManager = NetworkManager(configuration: configuration)

            let providerConfig = ProviderConfig(
                id: "together",
                name: "Together AI",
                type: .together,
                apiKey: "ignored",
                baseURL: "https://api.together.xyz/v1"
            )

            protocolType.requestHandler = { request in
                let body = try XCTUnwrap(requestBodyData(request))
                let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                let root = try XCTUnwrap(json)
                XCTAssertEqual(root["model"] as? String, modelID)
                XCTAssertEqual(root["reasoning_effort"] as? String, expected)
                XCTAssertNil(root["reasoning"])

                let response: [String: Any] = [
                    "id": "cmpl_together_deepseek_v4_ga",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
            }

            let adapter = TogetherAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hello")])],
                modelID: modelID,
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort)),
                tools: [],
                streaming: false
            )

            for try await _ in stream {}
        }
    }

    func testTogetherAdapterSendsQwen38XHighReasoningEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "together",
            name: "Together AI",
            type: .together,
            apiKey: "ignored",
            baseURL: "https://api.together.xyz/v1"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "Qwen/Qwen3.8-2.4T-A95B")
            XCTAssertEqual(root["reasoning_effort"] as? String, "xhigh")

            let response: [String: Any] = [
                "id": "cmpl_together_qwen38",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = TogetherAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "Qwen/Qwen3.8-2.4T-A95B",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testTogetherAdapterEncodesInputAudioInUserContent() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "together",
            name: "Together AI",
            type: .together,
            apiKey: "ignored",
            baseURL: "https://api.together.xyz/v1"
        )

        let audioData = Data([0x01, 0x02, 0x03, 0x04])
        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.together.xyz/v1/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            let first = try XCTUnwrap(messages.first)
            let content = try XCTUnwrap(first["content"] as? [[String: Any]])
            let audioPart = try XCTUnwrap(content.first(where: { ($0["type"] as? String) == "input_audio" }))
            let inputAudio = try XCTUnwrap(audioPart["input_audio"] as? [String: Any])

            XCTAssertEqual(inputAudio["format"] as? String, "wav")
            XCTAssertEqual(inputAudio["data"] as? String, audioData.base64EncodedString())

            let response: [String: Any] = [
                "id": "cmpl_together_audio",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                        ],
                        "finish_reason": "stop",
                    ],
                ],
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = TogetherAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(
                    role: .user,
                    content: [
                        .text("Please transcribe this clip."),
                        .audio(AudioContent(mimeType: "audio/wav", data: audioData)),
                    ]
                )
            ],
            modelID: "qwen3-asr-4b",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testTogetherAdapterValidateAPIKeyRethrowsCancellation() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "together",
            name: "Together AI",
            type: .together,
            apiKey: "ignored",
            baseURL: "https://api.together.xyz/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.together.xyz/v1/models")
            throw URLError(.cancelled)
        }

        let adapter = TogetherAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        do {
            _ = try await adapter.validateAPIKey("test-key")
            XCTFail("Expected validateAPIKey to rethrow cancellation.")
        } catch is CancellationError {
            // Expected.
        } catch {
            XCTFail("Expected CancellationError, got \(error).")
        }
    }

    func testOpenRouterAdapterNormalizesRootBaseURLForKeyValidation() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/key")
            XCTAssertEqual(request.httpMethod, "GET")

            let data = Data("{}".utf8)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "unused", networkManager: networkManager)
        let result = try await adapter.validateAPIKey("test-key")
        XCTAssertTrue(result)
    }

    func testOpenRouterAdapterUsesUnifiedReasoningForGeminiModelIDs() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelInfo(
                    id: "google/gemini-2.5-pro",
                    name: "google/gemini-2.5-pro",
                    capabilities: [.streaming, .reasoning],
                    contextWindow: 128_000,
                    reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium)
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["temperature"] as? Double, 0.3)
            XCTAssertNil(root["generationConfig"])

            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "low")

            let response: [String: Any] = [
                "id": "cmpl_or_2",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "google/gemini-2.5-pro",
            controls: GenerationControls(
                temperature: 0.3,
                reasoning: ReasoningControls(enabled: true, effort: .low)
            ),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterOmitsToolsForXAIGrok420MultiAgent() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelCatalog.modelInfo(
                    for: "x-ai/grok-4.20-multi-agent",
                    provider: .openrouter
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "x-ai/grok-4.20-multi-agent")
            XCTAssertNil(root["tools"])

            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "xhigh")
            XCTAssertEqual(root["include_reasoning"] as? Bool, true)

            let response: [String: Any] = [
                "id": "cmpl_or_xai_multi",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let tool = ToolDefinition(
            id: "tool_1",
            name: "lookup_status",
            description: "Lookup a project status.",
            parameters: ParameterSchema(
                properties: [
                    "id": PropertySchema(type: "string", description: "Project ID")
                ],
                required: ["id"]
            ),
            source: .builtin
        )

        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "x-ai/grok-4.20-multi-agent",
            controls: GenerationControls(
                reasoning: ReasoningControls(enabled: true, effort: .xhigh)
            ),
            tools: [tool],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterOmitsToolsForUncataloguedXAIGrok420MultiAgentSnapshot() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)
        let requestedModelID = "x-ai/grok-4.20-multi-agent-0309"

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: []
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, requestedModelID)
            XCTAssertNil(root["tools"])

            let response: [String: Any] = [
                "id": "cmpl_or_xai_unknown_snapshot",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let tool = ToolDefinition(
            id: "tool_1",
            name: "lookup_status",
            description: "Lookup a project status.",
            parameters: ParameterSchema(
                properties: [
                    "id": PropertySchema(type: "string", description: "Project ID")
                ],
                required: ["id"]
            ),
            source: .builtin
        )

        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: requestedModelID,
            controls: GenerationControls(),
            tools: [tool],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterOmitsReasoningWhenModelOverrideDisablesReasoning() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelInfo(
                    id: "openai/gpt-oss-120b",
                    name: "openai/gpt-oss-120b",
                    capabilities: [.streaming, .toolCalling, .reasoning],
                    contextWindow: 128_000,
                    reasoningConfig: ModelReasoningConfig(type: .effort, defaultEffort: .medium),
                    overrides: ModelOverrides(
                        capabilities: [.streaming, .toolCalling],
                        reasoningConfig: ModelReasoningConfig(type: .none)
                    )
                )
            ]
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertNil(root["reasoning"])
            XCTAssertNil(root["thinking"])

            let response: [String: Any] = [
                "id": "cmpl_or_disabled_reasoning",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "OpenAI/GPT-OSS-120B",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .medium)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterAdapterOmitsReasoningForUnrecognizedNonReasoningModel() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: []
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertNil(root["reasoning"])
            XCTAssertNil(root["thinking"])

            let response: [String: Any] = [
                "id": "cmpl_or_unrecognized_non_reasoning",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "openai/gpt-oss-120b:free",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .medium)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenRouterVideoGenerationBuildsSeedanceRequestWithFrameControls() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelCatalog.modelInfo(for: "bytedance/seedance-2.0", provider: .openrouter)
            ]
        )

        let imageOneURL = URL(fileURLWithPath: "/tmp/seedance-first.png")
        let imageTwoURL = URL(fileURLWithPath: "/tmp/seedance-last.png")
        try Data([0x01, 0x02, 0x03]).write(to: imageOneURL, options: .atomic)
        try Data([0x04, 0x05, 0x06]).write(to: imageTwoURL, options: .atomic)
        defer {
            try? FileManager.default.removeItem(at: imageOneURL)
            try? FileManager.default.removeItem(at: imageTwoURL)
        }

        var requestCount = 0
        protocolType.requestHandler = { request in
            requestCount += 1

            if requestCount == 1 {
                XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/videos")
                XCTAssertEqual(request.httpMethod, "POST")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

                let body = try XCTUnwrap(requestBodyData(request))
                let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                let root = try XCTUnwrap(json)

                XCTAssertEqual(root["model"] as? String, "bytedance/seedance-2.0")
                XCTAssertEqual(root["prompt"] as? String, "Animate this character turnaround")
                XCTAssertEqual(root["duration"] as? Int, 8)
                XCTAssertEqual(root["aspect_ratio"] as? String, "16:9")
                XCTAssertEqual(root["resolution"] as? String, "720p")
                XCTAssertEqual(root["generate_audio"] as? Bool, true)

                let frameImages = try XCTUnwrap(root["frame_images"] as? [[String: Any]])
                XCTAssertEqual(frameImages.count, 2)
                XCTAssertEqual(frameImages[0]["type"] as? String, "image_url")
                XCTAssertEqual(frameImages[0]["frame_type"] as? String, "first_frame")
                let firstImageURL = try XCTUnwrap(frameImages[0]["image_url"] as? [String: Any])
                XCTAssertTrue((firstImageURL["url"] as? String)?.hasPrefix("data:image/png;base64,") == true)
                XCTAssertEqual(frameImages[1]["frame_type"] as? String, "last_frame")
                let secondImageURL = try XCTUnwrap(frameImages[1]["image_url"] as? [String: Any])
                XCTAssertTrue((secondImageURL["url"] as? String)?.hasPrefix("data:image/png;base64,") == true)

                let provider = try XCTUnwrap(root["provider"] as? [String: Any])
                let options = try XCTUnwrap(provider["options"] as? [String: Any])
                let seedOptions = try XCTUnwrap(options["seed"] as? [String: Any])
                let parameters = try XCTUnwrap(seedOptions["parameters"] as? [String: Any])
                XCTAssertEqual(parameters["watermark"] as? Bool, true)
                XCTAssertEqual(parameters["req_key"] as? String, "job-key-123")

                let response: [String: Any] = [
                    "id": "vid_seed_123",
                    "status": "pending",
                    "polling_url": "https://openrouter.ai/api/v1/videos/vid_seed_123"
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 202, httpVersion: nil, headerFields: nil)!, data)
            }

            let response: [String: Any] = [
                "status": "failed",
                "error": ["message": "stop after request inspection"]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let stream = try await adapter.sendMessage(
            messages: [
                Message(
                    role: .user,
                    content: [
                        .image(ImageContent(mimeType: "image/png", data: nil, url: imageOneURL)),
                        .image(ImageContent(mimeType: "image/png", data: nil, url: imageTwoURL)),
                        .text("Animate this character turnaround")
                    ]
                )
            ],
            modelID: "bytedance/seedance-2.0",
            controls: GenerationControls(
                openRouterVideoGeneration: OpenRouterVideoGenerationControls(
                    durationSeconds: 8,
                    aspectRatio: .ratio16x9,
                    resolution: .res720p,
                    imageInputMode: .frameImages,
                    generateAudio: true,
                    watermark: true
                ),
                providerSpecific: ["req_key": AnyCodable("job-key-123")]
            ),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        do {
            for try await event in stream {
                events.append(event)
            }
        } catch let error as LLMError {
            guard case .providerError(let code, let message) = error else {
                return XCTFail("Expected provider error, got \(error)")
            }
            XCTAssertEqual(code, "video_generation_failed")
            XCTAssertEqual(message, "stop after request inspection")
        }

        guard case .messageStart(let id)? = events.first else {
            return XCTFail("Expected messageStart")
        }
        XCTAssertEqual(id, "vid_seed_123")
    }

    func testOpenRouterVideoGenerationPromptTrimsUserTextAndDropsBlankParts() async throws {
        let adapter = OpenRouterAdapter(
            providerConfig: ProviderConfig(id: "or", name: "OpenRouter", type: .openrouter),
            apiKey: "test-key",
            networkManager: NetworkManager(configuration: .ephemeral)
        )

        let prompt = try await adapter.videoGenerationPrompt(
            from: [
                Message(role: .user, content: [.text(" older prompt ")]),
                Message(role: .assistant, content: [.text(" ignored ")]),
                Message(role: .user, content: [
                    .text(" \n\t "),
                    .text("  Animate this character  "),
                    .text("\nwith camera movement\n")
                ])
            ]
        )

        XCTAssertEqual(prompt, "Animate this character\n\nwith camera movement")
    }

    func testOpenRouterVideoGenerationDropsUnsupportedSeedanceControlsFromRequestBody() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelCatalog.modelInfo(for: "bytedance/seedance-2.0-fast", provider: .openrouter)
            ]
        )

        var requestCount = 0
        protocolType.requestHandler = { request in
            requestCount += 1

            if requestCount == 1 {
                XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/videos")

                let body = try XCTUnwrap(requestBodyData(request))
                let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                let root = try XCTUnwrap(json)

                XCTAssertEqual(root["model"] as? String, "bytedance/seedance-2.0-fast")
                XCTAssertNil(root["duration"])
                XCTAssertEqual(root["aspect_ratio"] as? String, "9:16")
                XCTAssertNil(root["resolution"])
                XCTAssertEqual(root["generate_audio"] as? Bool, true)
                XCTAssertEqual(root["seed"] as? Int, 42)

                let response: [String: Any] = [
                    "id": "vid_seed_sanitized_1",
                    "status": "pending",
                    "polling_url": "https://openrouter.ai/api/v1/videos/vid_seed_sanitized_1"
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 202, httpVersion: nil, headerFields: nil)!, data)
            }

            let response: [String: Any] = [
                "status": "failed",
                "error": ["message": "stop after sanitized request inspection"]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("Animate a hovering hologram koi")])],
            modelID: "bytedance/seedance-2.0-fast",
            controls: GenerationControls(
                openRouterVideoGeneration: OpenRouterVideoGenerationControls(
                    durationSeconds: 16,
                    aspectRatio: .ratio9x16,
                    resolution: .res1080p,
                    generateAudio: true,
                    seed: 42
                )
            ),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        do {
            for try await event in stream {
                events.append(event)
            }
        } catch let error as LLMError {
            guard case .providerError(let code, let message) = error else {
                return XCTFail("Expected provider error, got \(error)")
            }
            XCTAssertEqual(code, "video_generation_failed")
            XCTAssertEqual(message, "stop after sanitized request inspection")
        }

        guard case .messageStart(let id)? = events.first else {
            return XCTFail("Expected messageStart")
        }
        XCTAssertEqual(id, "vid_seed_sanitized_1")
    }

    func testOpenRouterVideoGenerationBuildsSeedance25RequestWith30sAndPassthrough() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelCatalog.modelInfo(for: "bytedance/seedance-2.5", provider: .openrouter)
            ]
        )

        var requestCount = 0
        protocolType.requestHandler = { request in
            requestCount += 1

            if requestCount == 1 {
                XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/videos")

                let body = try XCTUnwrap(requestBodyData(request))
                let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                let root = try XCTUnwrap(json)

                XCTAssertEqual(root["model"] as? String, "bytedance/seedance-2.5")
                XCTAssertEqual(root["prompt"] as? String, "A 30-second coastal storytelling shot")
                // Seedance 2.5 allows 4...30s (OpenRouter /videos/models).
                XCTAssertEqual(root["duration"] as? Int, 30)
                XCTAssertEqual(root["aspect_ratio"] as? String, "16:9")
                // 1080p is not in Seedance 2.5 supported_resolutions → dropped.
                XCTAssertNil(root["resolution"])
                XCTAssertEqual(root["generate_audio"] as? Bool, true)
                XCTAssertEqual(root["seed"] as? Int, 7)

                let provider = try XCTUnwrap(root["provider"] as? [String: Any])
                let options = try XCTUnwrap(provider["options"] as? [String: Any])
                let seedOptions = try XCTUnwrap(options["seed"] as? [String: Any])
                let parameters = try XCTUnwrap(seedOptions["parameters"] as? [String: Any])
                XCTAssertEqual(parameters["watermark"] as? Bool, true)
                XCTAssertEqual(parameters["output_format"] as? String, "mp4")
                XCTAssertEqual(parameters["req_key"] as? String, "seedance-25-job")

                let response: [String: Any] = [
                    "id": "vid_seed_25_1",
                    "status": "pending",
                    "polling_url": "https://openrouter.ai/api/v1/videos/vid_seed_25_1"
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 202, httpVersion: nil, headerFields: nil)!, data)
            }

            let response: [String: Any] = [
                "status": "failed",
                "error": ["message": "stop after seedance 2.5 request inspection"]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("A 30-second coastal storytelling shot")])],
            modelID: "bytedance/seedance-2.5",
            controls: GenerationControls(
                openRouterVideoGeneration: OpenRouterVideoGenerationControls(
                    durationSeconds: 30,
                    // 9:21 is unsupported on 2.5 and must be sanitized away if selected;
                    // use a supported ratio for the happy-path request body.
                    aspectRatio: .ratio16x9,
                    resolution: .res1080p,
                    generateAudio: true,
                    watermark: true,
                    seed: 7
                ),
                providerSpecific: [
                    "req_key": AnyCodable("seedance-25-job"),
                    "output_format": AnyCodable("mp4"),
                ]
            ),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        do {
            for try await event in stream {
                events.append(event)
            }
        } catch let error as LLMError {
            guard case .providerError(let code, let message) = error else {
                return XCTFail("Expected provider error, got \(error)")
            }
            XCTAssertEqual(code, "video_generation_failed")
            XCTAssertEqual(message, "stop after seedance 2.5 request inspection")
        }

        guard case .messageStart(let id)? = events.first else {
            return XCTFail("Expected messageStart")
        }
        XCTAssertEqual(id, "vid_seed_25_1")
    }

    func testOpenRouterVideoGenerationDropsUnsupportedSeedance25AspectRatio() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelCatalog.modelInfo(for: "bytedance/seedance-2.5", provider: .openrouter)
            ]
        )

        var requestCount = 0
        protocolType.requestHandler = { request in
            requestCount += 1

            if requestCount == 1 {
                let body = try XCTUnwrap(requestBodyData(request))
                let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                let root = try XCTUnwrap(json)

                XCTAssertEqual(root["model"] as? String, "bytedance/seedance-2.5")
                // 9:21 is not in Seedance 2.5 supported_aspect_ratios.
                XCTAssertNil(root["aspect_ratio"])
                // Duration stays when it is on the curated menu list.
                XCTAssertEqual(root["duration"] as? Int, 20)

                let response: [String: Any] = [
                    "id": "vid_seed_25_ratio",
                    "status": "pending",
                    "polling_url": "https://openrouter.ai/api/v1/videos/vid_seed_25_ratio"
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 202, httpVersion: nil, headerFields: nil)!, data)
            }

            let response: [String: Any] = [
                "status": "failed",
                "error": ["message": "stop after ratio sanitization"]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("Tall portrait shot")])],
            modelID: "bytedance/seedance-2.5",
            controls: GenerationControls(
                openRouterVideoGeneration: OpenRouterVideoGenerationControls(
                    durationSeconds: 20,
                    aspectRatio: .ratio9x21,
                    resolution: .res720p
                )
            ),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        do {
            for try await event in stream {
                events.append(event)
            }
        } catch let error as LLMError {
            guard case .providerError(let code, _) = error else {
                return XCTFail("Expected provider error, got \(error)")
            }
            XCTAssertEqual(code, "video_generation_failed")
        }

        guard case .messageStart(let id)? = events.first else {
            return XCTFail("Expected messageStart")
        }
        XCTAssertEqual(id, "vid_seed_25_ratio")
    }

    func testOpenRouterVideoGenerationIgnoresUntrustedPollingURL() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://proxy.example.com/openrouter/v1",
            models: [
                ModelCatalog.modelInfo(for: "bytedance/seedance-2.0", provider: .openrouter)
            ]
        )

        var requestCount = 0
        protocolType.requestHandler = { request in
            requestCount += 1

            if requestCount == 1 {
                XCTAssertEqual(request.url?.absoluteString, "https://proxy.example.com/openrouter/v1/videos")

                let response: [String: Any] = [
                    "id": "vid_seed_proxy_1",
                    "status": "pending",
                    "polling_url": "https://evil.example.com/api/v1/videos/vid_seed_proxy_1"
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 202, httpVersion: nil, headerFields: nil)!, data)
            }

            XCTAssertEqual(request.url?.absoluteString, "https://proxy.example.com/openrouter/v1/videos/vid_seed_proxy_1")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let response: [String: Any] = [
                "status": "failed",
                "error": ["message": "stop after trusted-origin fallback"]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("Animate a chrome sparrow")])],
            modelID: "bytedance/seedance-2.0",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        do {
            for try await event in stream {
                events.append(event)
            }
        } catch let error as LLMError {
            guard case .providerError(let code, let message) = error else {
                return XCTFail("Expected provider error, got \(error)")
            }
            XCTAssertEqual(code, "video_generation_failed")
            XCTAssertEqual(message, "stop after trusted-origin fallback")
        }

        XCTAssertEqual(requestCount, 2)
        guard case .messageStart(let id)? = events.first else {
            return XCTFail("Expected messageStart")
        }
        XCTAssertEqual(id, "vid_seed_proxy_1")
    }

    func testOpenRouterVideoGenerationPollsUntilDoneAndPrefersAuthorizedContentEndpoint() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelCatalog.modelInfo(for: "bytedance/seedance-2.0-fast", provider: .openrouter)
            ]
        )

        let fakeVideoBytes = Data([0x00, 0x00, 0x00, 0x1C, 0x66, 0x74, 0x79, 0x70])

        var requestCount = 0
        protocolType.requestHandler = { request in
            requestCount += 1

            if requestCount == 1 {
                XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/videos")
                let response: [String: Any] = [
                    "id": "vid_seed_done_1",
                    "status": "pending",
                    "polling_url": "https://openrouter.ai/api/v1/videos/vid_seed_done_1"
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 202, httpVersion: nil, headerFields: nil)!, data)
            } else if requestCount == 2 {
                XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/videos/vid_seed_done_1")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
                let response: [String: Any] = [
                    "id": "vid_seed_done_1",
                    "status": "completed",
                    "output": [["type": "video"]],
                    "unsigned_urls": ["https://openrouter.ai/api/v1/videos/vid_seed_done_1/content?index=0"]
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
            } else {
                XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/videos/vid_seed_done_1/content?index=0")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
                return (
                    HTTPURLResponse(
                        url: request.url!,
                        statusCode: 200,
                        httpVersion: nil,
                        headerFields: ["Content-Type": "video/mp4"]
                    )!,
                    fakeVideoBytes
                )
            }
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("A neon city drive at night")])],
            modelID: "bytedance/seedance-2.0-fast",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(requestCount, 3)

        guard case .messageStart(let id) = events[0] else {
            return XCTFail("Expected messageStart")
        }
        XCTAssertEqual(id, "vid_seed_done_1")

        let videoEvent = events.first { event in
            if case .contentDelta(.video) = event { return true }
            return false
        }
        guard case .contentDelta(.video(let video)) = videoEvent else {
            return XCTFail("Expected contentDelta with video")
        }
        XCTAssertEqual(video.mimeType, "video/mp4")
        XCTAssertNotNil(video.url)
        XCTAssertTrue(video.url?.isFileURL == true)

        let localURL = try XCTUnwrap(video.url)
        let savedData = try Data(contentsOf: localURL)
        XCTAssertEqual(savedData, fakeVideoBytes)
        try? FileManager.default.removeItem(at: localURL)

        guard case .messageEnd(let usage)? = events.last else {
            return XCTFail("Expected messageEnd")
        }
        XCTAssertNil(usage)
    }

    func testOpenRouterVideoGenerationFallsBackToUnsignedURLWhenAuthorizedContentDownloadFails() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelCatalog.modelInfo(for: "bytedance/seedance-2.0-fast", provider: .openrouter)
            ]
        )

        let fakeVideoBytes = Data([0x00, 0x00, 0x00, 0x1C, 0x66, 0x74, 0x79, 0x70])

        var requestCount = 0
        protocolType.requestHandler = { request in
            requestCount += 1

            if requestCount == 1 {
                XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/videos")
                let response: [String: Any] = [
                    "id": "vid_seed_unsigned_fallback_1",
                    "status": "pending",
                    "polling_url": "https://openrouter.ai/api/v1/videos/vid_seed_unsigned_fallback_1"
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 202, httpVersion: nil, headerFields: nil)!, data)
            } else if requestCount == 2 {
                XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/videos/vid_seed_unsigned_fallback_1")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
                let response: [String: Any] = [
                    "id": "vid_seed_unsigned_fallback_1",
                    "status": "completed",
                    "output": [["type": "video"]],
                    "unsigned_urls": ["https://cdn.example.com/seedance/video.mp4"]
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
            } else if requestCount == 3 {
                XCTAssertEqual(
                    request.url?.absoluteString,
                    "https://openrouter.ai/api/v1/videos/vid_seed_unsigned_fallback_1/content?index=0"
                )
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
                let data = Data("{\"error\":\"not ready\"}".utf8)
                return (
                    HTTPURLResponse(
                        url: request.url!,
                        statusCode: 404,
                        httpVersion: nil,
                        headerFields: ["Content-Type": "application/json"]
                    )!,
                    data
                )
            }

            XCTAssertEqual(request.url?.absoluteString, "https://cdn.example.com/seedance/video.mp4")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
            return (
                HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "video/mp4"]
                )!,
                fakeVideoBytes
            )
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("A glowing jellyfish drifts over downtown")])],
            modelID: "bytedance/seedance-2.0-fast",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(requestCount, 4)

        let videoEvent = events.first { event in
            if case .contentDelta(.video) = event { return true }
            return false
        }
        guard case .contentDelta(.video(let video)) = videoEvent else {
            return XCTFail("Expected contentDelta with video")
        }
        XCTAssertEqual(video.mimeType, "video/mp4")

        let localURL = try XCTUnwrap(video.url)
        let savedData = try Data(contentsOf: localURL)
        XCTAssertEqual(savedData, fakeVideoBytes)
        try? FileManager.default.removeItem(at: localURL)
    }

    func testOpenRouterVideoGenerationUsesAuthorizedFallbackDownloadEndpoint() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "or",
            name: "OpenRouter",
            type: .openrouter,
            apiKey: "ignored",
            baseURL: "https://openrouter.ai/api/v1",
            models: [
                ModelCatalog.modelInfo(for: "bytedance/seedance-2.0-fast", provider: .openrouter)
            ]
        )

        let fakeVideoBytes = Data([0x00, 0x00, 0x00, 0x1C, 0x66, 0x74, 0x79, 0x70])

        var requestCount = 0
        protocolType.requestHandler = { request in
            requestCount += 1

            if requestCount == 1 {
                XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/videos")
                let response: [String: Any] = [
                    "id": "vid_seed_fallback_1",
                    "status": "pending",
                    "polling_url": "https://openrouter.ai/api/v1/videos/vid_seed_fallback_1"
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 202, httpVersion: nil, headerFields: nil)!, data)
            } else if requestCount == 2 {
                XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/videos/vid_seed_fallback_1")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
                let response: [String: Any] = [
                    "id": "vid_seed_fallback_1",
                    "status": "completed",
                    "output": [["type": "video"]]
                ]
                let data = try JSONSerialization.data(withJSONObject: response)
                return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
            }

            XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/videos/vid_seed_fallback_1/content?index=0")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
            return (
                HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "video/mp4"]
                )!,
                fakeVideoBytes
            )
        }

        let adapter = OpenRouterAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("A silver paper plane flies through rain")])],
            modelID: "bytedance/seedance-2.0-fast",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(requestCount, 3)

        let videoEvent = events.first { event in
            if case .contentDelta(.video) = event { return true }
            return false
        }
        guard case .contentDelta(.video(let video)) = videoEvent else {
            return XCTFail("Expected contentDelta with video")
        }
        XCTAssertEqual(video.mimeType, "video/mp4")

        let localURL = try XCTUnwrap(video.url)
        let savedData = try Data(contentsOf: localURL)
        XCTAssertEqual(savedData, fakeVideoBytes)
        try? FileManager.default.removeItem(at: localURL)
    }

    func testZhipuCodingPlanAdapterUsesDedicatedEndpointAndThinkingPayload() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "zhipu-coding-plan",
            name: "Zhipu Coding Plan",
            type: .zhipuCodingPlan,
            apiKey: "ignored",
            baseURL: "https://open.bigmodel.cn/api/coding/paas/v4",
            models: ModelCatalog.seededModels(for: .zhipuCodingPlan)
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://open.bigmodel.cn/api/coding/paas/v4/chat/completions")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "glm-5")

            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")
            XCTAssertNil(root["reasoning"])

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 3)
            XCTAssertEqual(messages[1]["role"] as? String, "assistant")
            XCTAssertEqual(messages[1]["reasoning_content"] as? String, "previous-think")
            XCTAssertNil(messages[1]["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_zhipu",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK",
                            "reasoning_content": "new-think"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let messages: [Message] = [
            Message(role: .user, content: [.text("first")]),
            Message(role: .assistant, content: [.text("answer"), .thinking(ThinkingBlock(text: "previous-think"))]),
            Message(role: .user, content: [.text("second")]),
        ]
        let stream = try await adapter.sendMessage(
            messages: messages,
            modelID: "glm-5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .high)),
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)
        guard case .messageStart = events[0] else { return XCTFail("Expected messageStart") }
        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "new-think")
        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")
        guard case .messageEnd = events[3] else { return XCTFail("Expected messageEnd") }
    }

    func testOpenAICompatibleMistralFetchModelsUsesMedium35CatalogMetadata() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "mistral",
            name: "Mistral",
            type: .mistral,
            apiKey: "ignored",
            baseURL: "https://example.com/v1"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/models")
            let response: [String: Any] = [
                "data": [
                    ["id": "mistral-medium-3.5"],
                    ["id": "unknown-mistral-model"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()
        let byID = Dictionary(uniqueKeysWithValues: models.map { ($0.id, $0) })

        let medium = try XCTUnwrap(byID["mistral-medium-3.5"])
        XCTAssertEqual(medium.name, "Mistral Medium 3.5")
        XCTAssertEqual(medium.contextWindow, 262_144)
        XCTAssertNil(medium.maxOutputTokens)
        XCTAssertEqual(medium.capabilities, [.streaming, .toolCalling, .vision, .reasoning])
        XCTAssertEqual(medium.reasoningConfig?.defaultEffort, .high)

        let unknown = try XCTUnwrap(byID["unknown-mistral-model"])
        XCTAssertEqual(unknown.capabilities, [.streaming, .toolCalling])
        XCTAssertEqual(unknown.contextWindow, 128_000)
        XCTAssertNil(unknown.reasoningConfig)
    }

    func testOpenAICompatibleMistralMedium35UsesOfficialReasoningAndThinkingChunks() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "mistral",
            name: "Mistral",
            type: .mistral,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v1/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "mistral-medium-3.5")
            XCTAssertEqual(root["reasoning_effort"] as? String, "high")
            XCTAssertNil(root["reasoning"])

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 2)
            XCTAssertEqual(messages[0]["role"] as? String, "assistant")
            let assistantContent = try XCTUnwrap(messages[0]["content"] as? [[String: Any]])
            XCTAssertEqual(assistantContent.count, 2)
            XCTAssertEqual(assistantContent[0]["type"] as? String, "thinking")
            XCTAssertEqual(assistantContent[0]["closed"] as? Bool, true)
            let thinking = try XCTUnwrap(assistantContent[0]["thinking"] as? [[String: Any]])
            XCTAssertEqual(thinking[0]["type"] as? String, "text")
            XCTAssertEqual(thinking[0]["text"] as? String, "previous-think")
            XCTAssertEqual(assistantContent[1]["type"] as? String, "text")
            XCTAssertEqual(assistantContent[1]["text"] as? String, "previous-answer")

            let response: [String: Any] = [
                "id": "cmpl_mistral_medium_35",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": [
                                [
                                    "type": "thinking",
                                    "thinking": [
                                        [
                                            "type": "text",
                                            "text": "new-think"
                                        ]
                                    ],
                                    "closed": true
                                ],
                                [
                                    "type": "text",
                                    "text": "new-answer"
                                ]
                            ]
                        ],
                        "finish_reason": "stop"
                    ]
                ],
                "usage": [
                    "prompt_tokens": 10,
                    "completion_tokens": 20,
                    "total_tokens": 30
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        var controls = GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .medium))
        controls.providerSpecific = [
            "reasoning": AnyCodable(["effort": "low"]),
            "reasoning_effort": AnyCodable("none")
        ]

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [
                Message(role: .assistant, content: [
                    .text("previous-answer"),
                    .thinking(ThinkingBlock(text: "previous-think"))
                ]),
                Message(role: .user, content: [.text("next")])
            ],
            modelID: "mistral-medium-3.5",
            controls: controls,
            tools: [],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 4)
        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "cmpl_mistral_medium_35")
        guard case .thinkingDelta(.thinking(let reasoning, _)) = events[1] else { return XCTFail("Expected thinkingDelta") }
        XCTAssertEqual(reasoning, "new-think")
        guard case .contentDelta(.text(let content)) = events[2] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "new-answer")
        guard case .messageEnd(let usage) = events[3] else { return XCTFail("Expected messageEnd") }
        XCTAssertEqual(usage?.inputTokens, 10)
        XCTAssertEqual(usage?.outputTokens, 20)
    }

    func testOpenAICompatibleMistralSmall4UsesOfficialReasoningEffort() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "mistral",
            name: "Mistral",
            type: .mistral,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "mistral-small-4-0-26-03")
            XCTAssertEqual(root["reasoning_effort"] as? String, "high")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_mistral_small_4",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "mistral-small-4-0-26-03",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .low)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenAICompatibleMagistralMediumReasoningOffUsesNone() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "mistral",
            name: "Mistral",
            type: .mistral,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["model"] as? String, "magistral-medium-1-2-25-09")
            XCTAssertEqual(root["reasoning_effort"] as? String, "none")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_magistral_off",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "magistral-medium-1-2-25-09",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testOpenAICompatibleMistralMedium35ReasoningOffUsesNone() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "mistral",
            name: "Mistral",
            type: .mistral,
            apiKey: "ignored",
            baseURL: "https://example.com"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)
            XCTAssertEqual(root["reasoning_effort"] as? String, "none")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_mistral_off",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "mistral-medium-3.5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testZhipuCodingPlanAdapterSendsThinkingAndReasoningEffortForGLM53() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "zhipu-coding-plan",
            name: "Zhipu Coding Plan",
            type: .zhipuCodingPlan,
            apiKey: "ignored",
            baseURL: "https://open.bigmodel.cn/api/coding/paas/v4",
            models: ModelCatalog.seededModels(for: .zhipuCodingPlan)
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://open.bigmodel.cn/api/coding/paas/v4/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "glm-5.3")
            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")
            XCTAssertEqual(root["reasoning_effort"] as? String, "max")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_zhipu_glm53",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "glm-5.3",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testZhipuCodingPlanAdapterNeverDisablesThinkingForGLM53() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "zhipu-coding-plan",
            name: "Zhipu Coding Plan",
            type: .zhipuCodingPlan,
            apiKey: "ignored",
            baseURL: "https://open.bigmodel.cn/api/coding/paas/v4"
        )

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")
            XCTAssertEqual(root["reasoning_effort"] as? String, "low")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_zhipu_glm53_off",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            return (
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                try JSONSerialization.data(withJSONObject: response)
            )
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "glm-5.3[1m]",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false, effort: ReasoningEffort.none)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testZhipuCodingPlanAdapterKeepsThinkingEnabledWhenEffortIsNil() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "zhipu-coding-plan",
            name: "Zhipu Coding Plan",
            type: .zhipuCodingPlan,
            apiKey: "ignored",
            baseURL: "https://open.bigmodel.cn/api/coding/paas/v4",
            models: ModelCatalog.seededModels(for: .zhipuCodingPlan)
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://open.bigmodel.cn/api/coding/paas/v4/chat/completions")
            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            let thinking = try XCTUnwrap(root["thinking"] as? [String: Any])
            XCTAssertEqual(thinking["type"] as? String, "enabled")
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_zhipu_nil_effort",
                "choices": [
                    [
                        "message": [
                            "role": "assistant",
                            "content": "OK"
                        ],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = OpenAICompatibleAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hello")])],
            modelID: "glm-5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testCohereAdapterBuildsChatRequestAndParsesToolCalls() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        let providerConfig = ProviderConfig(
            id: "co",
            name: "Cohere",
            type: .cohere,
            apiKey: "ignored",
            baseURL: "https://example.com/v2"
        )

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.com/v2/chat")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")

            let body = try XCTUnwrap(requestBodyData(request))
            let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let root = try XCTUnwrap(json)

            XCTAssertEqual(root["model"] as? String, "command-r-plus")
            XCTAssertEqual(root["stream"] as? Bool, false)
            XCTAssertEqual(root["max_tokens"] as? Int, 12)
            XCTAssertEqual(root["temperature"] as? Double, 0.2)
            XCTAssertEqual(root["p"] as? Double, 0.9)

            let messages = try XCTUnwrap(root["messages"] as? [[String: Any]])
            XCTAssertEqual(messages.count, 4)
            XCTAssertEqual(messages[0]["role"] as? String, "system")
            XCTAssertEqual(messages[0]["content"] as? String, "sys")
            XCTAssertEqual(messages[1]["role"] as? String, "user")
            XCTAssertEqual(messages[1]["content"] as? String, "hi")

            let assistant = try XCTUnwrap(messages[2] as [String: Any])
            XCTAssertEqual(assistant["role"] as? String, "assistant")
            XCTAssertEqual(assistant["content"] as? String, "answer")

            let toolCalls = try XCTUnwrap(assistant["tool_calls"] as? [[String: Any]])
            XCTAssertEqual(toolCalls.count, 1)
            XCTAssertEqual(toolCalls[0]["id"] as? String, "call_1")
            let fn = try XCTUnwrap(toolCalls[0]["function"] as? [String: Any])
            XCTAssertEqual(fn["name"] as? String, "tool_name")
            XCTAssertEqual(fn["arguments"] as? String, "{\"q\":\"x\"}")

            XCTAssertEqual(messages[3]["role"] as? String, "tool")
            XCTAssertEqual(messages[3]["tool_call_id"] as? String, "call_1")
            XCTAssertEqual(messages[3]["content"] as? String, "tool result")

            let tools = try XCTUnwrap(root["tools"] as? [[String: Any]])
            XCTAssertEqual(tools.count, 1)
            let tool = try XCTUnwrap(tools[0]["function"] as? [String: Any])
            XCTAssertEqual(tool["name"] as? String, "tool_name")

            let response: [String: Any] = [
                "id": "msg_123",
                "finish_reason": "COMPLETE",
                "message": [
                    "role": "assistant",
                    "content": [
                        [
                            "type": "text",
                            "text": "OK"
                        ]
                    ],
                    "tool_calls": [
                        [
                            "id": "call_2",
                            "type": "function",
                            "function": [
                                "name": "tool_name",
                                "arguments": "{\"q\":\"y\"}"
                            ]
                        ]
                    ]
                ],
                "usage": [
                    "tokens": [
                        "input_tokens": 1,
                        "output_tokens": 2
                    ]
                ]
            ]

            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = CohereAdapter(providerConfig: providerConfig, apiKey: "test-key", networkManager: networkManager)

        let tool = ToolDefinition(
            id: "t",
            name: "tool_name",
            description: "desc",
            parameters: ParameterSchema(
                properties: [
                    "q": PropertySchema(type: "string", description: "query")
                ],
                required: ["q"]
            ),
            source: .builtin
        )

        let messages: [Message] = [
            Message(role: .system, content: [.text("sys")]),
            Message(role: .user, content: [.text("hi")]),
            Message(
                role: .assistant,
                content: [.text("answer")],
                toolCalls: [ToolCall(id: "call_1", name: "tool_name", arguments: ["q": AnyCodable("x")])]
            ),
            Message(
                role: .tool,
                content: [],
                toolResults: [ToolResult(toolCallID: "call_1", toolName: "tool_name", content: "tool result")]
            )
        ]

        let stream = try await adapter.sendMessage(
            messages: messages,
            modelID: "command-r-plus",
            controls: GenerationControls(temperature: 0.2, maxTokens: 12, topP: 0.9),
            tools: [tool],
            streaming: false
        )

        var events: [StreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events.count, 5)

        guard case .messageStart(let id) = events[0] else { return XCTFail("Expected messageStart") }
        XCTAssertEqual(id, "msg_123")

        guard case .contentDelta(.text(let content)) = events[1] else { return XCTFail("Expected contentDelta") }
        XCTAssertEqual(content, "OK")

        guard case .toolCallStart(let call) = events[2] else { return XCTFail("Expected toolCallStart") }
        XCTAssertEqual(call.id, "call_2")
        XCTAssertEqual(call.name, "tool_name")
        XCTAssertEqual(call.arguments["q"]?.value as? String, "y")

        guard case .toolCallEnd(let endCall) = events[3] else { return XCTFail("Expected toolCallEnd") }
        XCTAssertEqual(endCall.id, "call_2")
        XCTAssertEqual(endCall.name, "tool_name")

        guard case .messageEnd(let usage) = events[4] else { return XCTFail("Expected messageEnd") }
        XCTAssertEqual(usage?.inputTokens, 1)
        XCTAssertEqual(usage?.outputTokens, 2)
    }

    // MARK: Modal

    private func makeModalProviderConfig(baseURL: String = "https://inference.us-west.modal.direct/v1") -> ProviderConfig {
        ProviderConfig(
            id: "modal",
            name: "Modal",
            type: .modal,
            apiKey: "ignored",
            baseURL: baseURL
        )
    }

    private func modalStubResponse(for request: URLRequest) throws -> (HTTPURLResponse, Data) {
        let response: [String: Any] = [
            "id": "cmpl_modal",
            "choices": [
                [
                    "message": ["role": "assistant", "content": "OK"],
                    "finish_reason": "stop"
                ]
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: response)
        return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
    }

    func testModalAdapterSendsProxyTokenPairHeaders() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            XCTAssertEqual(
                request.url?.absoluteString,
                "https://inference.us-west.modal.direct/v1/chat/completions"
            )
            // Modal's proxy speaks the split header pair; Authorization stays free.
            XCTAssertEqual(request.value(forHTTPHeaderField: "Modal-Key"), "wk-abc")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Modal-Secret"), "ws-def")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))

            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "moonshotai/Kimi-K3")
            XCTAssertEqual(root["stream"] as? Bool, false)

            let response: [String: Any] = [
                "id": "cmpl_modal",
                "choices": [
                    [
                        "message": ["role": "assistant", "content": "OK"],
                        "finish_reason": "stop"
                    ]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = ModalAdapter(
            providerConfig: makeModalProviderConfig(),
            apiKey: "wk-abc\nws-def",
            networkManager: networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "moonshotai/Kimi-K3",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testModalAdapterOmitsReasoningEffortWhenNoEffortChosen() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            // Nothing chosen → send no reasoning key at all rather than guessing at
            // a wire shape the gateway may reject.
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["chat_template_kwargs"])
            XCTAssertNil(root["chat_template_args"])
            XCTAssertNil(root["reasoning"])

            let response: [String: Any] = [
                "id": "cmpl_modal",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = ModalAdapter(
            providerConfig: makeModalProviderConfig(),
            apiKey: "wk-abc.ws-def",
            networkManager: networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "moonshotai/Kimi-K3",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testModalAdapterSendsTopLevelReasoningEffortWhenChosen() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["reasoning_effort"] as? String, "max")
            XCTAssertNil(root["chat_template_kwargs"])

            let response: [String: Any] = [
                "id": "cmpl_modal",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = ModalAdapter(
            providerConfig: makeModalProviderConfig(),
            apiKey: "wk-abc.ws-def",
            networkManager: networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "moonshotai/Kimi-K3",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testModalAdapterPostsToTheModelEndpointURLWithTheRepoID() async throws {
        let endpoint = try XCTUnwrap(
            ModalEndpointSupport.modelInfo(
                fromPasted: "https://acme--qwen-server.us-west.modal.direct",
                nickname: nil,
                upstreamModelID: "Qwen/Qwen3.8-2.4T-A95B"
            )
        )
        var config = makeModalProviderConfig()
        config.models = [endpoint]

        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            XCTAssertEqual(
                request.url?.absoluteString,
                "https://acme--qwen-server.us-west.modal.direct/v1/chat/completions"
            )
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "Qwen/Qwen3.8-2.4T-A95B")
            return try self.modalStubResponse(for: request)
        }

        let adapter = ModalAdapter(
            providerConfig: config,
            apiKey: "wk-abc.ws-def",
            networkManager: networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: endpoint.id,
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testModalAdapterOmitsNoneEffortForAlwaysOnQwen38() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "Qwen/Qwen3.8-2.4T-A95B")
            // HF: thinking cannot be disabled. Sending `none` would be a 400-class
            // request; omit the key so SGLang keeps its default (`xhigh`).
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["chat_template_kwargs"])
            XCTAssertNil(root["enable_thinking"])
            XCTAssertNil(root["preserve_thinking"])

            return try self.modalStubResponse(for: request)
        }

        let adapter = ModalAdapter(
            providerConfig: makeModalProviderConfig(),
            apiKey: "wk-abc.ws-def",
            networkManager: networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "Qwen/Qwen3.8-2.4T-A95B",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testModalAdapterOmitsNoneEffortForAlwaysOnGLM53Flash() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["model"] as? String, "zai-org/GLM-5.3-Flash")
            XCTAssertNil(root["reasoning_effort"])
            return try self.modalStubResponse(for: request)
        }

        let adapter = ModalAdapter(
            providerConfig: makeModalProviderConfig(),
            apiKey: "wk-abc.ws-def",
            networkManager: networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "zai-org/GLM-5.3-Flash",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testModalAdapterSendsQwen38DocumentedReasoningEfforts() async throws {
        for effort in [ReasoningEffort.low, .medium, .xhigh] {
            let (configuration, protocolType) = makeMockedSessionConfiguration()
            let networkManager = NetworkManager(configuration: configuration)

            protocolType.requestHandler = { request in
                let body = try XCTUnwrap(requestBodyData(request))
                let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
                XCTAssertEqual(root["reasoning_effort"] as? String, effort.rawValue)
                XCTAssertNil(root["chat_template_kwargs"])
                return try self.modalStubResponse(for: request)
            }

            let adapter = ModalAdapter(
                providerConfig: makeModalProviderConfig(),
                apiKey: "wk-abc.ws-def",
                networkManager: networkManager
            )
            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hi")])],
                modelID: "Qwen/Qwen3.8-2.4T-A95B",
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort)),
                tools: [],
                streaming: false
            )
            for try await _ in stream {}
        }
    }

    func testModalAdapterMapsUnsupportedQwen38EffortToXhigh() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            // `high` / `max` are not in the documented band; closest supported is xhigh.
            XCTAssertEqual(root["reasoning_effort"] as? String, "xhigh")
            return try self.modalStubResponse(for: request)
        }

        let adapter = ModalAdapter(
            providerConfig: makeModalProviderConfig(),
            apiKey: "wk-abc.ws-def",
            networkManager: networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "Qwen/Qwen3.8-2.4T-A95B",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max)),
            tools: [],
            streaming: false
        )
        for try await _ in stream {}
    }

    func testModalAdapterSendsNoneEffortWhenReasoningDisabled() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            // "none" is in the documented band for Kimi K3 / Inkling.
            XCTAssertEqual(root["reasoning_effort"] as? String, "none")

            let response: [String: Any] = [
                "id": "cmpl_modal",
                "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = ModalAdapter(
            providerConfig: makeModalProviderConfig(),
            apiKey: "wk-abc.ws-def",
            networkManager: networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "moonshotai/Kimi-K3",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false)),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    func testModalAdapterRequestsUsageWhenStreaming() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            let body = try XCTUnwrap(requestBodyData(request))
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(root["stream"] as? Bool, true)
            XCTAssertEqual((root["stream_options"] as? [String: Any])?["include_usage"] as? Bool, true)

            let sse = """
            data: {"id":"cmpl_modal","choices":[{"delta":{"reasoning_content":"thinking"}}]}

            data: {"id":"cmpl_modal","choices":[{"delta":{"content":"OK"}}]}

            data: [DONE]

            """
            let data = Data(sse.utf8)
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "text/event-stream"]
            )!
            return (response, data)
        }

        let adapter = ModalAdapter(
            providerConfig: makeModalProviderConfig(),
            apiKey: "wk-abc.ws-def",
            networkManager: networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "moonshotai/Kimi-K3",
            controls: GenerationControls(),
            tools: [],
            streaming: true
        )

        var sawThinking = false
        var sawText = false
        for try await event in stream {
            if case .thinkingDelta(.thinking(let text, _)) = event, text == "thinking" { sawThinking = true }
            if case .contentDelta(.text(let text)) = event, text == "OK" { sawText = true }
        }

        // vLLM streams thinking on `reasoning_content`.
        XCTAssertTrue(sawThinking)
        XCTAssertTrue(sawText)
    }

    func testModalAdapterFetchModelsUsesProxyTokenPairAndCatalogMetadata() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(
                request.url?.absoluteString,
                "https://inference.us-west.modal.direct/v1/models"
            )
            // Discovery must authenticate the same way the chat request does.
            XCTAssertEqual(request.value(forHTTPHeaderField: "Modal-Key"), "wk-abc")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Modal-Secret"), "ws-def")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))

            let response: [String: Any] = [
                "object": "list",
                "data": [
                    ["id": "moonshotai/Kimi-K3", "object": "model"],
                    ["id": "Qwen/Qwen3.8-2.4T-A95B", "object": "model"],
                    ["id": "my-endpoint.us-west.modal.direct", "object": "model"]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: response)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = ModalAdapter(
            providerConfig: makeModalProviderConfig(),
            apiKey: "wk-abc.ws-def",
            networkManager: networkManager
        )
        let models = try await adapter.fetchAvailableModels()

        XCTAssertEqual(
            models.map(\.id),
            ["moonshotai/Kimi-K3", "Qwen/Qwen3.8-2.4T-A95B", "my-endpoint.us-west.modal.direct"]
        )

        // A Shared API model picks up its catalog metadata…
        let kimi = try XCTUnwrap(models.first)
        XCTAssertEqual(kimi.name, "Kimi K3")
        XCTAssertEqual(kimi.contextWindow, 1_048_576)
        XCTAssertTrue(kimi.capabilities.contains(.vision))

        let qwen = models[1]
        XCTAssertEqual(qwen.name, "Qwen3.8 Max")
        XCTAssertEqual(qwen.contextWindow, 1_000_000)
        XCTAssertEqual(qwen.maxOutputTokens, 262_144)
        XCTAssertTrue(qwen.capabilities.contains(.reasoning))
        XCTAssertFalse(qwen.capabilities.contains(.vision))

        // …while an Auto Endpoint reached by hostname gets a readable name and the
        // conservative fallback, since its model is unknowable from the ID.
        // Do not stamp a dedicated requestBaseURL: Shared API routes on the
        // hostname `model` field (modal.com/docs/guide/endpoint-integrations).
        let endpoint = models[2]
        XCTAssertEqual(endpoint.name, "my-endpoint")
        XCTAssertEqual(endpoint.contextWindow, 128_000)
        XCTAssertFalse(endpoint.capabilities.contains(.vision))
        XCTAssertNil(endpoint.catalogMetadata?.requestBaseURL)
    }

    func testModalAdapterFetchModelsFallsBackToBearerForANonPairCredential() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sk-plain-key")
            XCTAssertNil(request.value(forHTTPHeaderField: "Modal-Key"))

            let data = try JSONSerialization.data(withJSONObject: ["object": "list", "data": []])
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let adapter = ModalAdapter(
            providerConfig: makeModalProviderConfig(),
            apiKey: "sk-plain-key",
            networkManager: networkManager
        )
        let models = try await adapter.fetchAvailableModels()
        XCTAssertTrue(models.isEmpty)
    }

    func testModalAdapterTargetsAutoEndpointURLWhenPasted() async throws {
        let (configuration, protocolType) = makeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        protocolType.requestHandler = { request in
            XCTAssertEqual(
                request.url?.absoluteString,
                "https://my-endpoint.us-east.modal.direct/v1/chat/completions"
            )
            return try self.modalStubResponse(for: request)
        }

        let adapter = ModalAdapter(
            providerConfig: makeModalProviderConfig(baseURL: "https://my-endpoint.us-east.modal.direct"),
            apiKey: "wk-abc.ws-def",
            networkManager: networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "moonshotai/Kimi-K3",
            controls: GenerationControls(),
            tools: [],
            streaming: false
        )

        for try await _ in stream {}
    }

    /// Sep 2026 census records declare per-model effort bands
    /// (`ModelReasoningConfig.supportedEfforts`). Request-time normalization must
    /// honor them: values inside the declared band pass through untouched, and
    /// models whose band has no `none` fall back to the lowest rung instead of
    /// emitting an out-of-band `effort: "none"`.
    func testDeclaredEffortBandsSurviveRequestMapping() async throws {
        func runAdapter(
            _ makeAdapter: (NetworkManager) -> any LLMProviderAdapter,
            modelID: String,
            controls: GenerationControls,
            assertBody: @escaping ([String: Any]) throws -> Void
        ) async throws {
            let (configuration, protocolType) = makeMockedSessionConfiguration()
            let networkManager = NetworkManager(configuration: configuration)
            protocolType.requestHandler = { request in
                let body = try XCTUnwrap(requestBodyData(request))
                let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
                try assertBody(root)
                let response: [String: Any] = [
                    "id": "cmpl_declared_band",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
                return (
                    HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    try JSONSerialization.data(withJSONObject: response)
                )
            }
            let adapter = makeAdapter(networkManager)
            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hi")])],
                modelID: modelID,
                controls: controls,
                tools: [],
                streaming: false
            )
            for try await _ in stream {}
        }

        func chatConfig(_ type: ProviderType, _ baseURL: String) -> ProviderConfig {
            ProviderConfig(id: type.rawValue, name: type.displayName, type: type, apiKey: "ignored", baseURL: baseURL)
        }

        // OpenRouter Aion: declared band is low/high/max — `max` must reach the
        // wire, not normalize to the generic low/medium/high fallback.
        try await runAdapter(
            { OpenRouterAdapter(providerConfig: chatConfig(.openrouter, "https://openrouter.ai/api/v1"), apiKey: "k", networkManager: $0) },
            modelID: "aion-labs/aion-3.5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "max")
            XCTAssertEqual(root["include_reasoning"] as? Bool, true)
        }

        // OpenRouter GLM-5.3 Prime: always-on (family rejects disabled thinking),
        // so an Off control must send the lowest band rung, never "none".
        try await runAdapter(
            { OpenRouterAdapter(providerConfig: chatConfig(.openrouter, "https://openrouter.ai/api/v1"), apiKey: "k", networkManager: $0) },
            modelID: "z-ai/glm-5.3-prime",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "low")
            XCTAssertEqual(root["include_reasoning"] as? Bool, true)
        }

        // Vercel Opus 5.5 Fast: upstream adaptive-only, so Off also maps to the
        // band floor on the shared OpenAI-compatible builder.
        try await runAdapter(
            { OpenAICompatibleAdapter(providerConfig: chatConfig(.vercelAIGateway, "https://ai-gateway.vercel.sh/v1"), apiKey: "k", networkManager: $0) },
            modelID: "anthropic/claude-opus-5.5-fast",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "low")
        }

        // Vercel GPT-6 fast variants: declared none…max band — xhigh and max
        // must not collapse to "high".
        for effort: ReasoningEffort in [.xhigh, .max] {
            try await runAdapter(
                { OpenAICompatibleAdapter(providerConfig: chatConfig(.vercelAIGateway, "https://ai-gateway.vercel.sh/v1"), apiKey: "k", networkManager: $0) },
                modelID: "openai/gpt-6-luna-fast",
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort))
            ) { root in
                let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
                XCTAssertEqual(reasoning["effort"] as? String, effort.rawValue)
            }
        }

        // DeepInfra Opus 5.5: declared low…max — `max` passes through.
        try await runAdapter(
            { OpenAICompatibleAdapter(providerConfig: chatConfig(.deepinfra, "https://api.deepinfra.com/v1/openai"), apiKey: "k", networkManager: $0) },
            modelID: "anthropic/claude-opus-5-5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "max")
        }

        // Fireworks Ember-1: declared low/medium/high/max — `max` stays `max`.
        try await runAdapter(
            { FireworksAdapter(providerConfig: chatConfig(.fireworks, "https://api.fireworks.ai/inference/v1"), apiKey: "k", networkManager: $0) },
            modelID: "accounts/fireworks/models/ember-1",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max))
        ) { root in
            XCTAssertEqual(root["reasoning_effort"] as? String, "max")
        }

        // Databricks Opus 5.5: FMAPI documents low/medium/high/xhigh/max —
        // the adapter must emit the extended values, not collapse to "high".
        for (effort, expected) in [(ReasoningEffort.high, "high"), (.xhigh, "xhigh"), (.max, "max")] {
            try await runAdapter(
                { DatabricksAdapter(providerConfig: chatConfig(.databricks, "https://dbc-1234.cloud.databricks.com"), apiKey: "k", networkManager: $0) },
                modelID: "databricks-claude-opus-5-5",
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort))
            ) { root in
                XCTAssertEqual(root["reasoning_effort"] as? String, expected)
            }
        }

        // OpenCode Go Beam Free: declared band is low/medium/high/xhigh/max —
        // xhigh and max must survive to the wire, and minimal clamps to low.
        for (effort, expected) in [
            (ReasoningEffort.minimal, "low"),
            (.low, "low"),
            (.medium, "medium"),
            (.high, "high"),
            (.xhigh, "xhigh"),
            (.max, "max"),
        ] {
            try await runAdapter(
                { OpenCodeGoAdapter(providerConfig: chatConfig(.opencodeGo, OpenCodeGoAdapter.hardcodedBaseURL), apiKey: "k", networkManager: $0) },
                modelID: "beam-free",
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort))
            ) { root in
                XCTAssertEqual(root["reasoning_effort"] as? String, expected, "beam-free \(effort)")
            }
        }

        // OpenCode Go Step 5 Preview: declared band is low/medium/high —
        // xhigh and max clamp down to high.
        for (effort, expected) in [(ReasoningEffort.xhigh, "high"), (.max, "high")] {
            try await runAdapter(
                { OpenCodeGoAdapter(providerConfig: chatConfig(.opencodeGo, OpenCodeGoAdapter.hardcodedBaseURL), apiKey: "k", networkManager: $0) },
                modelID: "step-5-preview",
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort))
            ) { root in
                XCTAssertEqual(root["reasoning_effort"] as? String, expected, "step-5-preview \(effort)")
            }
        }
    }

    /// 2026-09-29 census: request shapes for the new always-on / declared-band records.
    /// MiniMax-M3.1-Flash-Preview must never see `thinking: disabled` or effort `none`
    /// (both 400); the Cloudflare / Vercel / OpenRouter copies of always-on models fall back
    /// to their band floor instead of `none`; declared `xhigh` / `max` reach the wire.
    func testSeptember2026Week5ReasoningWireShapes() async throws {
        func runAdapter(
            _ makeAdapter: (NetworkManager) -> any LLMProviderAdapter,
            modelID: String,
            controls: GenerationControls,
            assertBody: @escaping ([String: Any]) throws -> Void
        ) async throws {
            let (configuration, protocolType) = makeMockedSessionConfiguration()
            let networkManager = NetworkManager(configuration: configuration)
            protocolType.requestHandler = { request in
                let body = try XCTUnwrap(requestBodyData(request))
                let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
                try assertBody(root)
                let response: [String: Any] = [
                    "id": "cmpl_week5",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
                return (
                    HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    try JSONSerialization.data(withJSONObject: response)
                )
            }
            let adapter = makeAdapter(networkManager)
            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hi")])],
                modelID: modelID,
                controls: controls,
                tools: [],
                streaming: false
            )
            for try await _ in stream {}
        }

        func chatConfig(_ type: ProviderType, _ baseURL: String) -> ProviderConfig {
            ProviderConfig(id: type.rawValue, name: type.displayName, type: type, apiKey: "ignored", baseURL: baseURL)
        }

        // MiniMax-M3.1-Flash-Preview (Token-Plan-only model): depth is `reasoning_effort`,
        // `thinking` is only ever `adaptive`.
        for providerType in [ProviderType.minimaxCodingPlan] {
            for (effort, expected) in [(ReasoningEffort.low, "low"), (.medium, "medium"), (.high, "high"),
                                       (.xhigh, "xhigh"), (.max, "max")] {
                try await runAdapter(
                    { OpenAICompatibleAdapter(providerConfig: chatConfig(providerType, "https://api.minimax.io/v1"), apiKey: "k", networkManager: $0) },
                    modelID: "MiniMax-M3.1-Flash-Preview",
                    controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort))
                ) { root in
                    XCTAssertEqual((root["thinking"] as? [String: Any])?["type"] as? String, "adaptive", "\(providerType) \(effort)")
                    XCTAssertEqual(root["reasoning_effort"] as? String, expected, "\(providerType) \(effort)")
                }
            }
            // Off cannot be honored: never `disabled`, never `none` — the band floor instead.
            try await runAdapter(
                { OpenAICompatibleAdapter(providerConfig: chatConfig(providerType, "https://api.minimax.io/v1"), apiKey: "k", networkManager: $0) },
                modelID: "MiniMax-M3.1-Flash-Preview",
                controls: GenerationControls(reasoning: ReasoningControls(enabled: false))
            ) { root in
                XCTAssertEqual((root["thinking"] as? [String: Any])?["type"] as? String, "adaptive")
                XCTAssertEqual(root["reasoning_effort"] as? String, "low")
            }
            // A conversation that never touched reasoning sends neither field (server default: adaptive, max).
            try await runAdapter(
                { OpenAICompatibleAdapter(providerConfig: chatConfig(providerType, "https://api.minimax.io/v1"), apiKey: "k", networkManager: $0) },
                modelID: "MiniMax-M3.1-Flash-Preview",
                controls: GenerationControls()
            ) { root in
                XCTAssertNil(root["thinking"])
                XCTAssertNil(root["reasoning_effort"])
            }
        }
        // The pay-as-you-go provider has no record for a Token-Plan-only ID, so the model is
        // unknown there: no reasoning UI and no reasoning fields are sent (server default applies).
        try await runAdapter(
            { OpenAICompatibleAdapter(providerConfig: chatConfig(.minimax, "https://api.minimax.io/v1"), apiKey: "k", networkManager: $0) },
            modelID: "MiniMax-M3.1-Flash-Preview",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false))
        ) { root in
            XCTAssertNil(root["thinking"])
            XCTAssertNil(root["reasoning_effort"])
        }
        // MiniMax-M3 keeps its `thinking` toggle (regression guard for the shared mapping).
        try await runAdapter(
            { OpenAICompatibleAdapter(providerConfig: chatConfig(.minimaxCodingPlan, "https://api.minimax.io/v1"), apiKey: "k", networkManager: $0) },
            modelID: "MiniMax-M3",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false))
        ) { root in
            XCTAssertEqual((root["thinking"] as? [String: Any])?["type"] as? String, "disabled")
            XCTAssertNil(root["reasoning_effort"])
        }

        // Cloudflare: Opus 5.5 ("Adaptive Thinking: Always on") and Grok 4.7 fall back to the
        // band floor when Off; declared xhigh / max survive; GPT-6 keeps its none…max band.
        let cloudflareURL = "https://gateway.ai.cloudflare.com/v1/acct/gw/compat"
        for modelID in ["anthropic/claude-opus-5.5", "xai/grok-4.7"] {
            try await runAdapter(
                { OpenAICompatibleAdapter(providerConfig: chatConfig(.cloudflareAIGateway, cloudflareURL), apiKey: "k", networkManager: $0) },
                modelID: modelID,
                controls: GenerationControls(reasoning: ReasoningControls(enabled: false))
            ) { root in
                let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any], modelID)
                XCTAssertEqual(reasoning["effort"] as? String, "low", modelID)
            }
        }
        try await runAdapter(
            { OpenAICompatibleAdapter(providerConfig: chatConfig(.cloudflareAIGateway, cloudflareURL), apiKey: "k", networkManager: $0) },
            modelID: "anthropic/claude-opus-5.5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "max")
        }
        try await runAdapter(
            { OpenAICompatibleAdapter(providerConfig: chatConfig(.cloudflareAIGateway, cloudflareURL), apiKey: "k", networkManager: $0) },
            modelID: "xai/grok-4.7",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "xhigh")
        }
        for (modelID, effort) in [("openai/gpt-6-sol", ReasoningEffort.max), ("openai/gpt-6-luna", .xhigh)] {
            try await runAdapter(
                { OpenAICompatibleAdapter(providerConfig: chatConfig(.cloudflareAIGateway, cloudflareURL), apiKey: "k", networkManager: $0) },
                modelID: modelID,
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort))
            ) { root in
                let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any], modelID)
                XCTAssertEqual(reasoning["effort"] as? String, effort.rawValue, modelID)
            }
        }
        // GPT-6 Sol can genuinely turn reasoning off (band includes `none`).
        try await runAdapter(
            { OpenAICompatibleAdapter(providerConfig: chatConfig(.cloudflareAIGateway, cloudflareURL), apiKey: "k", networkManager: $0) },
            modelID: "openai/gpt-6-sol",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "none")
        }

        // Vercel Sonnet 5.5: no toggle, no `none` upstream — Off maps to `low`, max stays `max`.
        try await runAdapter(
            { OpenAICompatibleAdapter(providerConfig: chatConfig(.vercelAIGateway, "https://ai-gateway.vercel.sh/v1"), apiKey: "k", networkManager: $0) },
            modelID: "anthropic/claude-sonnet-5.5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "low")
        }
        try await runAdapter(
            { OpenAICompatibleAdapter(providerConfig: chatConfig(.vercelAIGateway, "https://ai-gateway.vercel.sh/v1"), apiKey: "k", networkManager: $0) },
            modelID: "anthropic/claude-sonnet-5.5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "max")
        }
        // Vercel Ember-1 publishes a reasoning toggle: Off really disables (`none`).
        try await runAdapter(
            { OpenAICompatibleAdapter(providerConfig: chatConfig(.vercelAIGateway, "https://ai-gateway.vercel.sh/v1"), apiKey: "k", networkManager: $0) },
            modelID: "fireworks/ember-1",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "none")
        }
        // Vercel Pixel Canary: band none/low/medium/xhigh — xhigh reaches the wire.
        try await runAdapter(
            { OpenAICompatibleAdapter(providerConfig: chatConfig(.vercelAIGateway, "https://ai-gateway.vercel.sh/v1"), apiKey: "k", networkManager: $0) },
            modelID: "stealth/pixel-canary",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .xhigh))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "xhigh")
        }

        // OpenRouter Sonnet 5.5 (mandatory reasoning): Off → band floor, max stays `max`.
        try await runAdapter(
            { OpenRouterAdapter(providerConfig: chatConfig(.openrouter, "https://openrouter.ai/api/v1"), apiKey: "k", networkManager: $0) },
            modelID: "anthropic/claude-sonnet-5.5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "low")
            XCTAssertEqual(root["include_reasoning"] as? Bool, true)
        }
        try await runAdapter(
            { OpenRouterAdapter(providerConfig: chatConfig(.openrouter, "https://openrouter.ai/api/v1"), apiKey: "k", networkManager: $0) },
            modelID: "anthropic/claude-sonnet-5.5",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .max))
        ) { root in
            let reasoning = try XCTUnwrap(root["reasoning"] as? [String: Any])
            XCTAssertEqual(reasoning["effort"] as? String, "max")
        }
    }

    /// Review feedback on #490: raw `providerSpecific` overrides are copied over the request body
    /// after reasoning is applied, so a stale `thinking` / `reasoning_effort` — e.g. left over from
    /// MiniMax-M3's toggle after a model switch inside the same conversation — must not reach
    /// MiniMax-M3.1-Flash-Preview, which returns HTTP 400 for both (and rejects `reasoning_split: false`).
    func testMiniMaxM31ReservesReasoningFieldsFromRawProviderOverrides() async throws {
        func runAdapter(
            modelID: String,
            controls: GenerationControls,
            assertBody: @escaping ([String: Any]) throws -> Void
        ) async throws {
            let (configuration, protocolType) = makeMockedSessionConfiguration()
            let networkManager = NetworkManager(configuration: configuration)
            protocolType.requestHandler = { request in
                let body = try XCTUnwrap(requestBodyData(request))
                let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
                try assertBody(root)
                let response: [String: Any] = [
                    "id": "cmpl_minimax_overrides",
                    "choices": [["message": ["role": "assistant", "content": "OK"], "finish_reason": "stop"]]
                ]
                return (
                    HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                    try JSONSerialization.data(withJSONObject: response)
                )
            }
            let config = ProviderConfig(
                id: "minimax-coding-plan",
                name: "MiniMax Token Plan",
                type: .minimaxCodingPlan,
                apiKey: "ignored",
                baseURL: "https://api.minimax.io/v1"
            )
            let adapter = OpenAICompatibleAdapter(providerConfig: config, apiKey: "k", networkManager: networkManager)
            let stream = try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("hi")])],
                modelID: modelID,
                controls: controls,
                tools: [],
                streaming: false
            )
            for try await _ in stream {}
        }

        let staleOverrides: [String: AnyCodable] = [
            "thinking": AnyCodable(["type": "disabled"] as [String: Any]),
            "reasoning_effort": AnyCodable("none"),
            "reasoning_split": AnyCodable(false),
            "top_k": AnyCodable(20),
        ]

        // Reasoning set: the valid adaptive / effort values survive the overrides; unrelated keys still pass.
        try await runAdapter(
            modelID: "MiniMax-M3.1-Flash-Preview",
            controls: GenerationControls(
                reasoning: ReasoningControls(enabled: true, effort: .max),
                providerSpecific: staleOverrides
            )
        ) { root in
            XCTAssertEqual((root["thinking"] as? [String: Any])?["type"] as? String, "adaptive")
            XCTAssertEqual(root["reasoning_effort"] as? String, "max")
            XCTAssertNil(root["reasoning_split"])
            XCTAssertEqual(root["top_k"] as? Int, 20)
        }

        // Reasoning never touched: the stale overrides are dropped, not sent (server default applies).
        try await runAdapter(
            modelID: "MiniMax-M3.1-Flash-Preview",
            controls: GenerationControls(providerSpecific: staleOverrides)
        ) { root in
            XCTAssertNil(root["thinking"])
            XCTAssertNil(root["reasoning_effort"])
            XCTAssertNil(root["reasoning_split"])
            XCTAssertEqual(root["top_k"] as? Int, 20)
        }

        // `reasoning_split: true` is valid for M3.1 and is not reserved.
        try await runAdapter(
            modelID: "MiniMax-M3.1-Flash-Preview",
            controls: GenerationControls(providerSpecific: ["reasoning_split": AnyCodable(true)])
        ) { root in
            XCTAssertEqual(root["reasoning_split"] as? Bool, true)
        }

        // The reservation is exact-ID: MiniMax-M3 (toggle) keeps honoring raw overrides.
        try await runAdapter(
            modelID: "MiniMax-M3",
            controls: GenerationControls(providerSpecific: staleOverrides)
        ) { root in
            XCTAssertEqual((root["thinking"] as? [String: Any])?["type"] as? String, "disabled")
            XCTAssertEqual(root["reasoning_effort"] as? String, "none")
            XCTAssertEqual(root["reasoning_split"] as? Bool, false)
        }
    }
}

// MARK: - URLProtocol stubbing

private final class MockURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private func makeMockedSessionConfiguration() -> (URLSessionConfiguration, MockURLProtocol.Type) {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [MockURLProtocol.self]
    return (config, MockURLProtocol.self)
}

private func requestBodyData(_ request: URLRequest) -> Data? {
    if let body = request.httpBody {
        return body
    }

    guard let stream = request.httpBodyStream else { return nil }

    stream.open()
    defer { stream.close() }

    var data = Data()
    let bufferSize = 16 * 1024
    var buffer = [UInt8](repeating: 0, count: bufferSize)

    while stream.hasBytesAvailable {
        let read = stream.read(&buffer, maxLength: bufferSize)
        if read < 0 {
            return nil
        }
        if read == 0 {
            break
        }
        data.append(buffer, count: read)
    }

    return data
}
