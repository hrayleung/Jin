import Foundation

enum TextToSpeechSettingsRemoteClient {
    case openAI(OpenAIAudioClient)
    case openRouter(OpenRouterAudioClient)
    case ompPass(OMPPassMediaClient)
    case groq(GroqAudioClient)
    case mistral(MistralTTSClient)
    case miMo(MiMoAudioClient)

    func validateAPIKey(timeoutSeconds: TimeInterval = 30) async throws {
        switch self {
        case .openAI(let client):
            try await client.validateAPIKey(timeoutSeconds: timeoutSeconds)
        case .openRouter(let client):
            try await client.validateAPIKey(timeoutSeconds: timeoutSeconds)
        case .ompPass(let client):
            try await client.validateAccess(to: .speech)
        case .groq(let client):
            try await client.validateAPIKey(timeoutSeconds: timeoutSeconds)
        case .mistral(let client):
            try await client.validateAPIKey(timeoutSeconds: timeoutSeconds)
        case .miMo(let client):
            try await client.validateAPIKey(timeoutSeconds: timeoutSeconds)
        }
    }

    func listModels(timeoutSeconds: TimeInterval = 30) async throws -> [SpeechProviderModelChoice] {
        switch self {
        case .openAI(let client):
            return try await client.listModels(timeoutSeconds: timeoutSeconds)
        case .openRouter(let client):
            return try await client.listSpeechModels(timeoutSeconds: timeoutSeconds)
        case .ompPass(let client):
            return try await client.speechModelChoices(.speech)
        case .groq(let client):
            return try await client.listModels(timeoutSeconds: timeoutSeconds)
        case .mistral(let client):
            return try await client.listModels(timeoutSeconds: timeoutSeconds)
        case .miMo(let client):
            return try await client.listModels(timeoutSeconds: timeoutSeconds)
        }
    }
}
