import Foundation

extension FireworksAdapter {
    func validateAPIKey(_ key: String) async throws -> Bool {
        await validateAPIKeyViaGET(
            url: try validatedURL("\(baseURL)/models"),
            apiKey: key,
            networkManager: networkManager
        )
    }

    func fetchAvailableModels() async throws -> [ModelInfo] {
        let ids = try await fetchServerlessCatalogModelIDs()
        return ids.map { makeModelInfo(id: $0) }
    }

    private var modelsBaseURLRoot: String {
        let strippedInferencePath = baseURL.replacingOccurrences(
            of: "/inference/v1",
            with: "",
            options: [.caseInsensitive, .anchored, .backwards]
        )
        return stripTrailingV1(strippedInferencePath)
    }

    private func fetchServerlessCatalogModelIDs() async throws -> [String] {
        var pageToken: String?
        var ids: [String] = []
        var seenIDs = Set<String>()

        while true {
            let request = makeGETRequest(
                url: try serverlessModelsURL(pageToken: pageToken),
                apiKey: apiKey,
                accept: nil,
                includeUserAgent: false
            )

            let (data, _) = try await networkManager.sendRequest(request)
            let response = try JSONDecoder().decode(FireworksModelsListResponse.self, from: data)

            for model in response.models {
                let id = normalizedServerlessCatalogModelID(model.name)
                if seenIDs.insert(id).inserted {
                    ids.append(id)
                }
            }

            guard let nextPageToken = normalizedPageToken(response.nextPageToken),
                  nextPageToken != pageToken else {
                break
            }
            pageToken = nextPageToken
        }

        return ids
    }

    private func serverlessModelsURL(pageToken: String?) throws -> URL {
        guard var components = URLComponents(
            string: "\(modelsBaseURLRoot)/v1/accounts/fireworks/models"
        ) else {
            throw LLMError.invalidRequest(message: "Invalid Fireworks models URL.")
        }

        var queryItems = [
            URLQueryItem(name: "filter", value: "supports_serverless=true"),
            URLQueryItem(name: "pageSize", value: "200")
        ]
        if let pageToken = normalizedPageToken(pageToken) {
            queryItems.append(URLQueryItem(name: "pageToken", value: pageToken))
        }
        components.queryItems = queryItems

        guard let url = components.url else {
            throw LLMError.invalidRequest(message: "Invalid Fireworks models URL.")
        }
        return url
    }

    private func normalizedServerlessCatalogModelID(_ rawID: String) -> String {
        let trimmed = rawID.trimmed
        let lower = trimmed.lowercased()
        let prefix = "accounts/fireworks/models/"

        if lower.hasPrefix(prefix) {
            let suffix = String(lower.dropFirst(prefix.count))
            // Shortening an ID that is cataloged only in full would lose its record.
            let isCatalogedOnlyInFull = ModelCatalog.entry(for: lower, provider: .fireworks) != nil
                && ModelCatalog.entry(for: "fireworks/\(suffix)", provider: .fireworks) == nil
            if isCatalogedOnlyInFull
                || suffix == "deepseek-v4-pro"
                || suffix == "deepseek-v4-pro-0813"
                || suffix == "deepseek-v4-flash-0731"
                || suffix == "deepseek-v4p1-flash"
                || suffix == "deepseek-v4p1-flash-1017"
                || suffix == "deepseek-v4p1-flash-1214"
                || suffix == "muse-spark-open"
                || suffix == "qwen3p8-2p4t-a95b"
                || suffix == "glm-5p3"
                || suffix == "glm-5p3-flash"
                || suffix == "minimax-m3"
                || suffix == "minimax-m3p1-flash"
                || suffix == "kimi-k2p7-code"
                || suffix == "nemotron-3-5-lightning" {
                return "accounts/fireworks/models/\(suffix)"
            }
            return "fireworks/\(suffix)"
        }

        return trimmed
    }

    private func normalizedPageToken(_ pageToken: String?) -> String? {
        pageToken?.trimmedNonEmpty
    }

    private func makeModelInfo(id: String) -> ModelInfo {
        if ModelCatalog.entry(for: id, provider: .fireworks) != nil {
            return ModelCatalog.modelInfo(for: id, provider: .fireworks)
        }
        return Self.fireworksFallbackModelInfo(id: id, canonical: fireworksCanonicalModelID(id))
    }

    /// Capability/window/name table for serverless models the API returns that are not
    /// in the curated `ModelCatalog`. Keyed by canonical Fireworks model id; the lookup
    /// is single-valued (each id canonicalizes to exactly one key), so a dictionary is
    /// equivalent to the previous ordered if/else ladder. Pinned by FireworksFallbackModelInfoTests.
    static func fireworksFallbackModelInfo(id: String, canonical: String?) -> ModelInfo {
        var caps: ModelCapability = [.streaming, .toolCalling]
        var reasoningConfig: ModelReasoningConfig?
        var contextWindow = 128_000
        var name = id

        if let canonical, let spec = fireworksFallbackSpecs[canonical] {
            caps.formUnion(spec.extraCapabilities)
            if spec.reasoning {
                caps.insert(.reasoning)
                reasoningConfig = ModelReasoningConfig(type: .effort, defaultEffort: .medium)
            }
            if let window = spec.contextWindow { contextWindow = window }
            if let specName = spec.name { name = specName }
        }

        return ModelInfo(
            id: id,
            name: name,
            capabilities: caps,
            contextWindow: contextWindow,
            reasoningConfig: reasoningConfig
        )
    }

    private struct FireworksFallbackSpec {
        var name: String?
        var contextWindow: Int?
        var extraCapabilities: ModelCapability = []
        var reasoning: Bool = false
    }

    private static let fireworksFallbackSpecs: [String: FireworksFallbackSpec] = [
        "qwen3-omni-30b-a3b-instruct": FireworksFallbackSpec(extraCapabilities: [.vision, .audio]),
        "qwen3-omni-30b-a3b-thinking": FireworksFallbackSpec(extraCapabilities: [.vision, .audio]),
        "qwen3-asr-4b": FireworksFallbackSpec(extraCapabilities: [.audio]),
        "qwen3-asr-0.6b": FireworksFallbackSpec(extraCapabilities: [.audio]),
        "qwen3p6-plus": FireworksFallbackSpec(name: "Qwen3.6 Plus", contextWindow: 128_000, extraCapabilities: [.vision]),
        "deepseek-v3p2": FireworksFallbackSpec(name: "DeepSeek V3.2", contextWindow: 163_800),
        "kimi-k2-instruct-0905": FireworksFallbackSpec(name: "Kimi K2 Instruct 0905", contextWindow: 262_100),
        "kimi-k3": FireworksFallbackSpec(
            name: "Kimi K3",
            contextWindow: 1_048_576,
            extraCapabilities: [.vision],
            reasoning: true
        ),
        "kimi-k3-fast": FireworksFallbackSpec(
            name: "Kimi K3 Fast",
            contextWindow: 1_048_576,
            extraCapabilities: [.vision],
            reasoning: true
        ),
        "kimi-k3p1-pro": FireworksFallbackSpec(
            name: "Kimi K3.1 Pro",
            contextWindow: 1_048_576,
            extraCapabilities: [.vision],
            reasoning: true
        ),
        "kimi-k2p7-code": FireworksFallbackSpec(name: "Kimi K2.7 Code", contextWindow: 262_144, extraCapabilities: [.vision], reasoning: true),
        "kimi-k2p7-code-fast": FireworksFallbackSpec(name: "Kimi K2.7 Code Fast", contextWindow: 262_144, extraCapabilities: [.vision], reasoning: true),
        "kimi-k2p6": FireworksFallbackSpec(name: "Kimi K2.6", contextWindow: 262_100, extraCapabilities: [.vision], reasoning: true),
        "kimi-k2p5": FireworksFallbackSpec(name: "Kimi K2.5", contextWindow: 262_100, extraCapabilities: [.vision], reasoning: true),
        "qwen3-235b-a22b": FireworksFallbackSpec(name: "Qwen3 235B A22B", contextWindow: 131_100),
        "qwen3p8-27b": FireworksFallbackSpec(name: "Qwen3.8 27B", contextWindow: 262_144, extraCapabilities: [.vision], reasoning: true),
        "qwen3-8b": FireworksFallbackSpec(name: "Qwen3 8B", contextWindow: 40_960),
        "llama-v3p3-70b-instruct": FireworksFallbackSpec(name: "Llama 3.3 70B Instruct", contextWindow: 131_072),
        "minimax-m3": FireworksFallbackSpec(name: "MiniMax M3", contextWindow: 1_048_576, reasoning: true),
        "minimax-m3p1-flash": FireworksFallbackSpec(
            name: "MiniMax M3.1 Flash",
            contextWindow: 1_040_000,
            extraCapabilities: [.vision],
            reasoning: true
        ),
        "minimax-m2p7": FireworksFallbackSpec(name: "MiniMax M2.7", contextWindow: 196_608, reasoning: true),
        "minimax-m2p5": FireworksFallbackSpec(name: "MiniMax M2.5", contextWindow: 196_600, reasoning: true),
        "minimax-m2p1": FireworksFallbackSpec(name: "MiniMax M2.1", contextWindow: 204_800, reasoning: true),
        "minimax-m2": FireworksFallbackSpec(name: "MiniMax M2", contextWindow: 196_600, reasoning: true),
        "glm-5p3": FireworksFallbackSpec(name: "GLM-5.3", contextWindow: 1_048_576, reasoning: true),
        "glm-5p3-fast": FireworksFallbackSpec(name: "GLM-5.3 Fast", contextWindow: 1_048_576, reasoning: true),
        "glm-5p3-flash": FireworksFallbackSpec(
            name: "GLM-5.3-Flash",
            contextWindow: 1_040_000,
            extraCapabilities: [.vision],
            reasoning: true
        ),
        "glm-5p2": FireworksFallbackSpec(name: "GLM-5.2", contextWindow: 1_040_384, reasoning: true),
        "glm-5p1": FireworksFallbackSpec(name: "GLM-5.1", contextWindow: 202_752, reasoning: true),
        "glm-5": FireworksFallbackSpec(name: "GLM-5", contextWindow: 202_800, reasoning: true),
        "glm-4p7": FireworksFallbackSpec(name: "GLM-4.7", contextWindow: 202_800, reasoning: true),
        "deepseek-v4-flash-0731": FireworksFallbackSpec(name: "DeepSeek V4 Flash 0731", contextWindow: 1_040_000, reasoning: true),
        "deepseek-v4p1-flash": FireworksFallbackSpec(
            name: "DeepSeek V4.1 Flash",
            contextWindow: 1_040_000,
            extraCapabilities: [.vision],
            reasoning: true
        ),
        "deepseek-v4p1-flash-1017": FireworksFallbackSpec(
            name: "DeepSeek V4.1 Flash 1017",
            contextWindow: 1_040_000,
            extraCapabilities: [.vision],
            reasoning: true
        ),
        "deepseek-v4p1-flash-1214": FireworksFallbackSpec(
            name: "DeepSeek V4.1 Flash 1214",
            contextWindow: 1_048_576,
            extraCapabilities: [.vision],
            reasoning: true
        ),
        "muse-spark-open": FireworksFallbackSpec(
            name: "Muse Spark Open",
            contextWindow: 1_048_576,
            extraCapabilities: [.vision],
            reasoning: true
        ),
        "nemotron-3-5-lightning": FireworksFallbackSpec(name: "Nemotron 3.5 Lightning", contextWindow: 1_000_000, reasoning: true),
        "nemotron-3-ultra-nvfp4": FireworksFallbackSpec(name: "Nemotron 3 Ultra NVFP4", contextWindow: 1_000_000, reasoning: true),
    ]
}

private struct FireworksModelsListResponse: Decodable {
    let models: [FireworksCatalogModel]
    let nextPageToken: String?
}

private struct FireworksCatalogModel: Decodable {
    let name: String
}
