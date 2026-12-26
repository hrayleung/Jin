import XCTest
@testable import Jin

/// Builds the request each provider adapter would send, without a network, and checks its
/// reasoning and sampling fields.
class ModelRequestTestCase: XCTestCase {
    enum EffortField {
        /// `reasoning_effort: "high"`
        case flat
        /// `reasoning: {effort: "high"}`
        case nested
    }

    let atMax = ReasoningControls(enabled: true, effort: .max)
    /// What an on/off-only model stores when reasoning is on.
    let on = ReasoningControls(enabled: true)
    let off = ReasoningControls(enabled: false)

    func saved(_ reasoning: ReasoningControls?) -> GenerationControls {
        GenerationControls(temperature: 0.4, maxTokens: 4_096, topP: 0.7, reasoning: reasoning)
    }

    func assertEffort(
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

    func assertToggle(
        _ provider: ProviderType, _ id: String, file: StaticString = #filePath, line: UInt = #line
    ) async throws {
        for (reasoning, expected) in [(on, true), (off, false)] {
            let body = try json(try await request(provider, id, saved(reasoning)))
            let label = "\(provider) \(id), reasoning \(expected ? "on" : "off")"
            XCTAssertEqual(body["reasoning"] as? [String: Bool], ["enabled": expected], label, file: file, line: line)
            XCTAssertNil(body["reasoning_effort"], label, file: file, line: line)
        }
    }

    func assertSampling(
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

    func imageMessage(_ mimeType: String) -> Message {
        Message(role: .user, content: [.text("Look"), .image(ImageContent(mimeType: mimeType, data: Data([1, 2])))])
    }

    func sentImageURL(in body: [String: Any]) throws -> String? {
        let message = try XCTUnwrap((body["messages"] as? [[String: Any]])?.first)
        let parts = message["content"] as? [[String: Any]] ?? []
        return parts.compactMap { ($0["image_url"] as? [String: Any])?["url"] as? String }.first
    }

    func serializedMessages(in body: [String: Any]) throws -> String {
        let messages = try XCTUnwrap(body["messages"])
        return String(decoding: try JSONSerialization.data(withJSONObject: messages), as: UTF8.self)
    }

    func json(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func request(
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
        case .ompPass:
            return try await OMPPassAdapter(providerConfig: config, apiKey: key)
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
