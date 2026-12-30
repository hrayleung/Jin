import XCTest
@testable import Jin

final class OMPPassAdapterTests: XCTestCase {

    func testOriginAndV1BaseURLNormalization() {
        XCTAssertEqual(OMPPassAdapter.normalizedOrigin(from: nil), "https://cloud.stencil.so")
        XCTAssertEqual(OMPPassAdapter.normalizedOrigin(from: "   "), "https://cloud.stencil.so")
        XCTAssertEqual(OMPPassAdapter.normalizedOrigin(from: "https://cloud.stencil.so"), "https://cloud.stencil.so")
        XCTAssertEqual(OMPPassAdapter.normalizedOrigin(from: "https://cloud.stencil.so/"), "https://cloud.stencil.so")
        XCTAssertEqual(OMPPassAdapter.normalizedOrigin(from: "https://cloud.stencil.so/v1"), "https://cloud.stencil.so")
        XCTAssertEqual(OMPPassAdapter.normalizedOrigin(from: "https://cloud.stencil.so/v1/"), "https://cloud.stencil.so")
        XCTAssertEqual(
            OMPPassAdapter.v1BaseURL(from: "https://pass.example.test/v1/"),
            "https://pass.example.test/v1"
        )
    }

    func testValidateAPIKeyChecksModelsEndpointWithBearerAndStencilClientHeaders() async throws {
        let (configuration, protocolType) = ompMakeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        var config = DefaultProviderSeeds.ompPass
        config.baseURL = "https://cloud.example.test"
        let adapter = OMPPassAdapter(providerConfig: config, apiKey: "sk-omp-test", networkManager: networkManager)

        let blankResult = try await adapter.validateAPIKey("   ")
        XCTAssertFalse(blankResult)

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://cloud.example.test/v1/models")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sk-omp-test")
            XCTAssertTrue(request.value(forHTTPHeaderField: "X-Stencil-Client")?.hasPrefix("Jin/") == true)
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Session-ID"), OMPPassRequestSupport.keyValidationSessionID)
            return (ompHTTPResponse(for: request, statusCode: 200), Data("{\"data\":[]}".utf8))
        }

        let valid = try await adapter.validateAPIKey("sk-omp-test")
        XCTAssertTrue(valid)

        protocolType.requestHandler = { request in
            (ompHTTPResponse(for: request, statusCode: 401), Data("{\"error\":\"unauthorized\"}".utf8))
        }

        let invalid = try await adapter.validateAPIKey("sk-omp-bad")
        XCTAssertFalse(invalid)
    }

    func testFetchAvailableModelsFiltersNonStreamingUnavailableAndClampsMaxOutputTokens() async throws {
        let (configuration, protocolType) = ompMakeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        var config = DefaultProviderSeeds.ompPass
        config.baseURL = "https://cloud.example.test/v1/"

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sk-omp-test")
            XCTAssertTrue(request.value(forHTTPHeaderField: "X-Stencil-Client")?.contains("(darwin-") == true)
            // Chat doesn't depend on the media models. `OMPPassModelListTests` covers those.
            if request.url?.path == "/v1/media/models" {
                return (ompHTTPResponse(for: request, statusCode: 503), Data(#"{"error": {"type": "product_unavailable"}}"#.utf8))
            }
            XCTAssertEqual(request.url?.absoluteString, "https://cloud.example.test/v1/models")

            let payload = """
            {
              "object": "list",
              "data": [
                {
                  "id": "anthropic/claude-sonnet-5-5",
                  "name": "Claude Sonnet 5.5",
                  "contextWindow": 1000000,
                  "capabilities": ["streaming", "tools", "vision", "reasoning", "fast"],
                  "listPrice": { "input": 2, "output": 10, "cacheRead": 0.1, "cacheWrite": 2.5 }
                },
                {
                  "id": "openai/gpt-6.3-astra",
                  "name": "GPT-6.3 Astra",
                  "contextWindow": 1050000,
                  "capabilities": ["streaming", "tools", "vision", "reasoning", "audio", "fast", "ultrafast"]
                },
                {
                  "id": "deepseek/deepseek-v4.1-flash",
                  "name": "DeepSeek V4.1 Flash",
                  "contextWindow": 131072,
                  "capabilities": ["streaming", "tools", "reasoning"]
                },
                {
                  "id": "stencil/whiskers-1.0.0",
                  "name": "Whiskers",
                  "contextWindow": 65536,
                  "capabilities": ["text"]
                },
                {
                  "id": "jev-latest",
                  "name": "Jev Latest",
                  "contextWindow": 32000,
                  "capabilities": ["streaming"]
                },
                {
                  "id": "openai/gpt-6-luna",
                  "name": "GPT-6 Luna",
                  "contextWindow": 1050000,
                  "capabilities": ["streaming", "tools", "vision", "reasoning"],
                  "available": false
                }
              ]
            }
            """
            return (ompHTTPResponse(for: request, statusCode: 200), Data(payload.utf8))
        }

        let adapter = OMPPassAdapter(providerConfig: config, apiKey: "sk-omp-test", networkManager: networkManager)
        let models = try await adapter.fetchAvailableModels()

        XCTAssertEqual(models.map(\.id), [
            "anthropic/claude-sonnet-5-5",
            "openai/gpt-6.3-astra",
            "deepseek/deepseek-v4.1-flash",
            // Cloud serves these without listing them.
            "xai/grok-imagine-image-2.0",
            "xai/grok-imagine-image",
        ])

        let sonnet = try XCTUnwrap(models.first(where: { $0.id == "anthropic/claude-sonnet-5-5" }))
        XCTAssertEqual(sonnet.catalogMetadata?.supportedServiceTiers, [.priority])
        XCTAssertTrue(sonnet.capabilities.contains(.promptCaching))

        let astra = try XCTUnwrap(models.first(where: { $0.id == "openai/gpt-6.3-astra" }))
        XCTAssertTrue(astra.capabilities.contains(.audio))
        XCTAssertTrue(astra.capabilities.contains(.vision))
        XCTAssertEqual(astra.catalogMetadata?.supportedServiceTiers, [.priority, .ultrafast])

        let deepseek = try XCTUnwrap(models.first(where: { $0.id == "deepseek/deepseek-v4.1-flash" }))
        XCTAssertEqual(deepseek.contextWindow, 131_072)
        // Bundled output budget (384,000) clamps to the 131,072 window Cloud reported.
        XCTAssertEqual(deepseek.maxOutputTokens, 131_072)
        XCTAssertFalse(deepseek.capabilities.contains(.vision))
        XCTAssertNil(deepseek.catalogMetadata)
    }

    func testAnthropicRouteUsesBearerAuthAdaptiveThinkingAndPreservesVendorPrefix() async throws {
        var config = DefaultProviderSeeds.ompPass
        config.baseURL = "https://cloud.stencil.so"
        let adapter = OMPPassAdapter(providerConfig: config, apiKey: "sk-omp-test")

        let scope = NetworkDebugLogContext(conversationID: "conv-omp-claude")
        let request = try await NetworkDebugLogScope.$current.withValue(scope) {
            try await adapter.buildRequest(
                messages: [Message(role: .user, content: [.text("Explain Pi")])],
                modelID: "anthropic/claude-fable-5-2",
                controls: GenerationControls(
                    temperature: 0.7,
                    reasoning: ReasoningControls(enabled: true, effort: .xhigh),
                    openAIServiceTier: .priority,
                    anthropicSpeed: .fast,
                    providerSpecific: [
                        "speed": AnyCodable("fast"),
                        "service_tier": AnyCodable("priority"),
                    ]
                ),
                tools: [],
                streaming: true
            )
        }

        XCTAssertEqual(request.url?.absoluteString, "https://cloud.stencil.so/v1/messages")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sk-omp-test")
        XCTAssertNil(request.value(forHTTPHeaderField: "x-api-key"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "anthropic-version"), "2023-06-01")
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-Session-ID"), "conv-omp-claude")
        XCTAssertTrue(request.value(forHTTPHeaderField: "X-Stencil-Client")?.hasPrefix("Jin/") == true)
        // Undiscovered seeded model does not advertise speed tiers -> no x-stencil-speed header.
        XCTAssertNil(request.value(forHTTPHeaderField: "x-stencil-speed"))
        XCTAssertFalse((request.value(forHTTPHeaderField: "anthropic-beta") ?? "").contains("fast-mode-"))

        let body = try ompJSONObject(from: request)
        XCTAssertEqual(body["model"] as? String, "anthropic/claude-fable-5-2")
        XCTAssertEqual(body["max_tokens"] as? Int, 128_000)
        XCTAssertNil(body["temperature"])
        XCTAssertNil(body["speed"])
        XCTAssertNil(body["service_tier"])

        let thinking = try XCTUnwrap(body["thinking"] as? [String: Any])
        XCTAssertEqual(thinking["type"] as? String, "adaptive")
        XCTAssertEqual(thinking["display"] as? String, "summarized")
        XCTAssertNotNil(thinking["block_binding"])
        XCTAssertTrue((request.value(forHTTPHeaderField: "anthropic-beta") ?? "").contains("thinking-binding-controls-"))

        let outputConfig = try XCTUnwrap(body["output_config"] as? [String: Any])
        XCTAssertEqual(outputConfig["effort"] as? String, "xhigh")
    }

    func testOpenAIResponsesRouteSerializesAudioInputAndSuppressesSamplingAndBodyServiceTier() async throws {
        var config = DefaultProviderSeeds.ompPass
        if let index = config.models.firstIndex(where: { $0.id == "openai/gpt-6.3-astra" }) {
            config.models[index].catalogMetadata = ModelCatalogMetadata(
                supportedServiceTiers: [.priority, .ultrafast]
            )
        }
        let adapter = OMPPassAdapter(providerConfig: config, apiKey: "sk-omp-test")
        let audioBytes = Data([0x52, 0x49, 0x46, 0x46])

        let scope = NetworkDebugLogContext(conversationID: "conv-omp-astra")
        let request = try await NetworkDebugLogScope.$current.withValue(scope) {
            try await adapter.buildRequest(
                messages: [
                    Message(role: .user, content: [
                        .text("Transcribe this clip"),
                        .audio(AudioContent(mimeType: "audio/wav", data: audioBytes)),
                    ])
                ],
                modelID: "openai/gpt-6.3-astra",
                controls: GenerationControls(
                    temperature: 0.4,
                    topP: 0.9,
                    reasoning: ReasoningControls(enabled: true, effort: .max),
                    openAIServiceTier: .ultrafast,
                    providerSpecific: [
                        "service_tier": AnyCodable("priority"),
                        "speed": AnyCodable("fast"),
                    ]
                ),
                tools: [],
                streaming: true
            )
        }

        XCTAssertEqual(request.url?.absoluteString, "https://cloud.stencil.so/v1/responses")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sk-omp-test")
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-Session-ID"), "conv-omp-astra")
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-stencil-speed"), "ultrafast")
        XCTAssertTrue(request.value(forHTTPHeaderField: "X-Stencil-Client")?.hasPrefix("Jin/") == true)

        let body = try ompJSONObject(from: request)
        XCTAssertEqual(body["model"] as? String, "openai/gpt-6.3-astra")
        XCTAssertNil(body["temperature"])
        XCTAssertNil(body["top_p"])
        XCTAssertNil(body["service_tier"])
        XCTAssertNil(body["speed"])
        XCTAssertNil(body["prompt_cache_key"])

        let reasoning = try XCTUnwrap(body["reasoning"] as? [String: Any])
        XCTAssertEqual(reasoning["effort"] as? String, "max")
        XCTAssertNil(reasoning["summary"])

        let input = try XCTUnwrap(body["input"] as? [[String: Any]])
        let content = try XCTUnwrap(input.first?["content"] as? [[String: Any]])
        let audioPart = try XCTUnwrap(content.first(where: { ($0["type"] as? String) == "input_audio" }))
        XCTAssertEqual(
            audioPart["audio_url"] as? String,
            "data:audio/wav;base64,\(audioBytes.base64EncodedString())"
        )
    }

    func testChatCompletionsRouteSendsTopLevelReasoningEffortFastSpeedHeaderAndStreamsReply() async throws {
        let (configuration, protocolType) = ompMakeMockedSessionConfiguration()
        let networkManager = NetworkManager(configuration: configuration)

        var config = DefaultProviderSeeds.ompPass
        config.baseURL = "https://pass.example.test"
        if let index = config.models.firstIndex(where: { $0.id == "deepseek/deepseek-v4.1-flash" }) {
            config.models[index].catalogMetadata = ModelCatalogMetadata(supportedServiceTiers: [.priority])
        }

        protocolType.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://pass.example.test/v1/chat/completions")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sk-omp-test")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Session-ID"), "conv-omp-deepseek")
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-stencil-speed"), "fast")
            XCTAssertTrue(request.value(forHTTPHeaderField: "X-Stencil-Client")?.hasPrefix("Jin/") == true)

            let body = try ompJSONObject(from: request)
            XCTAssertEqual(body["model"] as? String, "deepseek/deepseek-v4.1-flash")
            // Legacy disabled reasoning clamps to the lowest legal rung (`low`) on always-on models.
            XCTAssertEqual(body["reasoning_effort"] as? String, "low")
            XCTAssertNil(body["reasoning"])
            XCTAssertNil(body["service_tier"])
            XCTAssertNil(body["speed"])

            let responsePayload: [String: Any] = [
                "id": "chatcmpl_omp_1",
                "choices": [
                    [
                        "index": 0,
                        "message": [
                            "role": "assistant",
                            "reasoning_content": "Checking pass wire contract.",
                            "content": "Ready on omp pass."
                        ],
                        "finish_reason": "stop"
                    ]
                ],
                "usage": [
                    "prompt_tokens": 12,
                    "completion_tokens": 8,
                    "total_tokens": 20
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: responsePayload)
            return (ompHTTPResponse(for: request, statusCode: 200), data)
        }

        let adapter = OMPPassAdapter(providerConfig: config, apiKey: "sk-omp-test", networkManager: networkManager)
        let scope = NetworkDebugLogContext(conversationID: "conv-omp-deepseek")

        var collectedText = ""
        var collectedThinking = ""
        let stream = try await NetworkDebugLogScope.$current.withValue(scope) {
            try await adapter.sendMessage(
                messages: [Message(role: .user, content: [.text("Hello")])],
                modelID: "deepseek/deepseek-v4.1-flash",
                controls: GenerationControls(
                    reasoning: ReasoningControls(enabled: false, effort: ReasoningEffort.none),
                    openAIServiceTier: .priority,
                    providerSpecific: [
                        "reasoning": AnyCodable(["effort": "max"]),
                        "service_tier": AnyCodable("priority"),
                        "speed": AnyCodable("fast"),
                    ]
                ),
                tools: [],
                streaming: false
            )
        }

        for try await event in stream {
            switch event {
            case .contentDelta(.text(let text)):
                collectedText += text
            case .thinkingDelta(.thinking(let textDelta, _)):
                collectedThinking += textDelta
            default:
                break
            }
        }

        XCTAssertEqual(collectedThinking, "Checking pass wire contract.")
        XCTAssertEqual(collectedText, "Ready on omp pass.")
    }
}

// MARK: - Local Mock URLProtocol Helpers

private final class OMPPassMockURLProtocol: URLProtocol {
    nonisolated(unsafe) static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = OMPPassMockURLProtocol.requestHandler else {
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

private func ompMakeMockedSessionConfiguration() -> (URLSessionConfiguration, OMPPassMockURLProtocol.Type) {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [OMPPassMockURLProtocol.self]
    OMPPassMockURLProtocol.requestHandler = nil
    return (config, OMPPassMockURLProtocol.self)
}

private func ompHTTPResponse(for request: URLRequest, statusCode: Int) -> HTTPURLResponse {
    HTTPURLResponse(url: request.url!, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
}

private func ompRequestBodyData(_ request: URLRequest) -> Data? {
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
        if read < 0 { return nil }
        if read == 0 { break }
        data.append(buffer, count: read)
    }
    return data
}

private func ompJSONObject(
    from request: URLRequest,
    file: StaticString = #filePath,
    line: UInt = #line
) throws -> [String: Any] {
    let data = try XCTUnwrap(ompRequestBodyData(request), file: file, line: line)
    return try XCTUnwrap(
        try JSONSerialization.jsonObject(with: data) as? [String: Any],
        file: file,
        line: line
    )
}
