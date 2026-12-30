import Foundation

/// omp pass (Stencil Cloud) provider adapter.
///
/// omp pass (`https://pass.omp.sh`, backed by Stencil Cloud at `https://cloud.stencil.so`)
/// serves multiple frontier vendor model families under one subscription and personal
/// `sk-omp-…` API key (`Authorization: Bearer <key>` on every route), routing each
/// `<vendor>/<model>` ID to its vendor's native wire protocol:
/// - `anthropic/*` → Anthropic Messages API (`POST <origin>/v1/messages`)
/// - `openai/*`    → OpenAI Responses API (`POST <origin>/v1/responses`)
/// - `google/*`, `deepseek/*`, and all other chat IDs → OpenAI Chat Completions API
///   (`POST <origin>/v1/chat/completions`)
/// - `xai/grok-imagine-image*` → xAI's image API (`POST <origin>/v1/images/*`), see `OMPPassAdapter+GrokImages`
/// - `fal/*`       → media jobs (`POST <origin>/v1/media/jobs`), see `OMPPassAdapter+MediaJobs`
///
/// Every request carries `X-Stencil-Client` and `X-Session-ID` (when scoped to a
/// conversation), omits body `"speed"` and `"service_tier"`, and sends per-turn speed
/// exclusively via `x-stencil-speed: fast | ultrafast` when advertised by `GET /v1/models`.
actor OMPPassAdapter: LLMProviderAdapter {
    let providerConfig: ProviderConfig
    let capabilities: ModelCapability = [
        .streaming, .toolCalling, .vision, .videoInput, .audio, .reasoning, .promptCaching,
        .imageGeneration, .videoGeneration, .audioGeneration, .model3DGeneration
    ]

    let apiKey: String
    let networkManager: NetworkManager
    private let anthropicDelegate: AnthropicAdapter
    private let responsesDelegate: OpenAIAdapter

    static let defaultOrigin = "https://cloud.stencil.so"

    init(providerConfig: ProviderConfig, apiKey: String, networkManager: NetworkManager = NetworkManager()) {
        self.providerConfig = providerConfig
        self.apiKey = apiKey
        self.networkManager = networkManager

        let resolvedV1BaseURL = Self.v1BaseURL(from: providerConfig.baseURL)
        let delegateConfig = ProviderConfig(
            id: providerConfig.id,
            name: providerConfig.name,
            type: .ompPass,
            iconID: providerConfig.iconID,
            authModeHint: providerConfig.authModeHint,
            baseURL: resolvedV1BaseURL,
            models: providerConfig.models,
            isEnabled: providerConfig.isEnabled
        )
        self.anthropicDelegate = AnthropicAdapter(
            providerConfig: delegateConfig,
            apiKey: apiKey,
            networkManager: networkManager
        )
        self.responsesDelegate = OpenAIAdapter(
            providerConfig: delegateConfig,
            apiKey: apiKey,
            networkManager: networkManager
        )
    }

    var v1BaseURL: String {
        Self.v1BaseURL(from: providerConfig.baseURL)
    }

    /// Normalizes a user-configured base URL (`https://cloud.stencil.so`,
    /// `https://cloud.stencil.so/v1`, or a custom deployment URL) to its bare origin.
    static func normalizedOrigin(from rawBaseURL: String?) -> String {
        guard let raw = rawBaseURL?.trimmedNonEmpty else {
            return defaultOrigin
        }

        var trimmed = raw
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        if trimmed.lowercased().hasSuffix("/v1") {
            trimmed = String(trimmed.dropLast(3))
            while trimmed.hasSuffix("/") {
                trimmed.removeLast()
            }
        }
        return trimmed.isEmpty ? defaultOrigin : trimmed
    }

    static func v1BaseURL(from rawBaseURL: String?) -> String {
        "\(normalizedOrigin(from: rawBaseURL))/v1"
    }

    static func usesAnthropicMessagesEndpoint(_ modelID: String) -> Bool {
        modelID.trimmedLowercased.hasPrefix("anthropic/")
    }

    static func usesOpenAIResponsesEndpoint(_ modelID: String) -> Bool {
        modelID.trimmedLowercased.hasPrefix("openai/")
    }

    func buildRequest(
        messages: [Message],
        modelID: String,
        controls: GenerationControls,
        tools: [ToolDefinition],
        streaming: Bool
    ) async throws -> URLRequest {
        if Self.usesAnthropicMessagesEndpoint(modelID) {
            return try await anthropicDelegate.buildRequest(
                messages: messages,
                modelID: modelID,
                controls: controls,
                tools: tools,
                streaming: streaming
            )
        }

        if Self.usesOpenAIResponsesEndpoint(modelID) {
            return try await responsesDelegate.buildRequest(
                messages: messages,
                modelID: modelID,
                controls: controls,
                tools: tools,
                streaming: streaming
            )
        }

        return try buildChatCompletionsRequest(
            messages: messages,
            modelID: modelID,
            controls: controls,
            tools: tools,
            streaming: streaming
        )
    }

    func sendMessage(
        messages: [Message],
        modelID: String,
        controls: GenerationControls,
        tools: [ToolDefinition],
        streaming: Bool
    ) async throws -> AsyncThrowingStream<StreamEvent, Error> {
        if OMPPassModelSupport.runsAsMediaJob(modelID) {
            return makeMediaJobStream(messages: messages, modelID: modelID, controls: controls)
        }

        if let grokModelID = OMPPassModelSupport.grokImageModelID(modelID) {
            return try makeGrokImageStream(messages: messages, modelID: modelID, grokModelID: grokModelID, controls: controls)
        }

        if Self.usesAnthropicMessagesEndpoint(modelID) {
            return try await anthropicDelegate.sendMessage(
                messages: messages,
                modelID: modelID,
                controls: controls,
                tools: tools,
                streaming: streaming
            )
        }

        if Self.usesOpenAIResponsesEndpoint(modelID) {
            return try await responsesDelegate.sendMessage(
                messages: messages,
                modelID: modelID,
                controls: controls,
                tools: tools,
                streaming: streaming
            )
        }

        let request = try buildChatCompletionsRequest(
            messages: messages,
            modelID: modelID,
            controls: controls,
            tools: tools,
            streaming: streaming
        )

        return try await sendOpenAICompatibleMessage(
            request: request,
            streaming: streaming,
            reasoningField: .reasoningOrReasoningContent,
            networkManager: networkManager
        )
    }
}
