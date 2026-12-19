import Foundation

/// Default provider and model seed data used on first launch.
///
/// Extracted from ContentView to keep the view focused on UI concerns.
/// ContentView calls `DefaultProviderSeeds.allProviders()` when bootstrapping
/// a fresh install.
enum DefaultProviderSeeds {

    static func allProviders() -> [ProviderConfig] {
        [
            openAI,
            openAIWebSocket,
            githubCopilot,
            groq,
            openRouter,
            cloudflareAIGateway,
            vercelAIGateway,
            anthropic,
            claudeManagedAgents,
            cohere,
            mistral,
            perplexity,
            deepInfra,
            together,
            baseten,
            runinfra,
            xAI,
            deepSeek,
            zhipuCodingPlan,
            minimax,
            minimaxCodingPlan,
            mimoTokenPlanOpenAI,
            mimoTokenPlanAnthropic,
            kimiForCoding,
            fireworks,
            cerebras,
            sambaNova,
            databricks,
            modal,
            makora,
            morphLLM,
            ompPass,
            opencodeGo,
            router,
            gemini,
            vertexAI,
            zyphra,
            subq,
            meta,
        ]
    }

    // MARK: - Individual Providers

    static var openAI: ProviderConfig {
        ProviderConfig(
            id: "openai",
            name: "OpenAI",
            type: .openai,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .openai),
            baseURL: ProviderType.openai.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .openai)
        )
    }

    static var openAIWebSocket: ProviderConfig {
        ProviderConfig(
            id: "openai-websocket",
            name: "OpenAI (WebSocket)",
            type: .openaiWebSocket,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .openaiWebSocket),
            baseURL: ProviderType.openaiWebSocket.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .openaiWebSocket)
        )
    }

    static var githubCopilot: ProviderConfig {
        ProviderConfig(
            id: "github-copilot",
            name: "GitHub Copilot",
            type: .githubCopilot,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .githubCopilot),
            baseURL: ProviderType.githubCopilot.defaultBaseURL,
            models: []
        )
    }

    static var groq: ProviderConfig {
        ProviderConfig(
            id: "groq",
            name: "Groq",
            type: .groq,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .groq),
            baseURL: ProviderType.groq.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .groq)
        )
    }

    static var openRouter: ProviderConfig {
        ProviderConfig(
            id: "openrouter",
            name: "OpenRouter",
            type: .openrouter,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .openrouter),
            baseURL: ProviderType.openrouter.defaultBaseURL,
            models: []
        )
    }

    static var cloudflareAIGateway: ProviderConfig {
        ProviderConfig(
            id: "cloudflare-ai-gateway",
            name: "Cloudflare AI Gateway",
            type: .cloudflareAIGateway,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .cloudflareAIGateway),
            baseURL: ProviderType.cloudflareAIGateway.defaultBaseURL,
            models: []
        )
    }

    static var vercelAIGateway: ProviderConfig {
        ProviderConfig(
            id: "vercel-ai-gateway",
            name: "Vercel AI Gateway",
            type: .vercelAIGateway,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .vercelAIGateway),
            baseURL: ProviderType.vercelAIGateway.defaultBaseURL,
            models: []
        )
    }

    static var anthropic: ProviderConfig {
        ProviderConfig(
            id: "anthropic",
            name: "Anthropic",
            type: .anthropic,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .anthropic),
            baseURL: ProviderType.anthropic.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .anthropic)
        )
    }

    static var claudeManagedAgents: ProviderConfig {
        var config = ProviderConfig(
            id: "claude-managed-agents",
            name: "Claude Managed Agents",
            type: .claudeManagedAgents,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .claudeManagedAgents),
            baseURL: ProviderType.claudeManagedAgents.defaultBaseURL,
            models: []
        )
        config.normalizeClaudeManagedAgentDefaults()
        return config
    }

    static var cohere: ProviderConfig {
        ProviderConfig(
            id: "cohere",
            name: "Cohere",
            type: .cohere,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .cohere),
            baseURL: ProviderType.cohere.defaultBaseURL,
            models: []
        )
    }

    static var mistral: ProviderConfig {
        ProviderConfig(
            id: "mistral",
            name: "Mistral",
            type: .mistral,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .mistral),
            baseURL: ProviderType.mistral.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .mistral)
        )
    }

    static var perplexity: ProviderConfig {
        ProviderConfig(
            id: "perplexity",
            name: "Perplexity",
            type: .perplexity,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .perplexity),
            baseURL: ProviderType.perplexity.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .perplexity)
        )
    }

    static var deepInfra: ProviderConfig {
        ProviderConfig(
            id: "deepinfra",
            name: "DeepInfra",
            type: .deepinfra,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .deepinfra),
            baseURL: ProviderType.deepinfra.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .deepinfra)
        )
    }

    static var together: ProviderConfig {
        ProviderConfig(
            id: "together",
            name: "Together AI",
            type: .together,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .together),
            baseURL: ProviderType.together.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .together)
        )
    }

    static var runinfra: ProviderConfig {
        ProviderConfig(
            id: "runinfra",
            name: "RunInfra",
            type: .runinfra,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .runinfra),
            baseURL: ProviderType.runinfra.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .runinfra)
        )
    }

    static var baseten: ProviderConfig {
        ProviderConfig(
            id: "baseten",
            name: "Baseten",
            type: .baseten,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .baseten),
            baseURL: ProviderType.baseten.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .baseten)
        )
    }

    static var xAI: ProviderConfig {
        ProviderConfig(
            id: "xai",
            name: "xAI",
            type: .xai,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .xai),
            baseURL: ProviderType.xai.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .xai)
        )
    }

    static var deepSeek: ProviderConfig {
        ProviderConfig(
            id: "deepseek",
            name: "DeepSeek",
            type: .deepseek,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .deepseek),
            baseURL: ProviderType.deepseek.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .deepseek)
        )
    }

    static var zhipuCodingPlan: ProviderConfig {
        ProviderConfig(
            id: "zhipu-coding-plan",
            name: "Zhipu Coding Plan",
            type: .zhipuCodingPlan,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .zhipuCodingPlan),
            baseURL: ProviderType.zhipuCodingPlan.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .zhipuCodingPlan)
        )
    }

    static var minimax: ProviderConfig {
        ProviderConfig(
            id: "minimax",
            name: "MiniMax",
            type: .minimax,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .minimax),
            baseURL: ProviderType.minimax.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .minimax)
        )
    }

    static var minimaxCodingPlan: ProviderConfig {
        ProviderConfig(
            id: "minimax-coding-plan",
            name: "MiniMax Token Plan",
            type: .minimaxCodingPlan,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .minimaxCodingPlan),
            baseURL: ProviderType.minimaxCodingPlan.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .minimaxCodingPlan)
        )
    }

    static var mimoTokenPlanOpenAI: ProviderConfig {
        ProviderConfig(
            id: "mimo-token-plan-openai",
            name: "Xiaomi MiMo Token Plan (OpenAI)",
            type: .mimoTokenPlanOpenAI,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .mimoTokenPlanOpenAI),
            baseURL: ProviderType.mimoTokenPlanOpenAI.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .mimoTokenPlanOpenAI)
        )
    }

    static var mimoTokenPlanAnthropic: ProviderConfig {
        ProviderConfig(
            id: "mimo-token-plan-anthropic",
            name: "Xiaomi MiMo Token Plan (Anthropic)",
            type: .mimoTokenPlanAnthropic,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .mimoTokenPlanAnthropic),
            baseURL: ProviderType.mimoTokenPlanAnthropic.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .mimoTokenPlanAnthropic)
        )
    }

    static var kimiForCoding: ProviderConfig {
        ProviderConfig(
            id: "kimi-for-coding",
            name: "Kimi for Coding",
            type: .kimiForCoding,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .kimiForCoding),
            baseURL: ProviderType.kimiForCoding.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .kimiForCoding)
        )
    }

    static var fireworks: ProviderConfig {
        ProviderConfig(
            id: "fireworks",
            name: "Fireworks",
            type: .fireworks,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .fireworks),
            baseURL: ProviderType.fireworks.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .fireworks)
        )
    }

    static var cerebras: ProviderConfig {
        ProviderConfig(
            id: "cerebras",
            name: "Cerebras",
            type: .cerebras,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .cerebras),
            baseURL: ProviderType.cerebras.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .cerebras)
        )
    }

    static var router: ProviderConfig {
        ProviderConfig(
            id: "router",
            name: "Ramp Router",
            type: .router,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .router),
            baseURL: ProviderType.router.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .router)
        )
    }

    static var sambaNova: ProviderConfig {
        ProviderConfig(
            id: "sambanova",
            name: "SambaNova",
            type: .sambanova,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .sambanova),
            baseURL: ProviderType.sambanova.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .sambanova)
        )
    }

    static var databricks: ProviderConfig {
        ProviderConfig(
            id: "databricks",
            name: "Databricks",
            type: .databricks,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .databricks),
            baseURL: ProviderType.databricks.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .databricks)
        )
    }

    static var modal: ProviderConfig {
        ProviderConfig(
            id: "modal",
            name: "Modal",
            type: .modal,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .modal),
            baseURL: ProviderType.modal.defaultBaseURL,
            models: []
        )
    }

    static var makora: ProviderConfig {
        ProviderConfig(
            id: "makora",
            name: "Makora",
            type: .makora,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .makora),
            baseURL: ProviderType.makora.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .makora)
        )
    }

    static var morphLLM: ProviderConfig {
        ProviderConfig(
            id: "morphllm",
            name: "MorphLLM",
            type: .morphllm,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .morphllm),
            baseURL: ProviderType.morphllm.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .morphllm)
        )
    }

    static var ompPass: ProviderConfig {
        ProviderConfig(
            id: "omp-pass",
            name: "omp pass",
            type: .ompPass,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .ompPass),
            baseURL: ProviderType.ompPass.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .ompPass)
        )
    }

    static var opencodeGo: ProviderConfig {
        ProviderConfig(
            id: "opencode-go",
            name: "OpenCode Go",
            type: .opencodeGo,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .opencodeGo),
            baseURL: "https://opencode.ai/zen/go/v1",
            models: ModelCatalog.seededModels(for: .opencodeGo)
        )
    }

    static var gemini: ProviderConfig {
        ProviderConfig(
            id: "gemini",
            name: "Gemini (AI Studio)",
            type: .gemini,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .gemini),
            baseURL: ProviderType.gemini.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .gemini)
        )
    }

    static var vertexAI: ProviderConfig {
        ProviderConfig(
            id: "vertexai",
            name: "Vertex AI",
            type: .vertexai,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .vertexai),
            models: ModelCatalog.seededModels(for: .vertexai)
        )
    }

    static var zyphra: ProviderConfig {
        ProviderConfig(
            id: "zyphra",
            name: "Zyphra",
            type: .zyphra,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .zyphra),
            baseURL: ProviderType.zyphra.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .zyphra)
        )
    }

    static var subq: ProviderConfig {
        ProviderConfig(
            id: "subq",
            name: "SubQ",
            type: .subq,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .subq),
            baseURL: ProviderType.subq.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .subq)
        )
    }

    static var meta: ProviderConfig {
        ProviderConfig(
            id: "meta",
            name: "Meta",
            type: .meta,
            iconID: LobeProviderIconCatalog.defaultIconID(for: .meta),
            baseURL: ProviderType.meta.defaultBaseURL,
            models: ModelCatalog.seededModels(for: .meta)
        )
    }
}
