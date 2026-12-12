import XCTest
@testable import Jin

final class December12ModelSupportTests: XCTestCase {
    private func config(_ type: ProviderType) -> ProviderConfig {
        ProviderConfig(id: type.rawValue, name: type.displayName, type: type, baseURL: type.defaultBaseURL)
    }

    private func json(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testAstraCatalogAndRestoredSettings() throws {
        let routes: [(ProviderType, String, ModelRequestShape)] = [
            (.openai, "gpt-6.3-astra", .openAIResponses),
            (.openaiWebSocket, "gpt-6.3-astra", .openAIResponses),
            (.router, "gpt-6.3-astra", .openAIResponses),
            (.openrouter, "openai/gpt-6.3-astra", .openAICompatible),
            (.openrouter, "~openai/gpt-astra-latest", .openAICompatible),
            (.vercelAIGateway, "openai/gpt-6.3-astra", .openAIResponses),
            (.vercelAIGateway, "openai/gpt-6.3-astra-fast", .openAIResponses),
            (.cloudflareAIGateway, "openai/gpt-6.3-astra", .openAICompatible),
        ]
        for (provider, id, shape) in routes {
            let label = "\(provider) \(id)"
            let stale = ModelInfo(id: id, name: id, contextWindow: 128_000)
            let model = ModelSettingsResolver.resolve(model: stale, providerType: provider)
            XCTAssertTrue(JinModelSupport.isFullySupported(providerType: provider, modelID: id), label)
            XCTAssertEqual(model.requestShape, shape, label)
            XCTAssertEqual(model.contextWindow, 1_050_000, label)
            XCTAssertEqual(model.maxOutputTokens, 128_000, label)
            XCTAssertTrue(model.capabilities.isSuperset(of: [.vision, .toolCalling, .streaming, .reasoning]), label)
            XCTAssertEqual(model.reasoningConfig?.supportedEfforts, [.low, .medium, .high, .xhigh, .max], label)
            XCTAssertFalse(model.reasoningCanDisable, label)
            XCTAssertFalse(ModelCapabilityRegistry.supportsOpenAIStyleProMode(for: provider, modelID: id), label)
            XCTAssertFalse(OpenAIServiceTier.supportsUltrafast(modelID: id, providerType: provider), label)
            XCTAssertFalse(JinModelSupport.isFullySupported(providerType: provider, modelID: id + "-custom"), label)
        }
        XCTAssertFalse(JinModelSupport.isFullySupported(providerType: .openrouter, modelID: "openai/gpt-6.3-astra:batch"))
        XCTAssertTrue(ModelCatalog.seededModels(for: .openai).contains { $0.id == "gpt-6.3-astra" })
    }

    func testNativeAstraUsesResponsesAudioAndFastMode() async throws {
        let id = "gpt-6.3-astra"
        let http = OpenAIAdapter(providerConfig: config(.openai), apiKey: "test-key")
        let socket = OpenAIWebSocketAdapter(providerConfig: config(.openaiWebSocket), apiKey: "test-key")
        let messages = [
            Message(role: .system, content: [.text("Transcribe.")]),
            Message(role: .user, content: [.audio(.init(mimeType: "audio/mp3", data: Data([1, 2, 3])))]),
        ]
        let controls = GenerationControls(
            temperature: 0.2, topP: 0.5, reasoning: .init(enabled: true, effort: .max, mode: .pro),
            textVerbosity: .high, webSearch: .init(enabled: true), openAIServiceTier: .fast,
            contextCache: .init(mode: .implicit, ttl: .customSeconds(43_200), cacheKey: "prefix"),
            codeExecution: .init(enabled: true), providerSpecific: ["prompt_cache_retention": AnyCodable("24h")]
        )
        let chatHTTP = await http.shouldRouteToChatCompletionsForAudio(messages: messages, modelID: id)
        let chatSocket = await socket.shouldRouteToChatCompletionsForAudio(messages: messages, modelID: id)
        XCTAssertFalse(chatHTTP)
        XCTAssertFalse(chatSocket)
        let request = try await http.buildRequest(messages: messages, modelID: id, controls: controls, tools: [], streaming: true)
        let payload = try await socket.buildResponsePayload(
            messages: messages, modelID: id, controls: controls, tools: [], previousResponseID: nil
        )
        for body in [try json(request), payload] {
            let items = try XCTUnwrap(body["input"] as? [[String: Any]])
            XCTAssertEqual(items.first?["role"] as? String, "developer")
            let content = try XCTUnwrap(items.last?["content"] as? [[String: String]])
            XCTAssertEqual(content.first, ["type": "input_audio", "audio_url": "data:audio/mpeg;base64,AQID"])
            XCTAssertEqual(body["service_tier"] as? String, "fast")
            XCTAssertEqual(body["reasoning"] as? [String: String], ["effort": "max"])
            XCTAssertEqual((body["prompt_cache_options"] as? [String: String])?["ttl"], "12h")
            XCTAssertEqual((body["text"] as? [String: String])?["verbosity"], "high")
            XCTAssertNil(body["prompt_cache_retention"])
            XCTAssertNil(body["temperature"])
            XCTAssertNil(body["top_p"])
            let tools = try XCTUnwrap(body["tools"] as? [[String: Any]])
            XCTAssertEqual(tools.compactMap { $0["type"] as? String }, ["web_search", "code_interpreter"])
        }
        XCTAssertEqual(OpenAIServiceTier.available(for: id, providerType: .openai), [.defaultTier, .fast])
        XCTAssertEqual(OpenAIServiceTier.selected(in: .init(openAIServiceTier: .priority), modelID: id, providerType: .openai), .fast)
        XCTAssertNil(OpenAIServiceTier.selected(in: .init(openAIServiceTier: .ultrafast), modelID: id, providerType: .openai))
    }

    func testAstraGatewayWireFormats() async throws {
        let id = "openai/gpt-6.3-astra"
        let controls = GenerationControls(
            temperature: 0.2, maxTokens: 128, topP: 0.8, reasoning: .init(enabled: true, effort: .max, mode: .pro),
            openAIServiceTier: .ultrafast
        )
        let cloudflare = OpenAICompatibleAdapter(providerConfig: config(.cloudflareAIGateway), apiKey: "test-key")
        let request = try await cloudflare.buildRequest(messages: [], modelID: id, controls: controls, tools: [], streaming: false)
        let body = try json(request)
        XCTAssertEqual(body["reasoning_effort"] as? String, "max")
        XCTAssertEqual(body["max_completion_tokens"] as? Int, 128)
        XCTAssertNil(body["reasoning"])
        XCTAssertNil(body["max_tokens"])
        XCTAssertNil(body["temperature"])
        XCTAssertNil(body["top_p"])

        let router = OpenRouterAdapter(providerConfig: config(.openrouter), apiKey: "test-key")
        for slug in [id, "~openai/gpt-astra-latest"] {
            let chat = try await router.buildRequest(messages: [], modelID: slug, controls: controls, tools: [], streaming: true)
            let chatBody = try json(chat)
            XCTAssertEqual(chatBody["reasoning"] as? [String: String], ["effort": "max"])
            XCTAssertNil(chatBody["temperature"])
            XCTAssertNil(chatBody["top_p"])
        }
        for (provider, slug) in [(ProviderType.vercelAIGateway, id), (.vercelAIGateway, "openai/gpt-6.3-astra-fast"),
                                 (.router, "gpt-6.3-astra")] {
            let adapter = OpenAIAdapter(providerConfig: config(provider), apiKey: "test-key")
            let response = try await adapter.buildRequest(messages: [], modelID: slug, controls: controls, tools: [], streaming: true)
            let payload = try json(response)
            XCTAssertEqual(payload["reasoning"] as? [String: String], ["effort": "max"])
            XCTAssertNil(payload["temperature"])
            XCTAssertNil(payload["top_p"])
            XCTAssertNil(payload["service_tier"])
        }
    }

    func testDeepSeekFastRoutes() async throws {
        let id = "deepseek-v4.1-flash-fast"
        let model = ModelCatalog.modelInfo(for: id, provider: .opencodeGo)
        XCTAssertEqual(model.contextWindow, 1_000_000)
        XCTAssertEqual(model.maxOutputTokens, 384_000)
        XCTAssertEqual(model.reasoningConfig?.supportedEfforts, [.low, .high, .max])
        let go = OpenCodeGoAdapter(providerConfig: config(.opencodeGo), apiKey: "test-key")
        let messages = [Message(role: .user, content: [.image(.init(mimeType: "image/png", data: Data([1, 2])))])]
        let request = try await go.buildOpenAIRequest(
            messages: messages, modelID: id, controls: .init(reasoning: .init(enabled: true, effort: .max)),
            tools: [], streaming: true
        )
        XCTAssertEqual(request.url?.absoluteString, "https://opencode.ai/inference/go/openai/v1/chat/completions")
        let body = try json(request)
        XCTAssertEqual(body["reasoning_effort"] as? String, "max")
        let items = try XCTUnwrap(body["messages"] as? [[String: Any]])
        XCTAssertEqual((items.first?["content"] as? [[String: Any]])?.first?["type"] as? String, "image_url")
        let disabled = try await go.buildOpenAIRequest(
            messages: messages, modelID: id, controls: .init(reasoning: .init(enabled: false)),
            tools: [], streaming: false
        )
        XCTAssertEqual(try json(disabled)["reasoning_effort"] as? String, "none")

        let morph = MorphLLMAdapter(providerConfig: config(.morphllm), apiKey: "test-key")
        let models = try await morph.fetchAvailableModels()
        let fast = try XCTUnwrap(models.first { $0.id == "morph-dsv41flash-1017-fast" })
        XCTAssertTrue(fast.capabilities.isSuperset(of: [.vision, .reasoning, .toolCalling]))
        XCTAssertEqual(fast.contextWindow, 1_048_576)
        XCTAssertEqual(fast.maxOutputTokens, 1_048_576)
    }

    func testOpenRouterVideoModelControls() async throws {
        let adapter = OpenRouterAdapter(providerConfig: config(.openrouter), apiKey: "test-key")
        let flux = "black-forest-labs/flux-3-1-video"
        for id in [flux, "alibaba/happywan", "alibaba/happywan-prime"] {
            let isFlux = id == flux
            XCTAssertTrue(JinModelSupport.isFullySupported(providerType: .openrouter, modelID: id))
            XCTAssertEqual(ModelCatalog.entry(for: id, provider: .openrouter)?.capabilities, [.videoGeneration])
            XCTAssertEqual(OpenRouterVideoModelSupport.supportedDurations(for: id), isFlux ? Array(5...20) : Array(2...45))
            let image = ImageContent(mimeType: "image/png", url: URL(string: "https://example.com/a.png"))
            let request = try await adapter.buildVideoGenerationRequest(
                modelID: id, prompt: "Sunrise", images: [image, image],
                controls: .init(openRouterVideoGeneration: .init(
                    durationSeconds: 20, aspectRatio: .ratio2x1, resolution: .res4K, quality: .high,
                    generateAudio: true, watermark: true, seed: 12
                ))
            )
            let body = try json(request)
            XCTAssertEqual(request.url?.path, "/api/v1/videos")
            XCTAssertEqual(body["generate_audio"] as? Bool, true)
            XCTAssertEqual(body["quality"] as? String, isFlux ? "high" : nil)
            XCTAssertEqual(body["resolution"] as? String, isFlux ? "4K" : nil)
            XCTAssertEqual(body["aspect_ratio"] as? String, isFlux ? "2:1" : nil)
            XCTAssertEqual(body["seed"] as? Int, isFlux ? nil : 12)
            XCTAssertEqual((body[isFlux ? "input_references" : "frame_images"] as? [Any])?.count, 2)
            XCTAssertNil(body["provider"])
        }
    }
}
