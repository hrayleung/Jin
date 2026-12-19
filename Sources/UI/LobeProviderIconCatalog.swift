import AppKit
import Foundation

struct LobeProviderIcon: Identifiable, Hashable {
    let id: String
    let docsSlug: String
    let filename: String

    var pngFilename: String {
        filename.replacingOccurrences(of: ".svg", with: ".png")
    }

    private var pngResourceName: String {
        URL(fileURLWithPath: pngFilename).deletingPathExtension().lastPathComponent
    }

    func localPNGImage(useDarkMode: Bool) -> NSImage? {
        if let darkModeImage = cachedPNGImage(appearance: useDarkMode ? "dark" : "light") {
            return darkModeImage
        }

        // Fall back to light variant if dark asset is unexpectedly missing.
        if useDarkMode {
            return cachedPNGImage(appearance: "light")
        }
        return nil
    }

    private func cachedPNGImage(appearance: String) -> NSImage? {
        let cacheKey = "\(appearance)/\(pngFilename)"
        let resourceName = "\(appearance)_\(pngResourceName)"

        return LobeProviderIconCatalog.cachedImage(forKey: cacheKey) {
            guard let resourceURL = JinResourceBundle.url(
                forResource: resourceName,
                withExtension: "png"
            ) else {
                return nil
            }
            // Bundled icons ship at up to 1024×1024 but render at 18-40 pt;
            // decode at icon size so a scroll through the picker doesn't
            // materialize hundreds of full-resolution bitmaps.
            return ImageDownsampler.image(
                at: resourceURL,
                maxPixelSize: LobeProviderIconCatalog.maxIconPixelSize
            )
        }
    }
}

enum LobeProviderIconCatalog {
    /// Largest render size is ~40 pt; 128 px covers @2x with headroom.
    static let maxIconPixelSize = 128

    private static let imageCache = LockedNSImageCache(
        countLimit: 512,
        totalCostLimit: 24 * 1024 * 1024
    )

    static func cachedImage(forKey key: String, loader: () -> NSImage?) -> NSImage? {
        let nsKey = key as NSString
        if let cached = imageCache.object(forKey: nsKey) {
            return cached
        }

        guard let image = loader() else {
            return nil
        }
        imageCache.setObject(image, forKey: nsKey, cost: ImageDownsampler.estimatedBitmapCost(of: image))
        return image
    }

    // MARK: - Provider Icons (LLM inference services, model companies, cloud/hosting platforms)
    static let all: [LobeProviderIcon] = [
        LobeProviderIcon(id: "Ai2", docsSlug: "ai2", filename: "ai2.svg"),
        LobeProviderIcon(id: "Ai21", docsSlug: "ai21", filename: "ai21.svg"),
        LobeProviderIcon(id: "Ai302", docsSlug: "ai302", filename: "ai302.svg"),
        LobeProviderIcon(id: "Ai360", docsSlug: "ai360", filename: "ai360.svg"),
        LobeProviderIcon(id: "AiHubMix", docsSlug: "ai-hub-mix", filename: "aihubmix.svg"),
        LobeProviderIcon(id: "AiMass", docsSlug: "ai-mass", filename: "aimass.svg"),
        LobeProviderIcon(id: "AionLabs", docsSlug: "aion-labs", filename: "aionlabs.svg"),
        LobeProviderIcon(id: "AiStudio", docsSlug: "ai-studio", filename: "aistudio.svg"),
        LobeProviderIcon(id: "AkashChat", docsSlug: "akash-chat", filename: "akashchat.svg"),
        LobeProviderIcon(id: "AlephAlpha", docsSlug: "aleph-alpha", filename: "alephalpha.svg"),
        LobeProviderIcon(id: "Alibaba", docsSlug: "alibaba", filename: "alibaba.svg"),
        LobeProviderIcon(id: "AlibabaCloud", docsSlug: "alibaba-cloud", filename: "alibabacloud.svg"),
        LobeProviderIcon(id: "AntGroup", docsSlug: "ant-group", filename: "antgroup.svg"),
        LobeProviderIcon(id: "Anthropic", docsSlug: "anthropic", filename: "anthropic.svg"),
        LobeProviderIcon(id: "Anyscale", docsSlug: "anyscale", filename: "anyscale.svg"),
        LobeProviderIcon(id: "Apple", docsSlug: "apple", filename: "apple.svg"),
        LobeProviderIcon(id: "Arcee", docsSlug: "arcee", filename: "arcee.svg"),
        LobeProviderIcon(id: "AssemblyAI", docsSlug: "assembly-ai", filename: "assemblyai.svg"),
        LobeProviderIcon(id: "AtlasCloud", docsSlug: "atlas-cloud", filename: "atlascloud.svg"),
        LobeProviderIcon(id: "Aws", docsSlug: "aws", filename: "aws.svg"),
        LobeProviderIcon(id: "Aya", docsSlug: "aya", filename: "aya.svg"),
        LobeProviderIcon(id: "Azure", docsSlug: "azure", filename: "azure.svg"),
        LobeProviderIcon(id: "AzureAI", docsSlug: "azure-ai", filename: "azureai.svg"),
        LobeProviderIcon(id: "BAAI", docsSlug: "baai", filename: "baai.svg"),
        LobeProviderIcon(id: "Baichuan", docsSlug: "baichuan", filename: "baichuan.svg"),
        LobeProviderIcon(id: "Baidu", docsSlug: "baidu", filename: "baidu.svg"),
        LobeProviderIcon(id: "BaiduCloud", docsSlug: "baidu-cloud", filename: "baiducloud.svg"),
        LobeProviderIcon(id: "Bailian", docsSlug: "bailian", filename: "bailian.svg"),
        LobeProviderIcon(id: "Baseten", docsSlug: "baseten", filename: "baseten.svg"),
        LobeProviderIcon(id: "Bedrock", docsSlug: "bedrock", filename: "bedrock.svg"),
        LobeProviderIcon(id: "Bfl", docsSlug: "bfl", filename: "bfl.svg"),
        LobeProviderIcon(id: "Bilibili", docsSlug: "bilibili", filename: "bilibili.svg"),
        LobeProviderIcon(id: "BurnCloud", docsSlug: "burn-cloud", filename: "burncloud.svg"),
        LobeProviderIcon(id: "ByteDance", docsSlug: "byte-dance", filename: "bytedance.svg"),
        LobeProviderIcon(id: "CentML", docsSlug: "cent-ml", filename: "centml.svg"),
        LobeProviderIcon(id: "Cerebras", docsSlug: "cerebras", filename: "cerebras.svg"),
        LobeProviderIcon(id: "ChatGLM", docsSlug: "chat-glm", filename: "chatglm.svg"),
        LobeProviderIcon(id: "Civitai", docsSlug: "civitai", filename: "civitai.svg"),
        LobeProviderIcon(id: "Claude", docsSlug: "claude", filename: "claude.svg"),
        LobeProviderIcon(id: "Cloudflare", docsSlug: "cloudflare", filename: "cloudflare.svg"),
        LobeProviderIcon(id: "Codex", docsSlug: "codex", filename: "codex.svg"),
        LobeProviderIcon(id: "Cohere", docsSlug: "cohere", filename: "cohere.svg"),
        LobeProviderIcon(id: "CometAPI", docsSlug: "comet-api", filename: "cometapi.svg"),
        LobeProviderIcon(id: "Crusoe", docsSlug: "crusoe", filename: "crusoe.svg"),
        LobeProviderIcon(id: "Dbrx", docsSlug: "dbrx", filename: "dbrx.svg"),
        LobeProviderIcon(id: "DeepAI", docsSlug: "deep-ai", filename: "deepai.svg"),
        LobeProviderIcon(id: "DeepCogito", docsSlug: "deep-cogito", filename: "deepcogito.svg"),
        LobeProviderIcon(id: "DeepInfra", docsSlug: "deep-infra", filename: "deepinfra.svg"),
        LobeProviderIcon(id: "DeepMind", docsSlug: "deep-mind", filename: "deepmind.svg"),
        LobeProviderIcon(id: "DeepSeek", docsSlug: "deep-seek", filename: "deepseek.svg"),
        LobeProviderIcon(id: "Dolphin", docsSlug: "dolphin", filename: "dolphin.svg"),
        LobeProviderIcon(id: "Doubao", docsSlug: "doubao", filename: "doubao.svg"),
        LobeProviderIcon(id: "EssentialAI", docsSlug: "essential-ai", filename: "essentialai.svg"),
        LobeProviderIcon(id: "Exa", docsSlug: "exa", filename: "exa.svg"),
        LobeProviderIcon(id: "Fal", docsSlug: "fal", filename: "fal.svg"),
        LobeProviderIcon(id: "Featherless", docsSlug: "featherless", filename: "featherless.svg"),
        LobeProviderIcon(id: "Fireworks", docsSlug: "fireworks", filename: "fireworks.svg"),
        LobeProviderIcon(id: "Friendli", docsSlug: "friendli", filename: "friendli.svg"),
        LobeProviderIcon(id: "Gemini", docsSlug: "gemini", filename: "gemini.svg"),
        LobeProviderIcon(id: "Gemma", docsSlug: "gemma", filename: "gemma.svg"),
        LobeProviderIcon(id: "GiteeAI", docsSlug: "gitee-ai", filename: "giteeai.svg"),
        LobeProviderIcon(id: "Github", docsSlug: "github", filename: "github.svg"),
        LobeProviderIcon(id: "GithubCopilot", docsSlug: "github-copilot", filename: "githubcopilot.svg"),
        LobeProviderIcon(id: "Glama", docsSlug: "glama", filename: "glama.svg"),
        LobeProviderIcon(id: "GLMV", docsSlug: "glmv", filename: "glmv.svg"),
        LobeProviderIcon(id: "Google", docsSlug: "google", filename: "google.svg"),
        LobeProviderIcon(id: "GoogleCloud", docsSlug: "google-cloud", filename: "googlecloud.svg"),
        LobeProviderIcon(id: "Grok", docsSlug: "grok", filename: "grok.svg"),
        LobeProviderIcon(id: "Groq", docsSlug: "groq", filename: "groq.svg"),
        LobeProviderIcon(id: "Hailuo", docsSlug: "hailuo", filename: "hailuo.svg"),
        LobeProviderIcon(id: "Higress", docsSlug: "higress", filename: "higress.svg"),
        LobeProviderIcon(id: "Huawei", docsSlug: "huawei", filename: "huawei.svg"),
        LobeProviderIcon(id: "HuaweiCloud", docsSlug: "huawei-cloud", filename: "huaweicloud.svg"),
        LobeProviderIcon(id: "HuggingFace", docsSlug: "hugging-face", filename: "huggingface.svg"),
        LobeProviderIcon(id: "Hunyuan", docsSlug: "hunyuan", filename: "hunyuan.svg"),
        LobeProviderIcon(id: "Hyperbolic", docsSlug: "hyperbolic", filename: "hyperbolic.svg"),
        LobeProviderIcon(id: "IBM", docsSlug: "ibm", filename: "ibm.svg"),
        LobeProviderIcon(id: "IFlyTekCloud", docsSlug: "i-fly-tek-cloud", filename: "iflytekcloud.svg"),
        LobeProviderIcon(id: "Inception", docsSlug: "inception", filename: "inception.svg"),
        LobeProviderIcon(id: "Inference", docsSlug: "inference", filename: "inference.svg"),
        LobeProviderIcon(id: "Infermatic", docsSlug: "infermatic", filename: "infermatic.svg"),
        LobeProviderIcon(id: "Infinigence", docsSlug: "infinigence", filename: "infinigence.svg"),
        LobeProviderIcon(id: "Inflection", docsSlug: "inflection", filename: "inflection.svg"),
        LobeProviderIcon(id: "InternLM", docsSlug: "intern-lm", filename: "internlm.svg"),
        LobeProviderIcon(id: "Jina", docsSlug: "jina", filename: "jina.svg"),
        LobeProviderIcon(id: "Kimi", docsSlug: "kimi", filename: "kimi.svg"),
        LobeProviderIcon(id: "Kluster", docsSlug: "kluster", filename: "kluster.svg"),
        LobeProviderIcon(id: "KwaiKAT", docsSlug: "kwai-kat", filename: "kwaikat.svg"),
        LobeProviderIcon(id: "Kwaipilot", docsSlug: "kwaipilot", filename: "kwaipilot.svg"),
        LobeProviderIcon(id: "Lambda", docsSlug: "lambda", filename: "lambda.svg"),
        LobeProviderIcon(id: "LeptonAI", docsSlug: "lepton-ai", filename: "leptonai.svg"),
        LobeProviderIcon(id: "LG", docsSlug: "lg", filename: "lg.svg"),
        LobeProviderIcon(id: "Liquid", docsSlug: "liquid", filename: "liquid.svg"),
        LobeProviderIcon(id: "LLaVA", docsSlug: "llava", filename: "llava.svg"),
        LobeProviderIcon(id: "LmStudio", docsSlug: "lm-studio", filename: "lmstudio.svg"),
        LobeProviderIcon(id: "LobeHub", docsSlug: "lobe-hub", filename: "lobehub.svg"),
        // Not a Lobe icon — Makora has no lobe-icons entry. Bundled PNGs are a
        // monochrome M from Makora's own mark (makora.com), black on light / white on dark.
        LobeProviderIcon(id: "Makora", docsSlug: "makora", filename: "makora.svg"),
        LobeProviderIcon(id: "Menlo", docsSlug: "menlo", filename: "menlo.svg"),
        LobeProviderIcon(id: "Meta", docsSlug: "meta", filename: "meta.svg"),
        LobeProviderIcon(id: "MetaAI", docsSlug: "meta-ai", filename: "metaai.svg"),
        LobeProviderIcon(id: "Microsoft", docsSlug: "microsoft", filename: "microsoft.svg"),
        LobeProviderIcon(id: "MiniMax", docsSlug: "minimax", filename: "minimax.svg"),
        LobeProviderIcon(id: "Mistral", docsSlug: "mistral", filename: "mistral.svg"),
        // Not a Lobe icon — Modal has no lobe-icons entry, so the bundled PNGs are
        // rendered from the silhouette of Modal's own mark, monochrome to match the
        // rest of the set (black on light, white on dark).
        LobeProviderIcon(id: "Modal", docsSlug: "modal", filename: "modal.svg"),
        LobeProviderIcon(id: "ModelScope", docsSlug: "model-scope", filename: "modelscope.svg"),
        LobeProviderIcon(id: "Monica", docsSlug: "monica", filename: "monica.svg"),
        LobeProviderIcon(id: "Moonshot", docsSlug: "moonshot", filename: "moonshot.svg"),
        LobeProviderIcon(id: "Morph", docsSlug: "morph", filename: "morph.svg"),
        LobeProviderIcon(id: "Nebius", docsSlug: "nebius", filename: "nebius.svg"),
        LobeProviderIcon(id: "NewAPI", docsSlug: "new-api", filename: "newapi.svg"),
        LobeProviderIcon(id: "NousResearch", docsSlug: "nous-research", filename: "nousresearch.svg"),
        LobeProviderIcon(id: "Nova", docsSlug: "nova", filename: "nova.svg"),
        LobeProviderIcon(id: "Novita", docsSlug: "novita", filename: "novita.svg"),
        LobeProviderIcon(id: "NPLCloud", docsSlug: "npl-cloud", filename: "nplcloud.svg"),
        LobeProviderIcon(id: "Nvidia", docsSlug: "nvidia", filename: "nvidia.svg"),
        LobeProviderIcon(id: "Ollama", docsSlug: "ollama", filename: "ollama.svg"),
        // Not a Lobe icon — omp pass (Oh My Pi / Stencil Cloud, pass.omp.sh) has no
        // lobe-icons entry, so the bundled PNGs render Oh My Pi's geometric Pi mark in
        // monochrome (black on light, white on dark) to match the rest of the set.
        LobeProviderIcon(id: "OMP", docsSlug: "omp", filename: "omp.svg"),
        LobeProviderIcon(id: "OpenAI", docsSlug: "open-ai", filename: "openai.svg"),
        LobeProviderIcon(id: "OpenCode", docsSlug: "opencode", filename: "opencode.svg"),
        LobeProviderIcon(id: "OpenChat", docsSlug: "open-chat", filename: "openchat.svg"),
        LobeProviderIcon(id: "OpenRouter", docsSlug: "open-router", filename: "openrouter.svg"),
        LobeProviderIcon(id: "PaLM", docsSlug: "palm", filename: "palm.svg"),
        LobeProviderIcon(id: "Parasail", docsSlug: "parasail", filename: "parasail.svg"),
        LobeProviderIcon(id: "Perplexity", docsSlug: "perplexity", filename: "perplexity.svg"),
        LobeProviderIcon(id: "Player2", docsSlug: "player2", filename: "player2.svg"),
        LobeProviderIcon(id: "PPIO", docsSlug: "ppio", filename: "ppio.svg"),
        LobeProviderIcon(id: "Qingyan", docsSlug: "qingyan", filename: "qingyan.svg"),
        LobeProviderIcon(id: "Qiniu", docsSlug: "qiniu", filename: "qiniu.svg"),
        LobeProviderIcon(id: "Qwen", docsSlug: "qwen", filename: "qwen.svg"),
        LobeProviderIcon(id: "Replicate", docsSlug: "replicate", filename: "replicate.svg"),
        // Not a Lobe icon — Ramp's Router has no lobe-icons entry, so the bundled PNGs
        // are rendered from Ramp's own mark (router.com/icon.svg), monochrome to match
        // the rest of the set (black on light, white on dark).
        LobeProviderIcon(id: "Router", docsSlug: "router", filename: "router.svg"),
        // Not a Lobe icon — RunInfra has no lobe-icons entry, so the bundled PNGs
        // are a monochrome reconstruction of RunInfra's block R (black on light,
        // white on dark) to match the rest of the set.
        LobeProviderIcon(id: "RunInfra", docsSlug: "runinfra", filename: "runinfra.svg"),
        LobeProviderIcon(id: "Rwkv", docsSlug: "rwkv", filename: "rwkv.svg"),
        LobeProviderIcon(id: "SambaNova", docsSlug: "samba-nova", filename: "sambanova.svg"),
        LobeProviderIcon(id: "Search1API", docsSlug: "search1-api", filename: "search1api.svg"),
        LobeProviderIcon(id: "SearchApi", docsSlug: "search-api", filename: "searchapi.svg"),
        LobeProviderIcon(id: "SenseNova", docsSlug: "sense-nova", filename: "sensenova.svg"),
        LobeProviderIcon(id: "SiliconCloud", docsSlug: "silicon-cloud", filename: "siliconcloud.svg"),
        LobeProviderIcon(id: "Skywork", docsSlug: "skywork", filename: "skywork.svg"),
        LobeProviderIcon(id: "Snowflake", docsSlug: "snowflake", filename: "snowflake.svg"),
        LobeProviderIcon(id: "SophNet", docsSlug: "soph-net", filename: "sophnet.svg"),
        LobeProviderIcon(id: "Spark", docsSlug: "spark", filename: "spark.svg"),
        LobeProviderIcon(id: "Stability", docsSlug: "stability", filename: "stability.svg"),
        LobeProviderIcon(id: "StateCloud", docsSlug: "state-cloud", filename: "statecloud.svg"),
        LobeProviderIcon(id: "Stepfun", docsSlug: "stepfun", filename: "stepfun.svg"),
        LobeProviderIcon(id: "Straico", docsSlug: "straico", filename: "straico.svg"),
        LobeProviderIcon(id: "StreamLake", docsSlug: "stream-lake", filename: "streamlake.svg"),
        LobeProviderIcon(id: "SubModel", docsSlug: "sub-model", filename: "submodel.svg"),
        // SubQ five-square brand mark from https://subq.ai/favicon.svg.
        LobeProviderIcon(id: "SubQ", docsSlug: "subq", filename: "subq.svg"),
        LobeProviderIcon(id: "Targon", docsSlug: "targon", filename: "targon.svg"),
        LobeProviderIcon(id: "Tencent", docsSlug: "tencent", filename: "tencent.svg"),
        LobeProviderIcon(id: "TencentCloud", docsSlug: "tencent-cloud", filename: "tencentcloud.svg"),
        LobeProviderIcon(id: "Tiangong", docsSlug: "tiangong", filename: "tiangong.svg"),
        LobeProviderIcon(id: "TII", docsSlug: "tii", filename: "tii.svg"),
        LobeProviderIcon(id: "Together", docsSlug: "together", filename: "together.svg"),
        LobeProviderIcon(id: "Upstage", docsSlug: "upstage", filename: "upstage.svg"),
        LobeProviderIcon(id: "Vercel", docsSlug: "vercel", filename: "vercel.svg"),
        LobeProviderIcon(id: "VertexAI", docsSlug: "vertex-ai", filename: "vertexai.svg"),
        LobeProviderIcon(id: "Vllm", docsSlug: "vllm", filename: "vllm.svg"),
        LobeProviderIcon(id: "Volcengine", docsSlug: "volcengine", filename: "volcengine.svg"),
        LobeProviderIcon(id: "Voyage", docsSlug: "voyage", filename: "voyage.svg"),
        LobeProviderIcon(id: "Wenxin", docsSlug: "wenxin", filename: "wenxin.svg"),
        LobeProviderIcon(id: "WorkersAI", docsSlug: "workers-ai", filename: "workersai.svg"),
        LobeProviderIcon(id: "XAI", docsSlug: "xai", filename: "xai.svg"),
        LobeProviderIcon(id: "XiaomiMiMo", docsSlug: "xiaomi-mimo", filename: "xiaomimimo.svg"),
        LobeProviderIcon(id: "Xinference", docsSlug: "xinference", filename: "xinference.svg"),
        LobeProviderIcon(id: "Xuanyuan", docsSlug: "xuanyuan", filename: "xuanyuan.svg"),
        LobeProviderIcon(id: "Yandex", docsSlug: "yandex", filename: "yandex.svg"),
        LobeProviderIcon(id: "Yi", docsSlug: "yi", filename: "yi.svg"),
        LobeProviderIcon(id: "YouMind", docsSlug: "you-mind", filename: "youmind.svg"),
        LobeProviderIcon(id: "Yuanbao", docsSlug: "yuanbao", filename: "yuanbao.svg"),
        LobeProviderIcon(id: "ZAI", docsSlug: "zai", filename: "zai.svg"),
        LobeProviderIcon(id: "ZenMux", docsSlug: "zen-mux", filename: "zenmux.svg"),
        LobeProviderIcon(id: "ZeroOne", docsSlug: "zero-one", filename: "zeroone.svg"),
        LobeProviderIcon(id: "Zhipu", docsSlug: "zhipu", filename: "zhipu.svg"),
        LobeProviderIcon(id: "Zyphra", docsSlug: "zyphra", filename: "zyphra.svg"),
    ]

    private static let iconByLowercasedID: [String: LobeProviderIcon] = Dictionary(uniqueKeysWithValues: all.map { icon in
        (icon.id.lowercased(), icon)
    })

    static func icon(forID id: String?) -> LobeProviderIcon? {
        guard let trimmed = id?.trimmedNonEmpty else { return nil }
        return iconByLowercasedID[trimmed.lowercased()]
    }

    static func defaultIconID(for providerType: ProviderType) -> String {
        switch providerType {
        case .openai:
            return "OpenAI"
        case .openaiWebSocket:
            return "OpenAI"
        case .githubCopilot:
            return "GithubCopilot"
        case .openaiCompatible:
            return "OpenAI"
        case .cloudflareAIGateway:
            return "Cloudflare"
        case .vercelAIGateway:
            return "Vercel"
        case .openrouter:
            return "OpenRouter"
        case .anthropic:
            return "Anthropic"
        case .claudeManagedAgents:
            return "Claude"
        case .perplexity:
            return "Perplexity"
        case .groq:
            return "Groq"
        case .cohere:
            return "Cohere"
        case .mistral:
            return "Mistral"
        case .deepinfra:
            return "DeepInfra"
        case .together:
            return "Together"
        case .baseten:
            return "Baseten"
        case .xai:
            return "XAI"
        case .deepseek:
            return "DeepSeek"
        case .zhipuCodingPlan:
            return "Zhipu"
        case .minimax, .minimaxCodingPlan:
            return "MiniMax"
        case .mimoTokenPlanAnthropic, .mimoTokenPlanOpenAI:
            return "XiaomiMiMo"
        case .kimiForCoding:
            return "Kimi"
        case .fireworks:
            return "Fireworks"
        case .cerebras:
            return "Cerebras"
        case .sambanova:
            return "SambaNova"
        case .subq:
            return "SubQ"
        case .databricks:
            return "Dbrx"
        case .modal:
            return "Modal"
        case .makora:
            return "Makora"
        case .morphllm:
            return "Morph"
        case .ompPass:
            return "OMP"
        case .opencodeGo:
            return "OpenCode"
        case .router:
            return "Router"
        case .runinfra:
            return "RunInfra"
        case .gemini:
            return "AiStudio"
        case .vertexai:
            return "VertexAI"
        case .zyphra:
            return "Zyphra"
        case .meta:
            return "Meta"
        }
    }
}

extension ProviderConfigEntity {
    var resolvedProviderIconID: String? {
        if let iconID = iconID?.trimmedNonEmpty {
            return iconID
        }

        guard let providerType = ProviderType(rawValue: typeRaw) else { return nil }
        return LobeProviderIconCatalog.defaultIconID(for: providerType)
    }
}
