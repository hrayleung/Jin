import Foundation

/// Streaming reasoning delta (provider-specific details are optional)
enum ThinkingDelta: Sendable {
    case thinking(textDelta: String, signature: String?)
    /// Opaque / encrypted reasoning payload. Optional `id` is used by Meta Responses
    /// (`rs_…` item id) when replaying `encrypted_content` on later turns.
    case redacted(data: String, id: String?)
}

/// Stream event from LLM provider (normalized)
enum StreamEvent: Sendable {
    case messageStart(id: String)
    case contentDelta(ContentPart) // Incremental text/image
    case thinkingDelta(ThinkingDelta) // Reasoning output
    case toolCallStart(ToolCall)
    case toolCallDelta(id: String, argumentsDelta: String)
    case toolCallEnd(ToolCall)
    case searchActivity(SearchActivity)
    case codeExecutionActivity(CodeExecutionActivity)
    case managedAgentInteractionRequest(ManagedAgentInteractionRequest)
    case claudeManagedSessionState(ClaudeManagedAgentSessionState)
    case claudeManagedCustomToolResults([ClaudeManagedAgentPendingToolResult])
    case messageEnd(usage: Usage?)
    case error(LLMError)
}

/// LLM errors (normalized across providers)
enum LLMError: Error, LocalizedError {
    case authenticationFailed(message: String?)
    case rateLimitExceeded(retryAfter: TimeInterval?, providerMessage: String?, fastModeExhausted: Bool)
    case invalidRequest(message: String)
    case contentFiltered // Safety/moderation
    case networkError(underlying: Error)
    case providerError(code: String, message: String)
    case decodingError(message: String)

    var errorDescription: String? {
        switch self {
        case .authenticationFailed(let message):
            guard let trimmed = message?.trimmedNonEmpty else {
                return "Authentication failed. Please check your API key."
            }
            return "Authentication failed. Please check your API key.\n\n\(trimmed)"
        case .rateLimitExceeded(let retryAfter, let providerMessage, let fastModeExhausted):
            var lines: [String] = []
            if let trimmed = providerMessage?.trimmedNonEmpty {
                lines.append(trimmed)
            } else if let retryAfter {
                lines.append("Rate limit exceeded. Retry after \(Int(retryAfter)) seconds.")
            } else {
                lines.append("Rate limit exceeded.")
            }
            if fastModeExhausted {
                lines.append("Fast mode capacity reached. Wait for the reset or turn off Fast mode in the composer to use standard speed.")
            }
            return lines.joined(separator: "\n\n")
        case .invalidRequest(let message):
            return "Invalid request: \(message)"
        case .contentFiltered:
            return "Content was filtered by the provider's safety system."
        case .networkError(let underlying):
            return "Network error: \(underlying.localizedDescription)"
        case .providerError(let code, let message):
            return "Provider error (\(code)): \(message)"
        case .decodingError(let message):
            return "Failed to decode response: \(message)"
        }
    }
}

/// Provider adapter protocol
protocol LLMProviderAdapter: Actor {
    var providerConfig: ProviderConfig { get }
    var capabilities: ModelCapability { get }

    /// Send message and receive streaming events
    func sendMessage(
        messages: [Message],
        modelID: String,
        controls: GenerationControls,
        tools: [ToolDefinition],
        streaming: Bool
    ) async throws -> AsyncThrowingStream<StreamEvent, Error>

    /// Validate API key
    func validateAPIKey(_ key: String) async throws -> Bool

    /// Fetch available models (if supported by provider)
    func fetchAvailableModels() async throws -> [ModelInfo]

    /// The models to replace the provider's list with in the background. Differs from `fetchAvailableModels()` where
    /// the user picks from more models than belong in the list.
    func fetchModelsForRefresh() async throws -> [ModelInfo]

    /// Translate tools to provider-specific format
    func translateTools(_ tools: [ToolDefinition]) -> Any
}

// MARK: - Default Implementations

extension LLMProviderAdapter {
    func fetchModelsForRefresh() async throws -> [ModelInfo] {
        try await fetchAvailableModels()
    }

    /// Default: OpenAI-compatible tool format. Override for providers with custom formats.
    func translateTools(_ tools: [ToolDefinition]) -> Any {
        tools.map(translateToolToOpenAIFormat)
    }
}
