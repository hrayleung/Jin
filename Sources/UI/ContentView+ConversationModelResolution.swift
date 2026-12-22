import Foundation

// MARK: - Model Resolution

extension ContentView {
    func modelsForProvider(_ providerID: String) -> [ModelInfo] {
        guard let provider = providers.first(where: { $0.id == providerID }) else {
            return []
        }
        return provider.selectableModels
    }

    func defaultModelID(for providerID: String) -> String {
        if let provider = providers.first(where: { $0.id == providerID }),
           ProviderType(rawValue: provider.typeRaw) == .claudeManagedAgents {
            return provider.selectableModels.first?.id
                ?? ClaudeManagedAgentRuntime.syntheticThreadModelID(
                    providerID: providerID,
                    agentID: provider.claudeManagedDefaultAgentID,
                    environmentID: provider.claudeManagedDefaultEnvironmentID
                )
        }

        let models = modelsForProvider(providerID)
        guard !models.isEmpty else {
            return Self.absoluteFallbackModelID(for: providerID)
        }

        if providerID == "openai", let gpt52 = models.first(where: { $0.id == "gpt-5.2" }) {
            return gpt52.id
        }
        if providerID == "vercel-ai-gateway", let gpt52 = models.first(where: { $0.id == "openai/gpt-5.2" }) {
            return gpt52.id
        }
        if providerID == "vercel-ai-gateway", let gpt5 = models.first(where: { $0.id == "openai/gpt-5" }) {
            return gpt5.id
        }
        if providerID == "anthropic", let opus5 = models.first(where: { $0.id == "claude-opus-5" }) {
            return opus5.id
        }
        if providerID == "anthropic", let opus48 = models.first(where: { $0.id == "claude-opus-4-8" }) {
            return opus48.id
        }
        if providerID == "anthropic", let opus47 = models.first(where: { $0.id == "claude-opus-4-7" }) {
            return opus47.id
        }
        if providerID == "anthropic", let opus46 = models.first(where: { $0.id == "claude-opus-4-6" }) {
            return opus46.id
        }
        if providerID == "anthropic", let sonnet5 = models.first(where: { $0.id == "claude-sonnet-5" }) {
            return sonnet5.id
        }
        if providerID == "anthropic", let sonnet46 = models.first(where: { $0.id == "claude-sonnet-4-6" }) {
            return sonnet46.id
        }
        if providerID == "anthropic", let sonnet45 = models.first(where: { $0.id == "claude-sonnet-4-5-20250929" }) {
            return sonnet45.id
        }
        if providerID == "xai", let grok47 = models.first(where: { $0.id == "grok-4.7" }) {
            return grok47.id
        }
        if providerID == "xai", let grok46 = models.first(where: { $0.id == "grok-4.6" }) {
            return grok46.id
        }
        if providerID == "xai", let grok45 = models.first(where: { $0.id == "grok-4.5" }) {
            return grok45.id
        }
        if providerID == "xai", let grok43 = models.first(where: { $0.id == "grok-4.3" }) {
            return grok43.id
        }
        if providerID == "xai", let grok420 = models.first(where: { $0.id == "grok-4.20" }) {
            return grok420.id
        }
        if providerID == "xai", let grokBuild = models.first(where: { $0.id == "grok-build-0.1" }) {
            return grokBuild.id
        }
        if providerID == "deepseek", let deepseekFlash = models.first(where: { $0.id == "deepseek-flash" }) {
            return deepseekFlash.id
        }
        if providerID == "deepseek", let deepseekV4Pro = models.first(where: { $0.id == "deepseek-v4-pro" }) {
            return deepseekV4Pro.id
        }
        if providerID == "deepseek", let deepseekV4Flash = models.first(where: { $0.id == "deepseek-v4-flash" }) {
            return deepseekV4Flash.id
        }
        if providerID == "deepseek", let deepseekChat = models.first(where: { $0.id == "deepseek-chat" }) {
            return deepseekChat.id
        }
        if providerID == "zhipu-coding-plan", let glm53max = models.first(where: { $0.id.lowercased() == "glm-5.3[1m]" }) {
            return glm53max.id
        }
        if providerID == "zhipu-coding-plan", let glm53 = models.first(where: { $0.id.lowercased() == "glm-5.3" }) {
            return glm53.id
        }
        if providerID == "zhipu-coding-plan", let glm52max = models.first(where: { $0.id.lowercased() == "glm-5.2[1m]" }) {
            return glm52max.id
        }
        if providerID == "zhipu-coding-plan", let glm52 = models.first(where: { $0.id.lowercased() == "glm-5.2" }) {
            return glm52.id
        }
        if providerID == "zhipu-coding-plan", let glm5 = models.first(where: { $0.id.lowercased() == "glm-5" }) {
            return glm5.id
        }
        if providerID == "zhipu-coding-plan", let glm47 = models.first(where: { $0.id.lowercased() == "glm-4.7" }) {
            return glm47.id
        }
        if providerID == "minimax" || providerID == "minimax-coding-plan",
           let m3 = models.first(where: { $0.id == "MiniMax-M3" }) {
            return m3.id
        }
        if providerID == "minimax" || providerID == "minimax-coding-plan",
           let m27 = models.first(where: { $0.id == "MiniMax-M2.7" }) {
            return m27.id
        }
        if providerID == "minimax" || providerID == "minimax-coding-plan",
           let m25 = models.first(where: { $0.id == "MiniMax-M2.5" }) {
            return m25.id
        }
        if providerID == "kimi-for-coding", let k32Flash = models.first(where: { $0.id == "k3.2-flash" }) {
            return k32Flash.id
        }
        if providerID == "kimi-for-coding", let k3 = models.first(where: { $0.id == "k3" }) {
            return k3.id
        }
        if providerID == "kimi-for-coding", let kimiForCoding = models.first(where: { $0.id == "kimi-for-coding" }) {
            return kimiForCoding.id
        }
        if providerID == "deepinfra", let kimiK3 = models.first(where: { $0.id == "moonshotai/Kimi-K3" }) {
            return kimiK3.id
        }
        if providerID == "deepinfra", let glm52 = models.first(where: { $0.id == "zai-org/GLM-5.2" }) {
            return glm52.id
        }
        if providerID == "deepinfra", let glm51 = models.first(where: { $0.id == "zai-org/GLM-5.1" }) {
            return glm51.id
        }
        if providerID == "deepinfra", let qwen36 = models.first(where: { $0.id == "Qwen/Qwen3.6-35B-A3B" }) {
            return qwen36.id
        }
        if providerID == "deepinfra", let glm5 = models.first(where: { $0.id == "zai-org/GLM-5" }) {
            return glm5.id
        }
        if providerID == "deepinfra", let qwen397 = models.first(where: { $0.id == "Qwen/Qwen3.5-397B-A17B" }) {
            return qwen397.id
        }
        if providerID == "fireworks",
           let preferredFireworksModelID = ChatModelSelectionSupport.preferredFireworksModelID(in: models) {
            return preferredFireworksModelID
        }
        if providerID == "baseten", let kimiK3 = models.first(where: { $0.id == "moonshotai/Kimi-K3" }) {
            return kimiK3.id
        }
        if providerID == "modal", let kimiK3 = models.first(where: { $0.id == "moonshotai/Kimi-K3" }) {
            return kimiK3.id
        }
        if providerID == "modal", let inkling = models.first(where: { $0.id == "thinkingmachines/Inkling-NVFP4" }) {
            return inkling.id
        }
        if providerID == "together", let kimiK3 = models.first(where: { $0.id == "moonshotai/Kimi-K3" }) {
            return kimiK3.id
        }
        if providerID == "together", let kimiK2p5 = models.first(where: { $0.id == "moonshotai/Kimi-K2.5" }) {
            return kimiK2p5.id
        }
        if providerID == "together", let glm52 = models.first(where: { $0.id == "zai-org/GLM-5.2" }) {
            return glm52.id
        }
        if providerID == "together", let glm5 = models.first(where: { $0.id == "zai-org/GLM-5" }) {
            return glm5.id
        }
        if providerID == "cerebras",
           let qwen235 = models.first(where: { $0.id == "qwen-3-235b-a22b-instruct-2507" }) {
            return qwen235.id
        }
        if providerID == "cerebras", let glm47 = models.first(where: { $0.id == "zai-glm-4.7" }) {
            return glm47.id
        }
        if providerID == "sambanova", let miniMax = models.first(where: { $0.id == "MiniMax-M2.5" }) {
            return miniMax.id
        }
        if providerID == "sambanova", let deepSeekV31 = models.first(where: { $0.id == "DeepSeek-V3.1" }) {
            return deepSeekV31.id
        }
        if providerID == "databricks", let sonnet46 = models.first(where: { $0.id == "databricks-claude-sonnet-4-6" }) {
            return sonnet46.id
        }
        if providerID == "databricks", let opus5 = models.first(where: { $0.id == "databricks-claude-opus-5" }) {
            return opus5.id
        }
        if providerID == "databricks", let opus48 = models.first(where: { $0.id == "databricks-claude-opus-4-8" }) {
            return opus48.id
        }
        if providerID == "vertexai", let gemini3Pro = models.first(where: { $0.id == "gemini-3-pro-preview" }) {
            return gemini3Pro.id
        }
        if let first = models.first?.id {
            return first
        }

        return Self.absoluteFallbackModelID(for: providerID)
    }

    /// Absolute per-provider fallback model IDs, used when a provider exposes no
    /// selectable models (and as the defensive tail when the preference ladder
    /// and `models.first` both miss). Single source of truth so the two fallback
    /// paths cannot drift apart.
    private static func absoluteFallbackModelID(for providerID: String) -> String {
        absoluteFallbackModelIDs[providerID] ?? "gpt-5.2"
    }

    /// Keyed by seed provider ID; `ProviderRegistrationCompletenessTests` checks every value is a
    /// catalog model of that provider.
    static let absoluteFallbackModelIDs: [String: String] = [
        "anthropic": "claude-opus-5",
        "xai": "grok-4.7",
        "deepseek": "deepseek-flash",
        "zhipu-coding-plan": "glm-5.3[1m]",
        "kimi-for-coding": "k3.2-flash",
        "minimax": "MiniMax-M2.7",
        "minimax-coding-plan": "MiniMax-M2.7",
        "deepinfra": "moonshotai/Kimi-K3",
        "fireworks": "accounts/fireworks/models/kimi-k3",
        "together": "moonshotai/Kimi-K3",
        "baseten": "moonshotai/Kimi-K3",
        "modal": "moonshotai/Kimi-K3",
        "opencode-go": "glm-5.3",
        "router": "claude-opus-5",
        "cerebras": "qwen-3-235b-a22b-instruct-2507",
        "sambanova": "MiniMax-M2.5",
        "databricks": "databricks-claude-sonnet-4-6",
        "vercel-ai-gateway": "openai/gpt-5.2",
        "vertexai": "gemini-3-pro-preview",
        "subq": "subq-savant-1.4",
        "meta": "muse-spark-1.2",
    ]
}
