import Foundation

enum OpenAIModelSupport {
    static func isGPT63Astra(_ modelID: String) -> Bool {
        modelID.lowercased() == "gpt-6.3-astra"
    }

    /// These models use the developer role and prompt_cache_options.ttl.
    static func usesModernResponsesFormat(_ modelID: String) -> Bool {
        switch modelID.lowercased() {
        case "gpt-6.2-astra", "gpt-6.2-sol", "gpt-6.3-astra":
            return true
        default:
            return false
        }
    }
}
