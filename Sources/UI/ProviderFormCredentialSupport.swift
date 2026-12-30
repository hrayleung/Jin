import Foundation
import SwiftUI

extension ProviderFormSupport {
    enum CredentialKind: Equatable {
        case apiKey
        case serviceAccountJSON
        /// Two fields that pack into the single stored credential (Modal's
        /// `wk-…` token ID plus `ws-…` secret).
        case proxyTokenPair
    }

    struct OpenRouterUsagePresentation: Equatable {
        let isRefreshDisabled: Bool
        let statusLabel: String
        let hintText: String
    }

    static func credentialKind(for providerType: ProviderType) -> CredentialKind {
        switch providerType {
        case .githubCopilot, .openai, .openaiWebSocket, .openaiCompatible, .cloudflareAIGateway, .vercelAIGateway, .openrouter,
             .anthropic, .claudeManagedAgents, .perplexity, .groq, .cohere, .mistral, .deepinfra, .together, .baseten, .xai,
             .deepseek, .zhipuCodingPlan, .minimax, .minimaxCodingPlan, .mimoTokenPlanAnthropic, .mimoTokenPlanOpenAI,
             .fireworks, .cerebras, .sambanova, .subq, .databricks, .morphllm, .ompPass, .opencodeGo, .router, .runinfra, .gemini, .zyphra, .makora, .meta, .kimiForCoding:
            return .apiKey
        case .modal:
            return .proxyTokenPair
        case .vertexai:
            return .serviceAccountJSON
        }
    }

    /// Bindings that project the two proxy-token fields onto the single stored
    /// credential. Pasting a whole `wk-….ws-…` value into either field splits it.
    static func proxyTokenIDBinding(_ stored: Binding<String>) -> Binding<String> {
        Binding(
            get: { ModalProxyToken.fields(from: stored.wrappedValue).id },
            set: { newValue in
                if let pasted = ModalProxyToken.parse(newValue) {
                    stored.wrappedValue = pasted.combined
                    return
                }
                let secret = ModalProxyToken.fields(from: stored.wrappedValue).secret
                stored.wrappedValue = ModalProxyToken.storedValue(id: newValue, secret: secret)
            }
        )
    }

    static func proxyTokenSecretBinding(_ stored: Binding<String>) -> Binding<String> {
        Binding(
            get: { ModalProxyToken.fields(from: stored.wrappedValue).secret },
            set: { newValue in
                if let pasted = ModalProxyToken.parse(newValue) {
                    stored.wrappedValue = pasted.combined
                    return
                }
                let id = ModalProxyToken.fields(from: stored.wrappedValue).id
                stored.wrappedValue = ModalProxyToken.storedValue(id: id, secret: newValue)
            }
        )
    }

    static func apiKeyFieldTitle(for providerType: ProviderType?) -> String {
        providerType == .githubCopilot ? "GitHub Token" : "API Key"
    }

    static func apiKeyRevealHelp(for providerType: ProviderType?) -> String {
        providerType == .githubCopilot ? "Show GitHub token" : "Show API key"
    }

    static func apiKeyConcealHelp(for providerType: ProviderType?) -> String {
        providerType == .githubCopilot ? "Hide GitHub token" : "Hide API key"
    }

    static func providerDetailsText(for providerType: ProviderType) -> String? {
        switch providerType {
        case .openaiWebSocket:
            return "Keeps a persistent connection to `/v1/responses`. Only one response can be in flight per connection."
        case .cloudflareAIGateway:
            return "Recommended: use a Cloudflare API Token (BYOK mode). Keep the `/compat` base URL, configure upstream provider keys in AI Gateway, then use model IDs like `openai/gpt-5` or `anthropic/claude-sonnet-4.5`."
        case .zhipuCodingPlan:
            return "Use the Coding Plan endpoint (`https://open.bigmodel.cn/api/coding/paas/v4` or international `https://api.z.ai/api/coding/paas/v4`) instead of the generic `/api/paas/v4`. Recommended models: `glm-5.3[1m]`, `glm-5.3`, `glm-4.7`."
        case .minimax:
            return "International endpoint: `https://api.minimax.io/v1`. Recommended models: `MiniMax-M2.7`, `MiniMax-M2.5`."
        case .minimaxCodingPlan:
            return "Uses MiniMax's unified OpenAI-compatible endpoint (international: `https://api.minimax.io/v1`; China: `https://api.minimaxi.com/v1`). Supports both pay-as-you-go and Token Plan keys (Token Plan keys start with `sk-cp-`); the same key also works on MiniMax's `/anthropic` endpoint."
        case .mimoTokenPlanOpenAI:
            return "Use the OpenAI-compatible Token Plan Base URL from the MiMo subscription page. The Singapore default is `https://token-plan-sgp.xiaomimimo.com/v1`; Token Plan keys start with `tp-`."
        case .mimoTokenPlanAnthropic:
            return "Use the Anthropic-compatible Token Plan Base URL from the MiMo subscription page. Jin accepts Xiaomi's displayed `/anthropic` URL and sends requests to `/anthropic/v1/messages`; Token Plan keys start with `tp-`."
        case .kimiForCoding:
            return "Anthropic-compatible endpoint at `https://api.kimi.com/coding` (requests go to `/v1/messages`). Use an API key from the Kimi Code Console. Models: `k3.2-flash`, `k3.1-pro`, `k3.1-pro-highspeed`, `k3`, `k3-256k`, `kimi-for-coding`, `kimi-for-coding-highspeed`; your plan decides which ones you can use."
        case .databricks:
            return "Use a Databricks workspace personal access token (starts with `dapi…`, from Settings → Developer → Access tokens — not an account-level or narrow-scoped token, or you'll get a 403 `model-serving` scope error). The Base URL selects the surface, auto-detected: (1) Foundation Model APIs — workspace host `https://dbc-xxxx.cloud.databricks.com`; Jin queries `/serving-endpoints/chat/completions` and lists models via `/api/2.0/serving-endpoints` (e.g. `databricks-claude-sonnet-4-6`). (2) Unity AI Gateway, your own OpenAI key — base `https://dbc-xxxx.cloud.databricks.com/ai-gateway/openai/v1`. (3) Unity AI Gateway, your own Anthropic key — base `https://dbc-xxxx.cloud.databricks.com/ai-gateway/anthropic/v1`. For gateway modes, Fetch Models offers a curated set of current models (Databricks doesn't expose your provider's allowed list) — remove any your gateway rejects, or add others by ID. The provider service defaults to `workspace.default.<openai|anthropic>`; if yours lives elsewhere, append `?service=<catalog>.<schema>.<name>` to the Base URL (e.g. `…/ai-gateway/openai/v1?service=main.default.openai_prod`)."
        case .githubCopilot:
            return "Uses GitHub Models at `https://models.github.ai/inference`. Configure a GitHub token with GitHub Models access."
        case .meta:
            return "Meta Model API at `https://api.meta.ai/v1` (Bearer key from Meta AI developer console). Seeded models: `muse-spark-1.2` (default), `muse-spark-1.1`, and `muse-spark-1.2-contributor` (discounted training-consent tier). Jin uses the Responses API for multimodal input, tools, and web search. Reasoning is always-on (minimal…xhigh)."
        case .runinfra:
            return "RunInfra Model APIs at `https://api.runinfra.ai/v1` (workspace key from runinfra.ai/inference-api, typically `rp_…`). OpenAI-compatible chat completions; live ids include `deepseek-v4-1-flash`, `qwen3-8-27b`, `nemotron-3-5-lightning-30b`, `ornith-1-5-35b`, and `glm-5-3-flash`. Reasoning uses top-level `reasoning_effort` (including `none`). `qwen3-8-27b`, `ornith-1-5-35b`, and `glm-5-3-flash` accept image parts."
        case .router:
            return "Ramp Router at `https://api.router.com/v1` (key from app.router.com/keys — keep the `/v1`). Router is Responses-only: Jin sends every model to `POST /v1/responses`; there is no Chat Completions endpoint. Model IDs are account-scoped and are *not* the labels in Router's docs table — use Fetch Models, which reads Router's per-model limits, input modalities, and reasoning bands directly. Anthropic models are `claude-…`, Fireworks-hosted open models are `accounts/fireworks/…`. Web search is available on the OpenAI-served models. Router has no file-upload API, so PDFs are sent as extracted text."
        case .opencodeGo:
            return "OpenCode Go at `https://opencode.ai/zen/go/v1` (Zen API key from the OpenCode console). Jin follows OpenCode's per-model endpoint table: Claude, MiniMax, and Qwen use `/messages`; GPT-5.6 Luna and Muse Spark (`muse-spark-1.2`, `muse-spark-1.2-contributor`) use `/responses`; other models use `/chat/completions`. Contributor-tier prompts and completions may be used to train Meta models."
        case .ompPass:
            return "omp pass (Oh My Pi / Stencil Cloud) at `https://cloud.stencil.so/v1` (`sk-omp-…` API key from pass.omp.sh). Jin keeps `<vendor>/<model>` IDs intact and routes each family to its native wire: `anthropic/*` → `/v1/messages`, `openai/*` → `/v1/responses` (including native audio input on `openai/gpt-6.3-astra`), and every other chat model → `/v1/chat/completions`. `fal/*` models make images, video, audio and 3D models, and each run is billed to your pass's media budget. Use Fetch Models to pull your account's live roster, context windows, and any Fast / Ultrafast (`x-stencil-speed`) tiers enabled on your plan, and to pick `fal/*` models."
        case .makora:
            return "Makora inference at `https://inference.makora.com/v1` (API key from inference.makora.com). OpenAI-compatible Chat Completions on vLLM: Jin rewrites thinking to `chat_template_kwargs` / `include_reasoning` because official DeepSeek `thinking: { type }` is ignored. Seeded models match the current makora.com lineup (Kimi K3, DeepSeek V4 Flash 0731, GLM 5.2 FP8/NVFP4, Gemma 4 26B A4B). Use Fetch Models for the live `/v1/models` list. One Llama 3.3 70B FP8 SKU still uses a per-slug endpoint."
        default:
            return nil
        }
    }

    static func normalizedOptionalString(_ value: String?) -> String? {
        value?.trimmedNonEmpty
    }

    static func normalizedBaseURL(_ baseURL: String, providerType: ProviderType) -> String? {
        guard providerType != .vertexai else { return nil }
        return normalizedOptionalString(baseURL)
    }

    /// Value to persist while the user is editing a base URL field.
    ///
    /// - Blank / whitespace-only → `nil` (call sites treat nil as “use default”).
    /// - Otherwise → trimmed URL.
    ///
    /// Important: do **not** rewrite blank input to `defaultBaseURL` here. That
    /// made the field snap back to the full default on the last Delete, and
    /// combined with per-keystroke saves it broke keyboard key-repeat.
    ///
    /// `defaultBaseURL` is kept so call sites stay explicit about the field’s
    /// default, even though blank no longer materializes that string.
    static func baseURLForEditing(_ baseURL: String, defaultBaseURL: String) -> String? {
        // Silence unused-parameter warnings while preserving the labeled API.
        let _ = defaultBaseURL
        return normalizedOptionalString(baseURL)
    }

    static func normalizedIconID(_ iconID: String?) -> String? {
        normalizedOptionalString(iconID)
    }

    static func isAddDisabled(
        providerType: ProviderType,
        name: String,
        apiKey: String,
        serviceAccountJSON: String,
        isSaving: Bool
    ) -> Bool {
        guard normalizedOptionalString(name) != nil, !isSaving else { return true }
        return isCredentialMissing(
            for: credentialKind(for: providerType),
            apiKey: apiKey,
            serviceAccountJSON: serviceAccountJSON
        )
    }

    static func isCredentialEmpty(
        providerType: ProviderType?,
        apiKey: String,
        serviceAccountJSON: String
    ) -> Bool {
        guard let providerType else { return true }
        return isCredentialMissing(
            for: credentialKind(for: providerType),
            apiKey: apiKey,
            serviceAccountJSON: serviceAccountJSON
        )
    }

    static func isFetchModelsDisabled(
        isFetchingModels: Bool,
        providerType: ProviderType?,
        apiKey: String,
        serviceAccountJSON: String
    ) -> Bool {
        isFetchingModels || isCredentialActionDisabled(
            providerType: providerType,
            apiKey: apiKey,
            serviceAccountJSON: serviceAccountJSON
        )
    }

    static func isTestConnectionDisabled(
        providerType: ProviderType?,
        isTesting: Bool,
        apiKey: String,
        serviceAccountJSON: String
    ) -> Bool {
        isTesting || isCredentialActionDisabled(
            providerType: providerType,
            apiKey: apiKey,
            serviceAccountJSON: serviceAccountJSON
        )
    }

    static func openRouterUsagePresentation(
        apiKey: String,
        status: OpenRouterUsageStatus
    ) -> OpenRouterUsagePresentation {
        let hasAPIKey = normalizedOptionalString(apiKey) != nil

        let statusLabel: String
        switch status {
        case .idle, .failure:
            statusLabel = "Not observed"
        case .loading:
            statusLabel = "Checking"
        case .observed:
            statusLabel = "Observed"
        }

        let hintText: String
        switch status {
        case .idle:
            hintText = hasAPIKey ? "Usage not fetched yet." : "Enter an API key to check usage."
        case .loading:
            hintText = "Fetching current key usage..."
        case .observed:
            hintText = "No usage data returned for this key."
        case .failure:
            hintText = "Failed to fetch usage for this key."
        }

        return OpenRouterUsagePresentation(
            isRefreshDisabled: !hasAPIKey || status == .loading,
            statusLabel: statusLabel,
            hintText: hintText
        )
    }

    private static func isCredentialMissing(
        for kind: CredentialKind,
        apiKey: String,
        serviceAccountJSON: String
    ) -> Bool {
        switch kind {
        case .apiKey:
            return normalizedOptionalString(apiKey) == nil
        case .proxyTokenPair:
            // Half a token can't authenticate, so don't let Test Connection or
            // Fetch Models fire on it.
            return ModalProxyToken.parse(apiKey) == nil
        case .serviceAccountJSON:
            return normalizedOptionalString(serviceAccountJSON) == nil
        }
    }

    private static func isCredentialActionDisabled(
        providerType: ProviderType?,
        apiKey: String,
        serviceAccountJSON: String
    ) -> Bool {
        guard let providerType else { return true }

        let kind = credentialKind(for: providerType)
        return isCredentialMissing(
            for: kind,
            apiKey: apiKey,
            serviceAccountJSON: serviceAccountJSON
        )
    }
}
