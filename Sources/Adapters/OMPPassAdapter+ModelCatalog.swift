import Foundation

extension OMPPassAdapter {
    private struct StencilModelsResponse: Decodable {
        let data: [StencilModelRecord]
    }

    struct StencilListPrice: Decodable {
        let input: Double?
        let output: Double?
        let cacheRead: Double?
        let cacheWrite: Double?
    }

    struct StencilModelRecord: Decodable {
        let id: String
        let name: String?
        let contextWindow: Int?
        let capabilities: [String]?
        let available: Bool?
        let listPrice: StencilListPrice?
    }

    func validateAPIKey(_ key: String) async throws -> Bool {
        let trimmedKey = key.trimmed
        guard !trimmedKey.isEmpty else { return false }

        let url = try validatedURL("\(v1BaseURL)/models")
        return await validateAPIKeyViaGET(
            url: url,
            apiKey: trimmedKey,
            networkManager: networkManager,
            additionalHeaders: Self.outboundHeaders(
                fallbackSessionID: OMPPassRequestSupport.keyValidationSessionID
            )
        )
    }

    func fetchAvailableModels() async throws -> [ModelInfo] {
        let url = try validatedURL("\(v1BaseURL)/models")
        let request = makeGETRequest(
            url: url,
            apiKey: apiKey,
            additionalHeaders: Self.outboundHeaders()
        )
        let (data, _) = try await networkManager.sendRequest(request)
        let response = try JSONDecoder().decode(StencilModelsResponse.self, from: data)

        var seen = Set<String>()
        var models: [ModelInfo] = []
        models.reserveCapacity(response.data.count)

        for record in response.data {
            guard let mapped = Self.mapDiscoveredModel(record) else { continue }
            let key = mapped.id.lowercased()
            guard seen.insert(key).inserted else { continue }
            models.append(mapped)
        }

        // Cloud serves Grok Imagine without listing it, so omp adds it to every listing that isn't empty, as here.
        guard !models.isEmpty else { return [] }
        let unlisted = ModelCatalog.seededModels(for: .ompPass)
            .filter { OMPPassModelSupport.grokImageModelID($0.id) != nil && !seen.contains($0.id) }
        return models + unlisted
    }

    /// Maps one `GET /v1/models` row using Stencil Cloud's discovery contract
    /// (`packages/catalog/src/provider-models/stencil.ts`):
    /// - Rows with `available == false`, `/v1/systemone` judges (`jev-*`), or an explicit
    ///   `capabilities` list without `"streaming"` (e.g. `stencil/whiskers-1.0.0`) are skipped.
    /// - `contextWindow` prefers Cloud's positive integer over the bundled catalog entry.
    /// - `maxOutputTokens` is clamped so a vendor's output budget never exceeds the window
    ///   Cloud admits for the pass.
    /// - `"fast"` and `"ultrafast"` capabilities populate `catalogMetadata.supportedServiceTiers`
    ///   (`.priority` and `.ultrafast` respectively), and are revoked when absent on refresh.
    static func mapDiscoveredModel(_ record: StencilModelRecord) -> ModelInfo? {
        let id = record.id.trimmed
        guard !id.isEmpty else { return nil }
        guard record.available != false else { return nil }

        let lowerID = id.lowercased()
        guard !lowerID.hasPrefix("jev-") else { return nil }

        let catalogEntry = ModelCatalog.entry(for: id, provider: .ompPass)
        let displayName = record.name?.trimmedNonEmpty ?? catalogEntry?.displayName ?? id

        let capabilities: ModelCapability
        let supportedServiceTiers: [OpenAIServiceTier]
        if let rawCapabilities = record.capabilities {
            let capSet = Set(rawCapabilities.map { $0.trimmedLowercased })
            guard capSet.contains("streaming") else { return nil }

            var resolved: ModelCapability = [.streaming]
            if capSet.contains("tools") {
                resolved.insert(.toolCalling)
            }
            if capSet.contains("vision") {
                resolved.insert(.vision)
            }
            if capSet.contains("audio") {
                resolved.insert(.audio)
            }
            if capSet.contains("reasoning") {
                resolved.insert(.reasoning)
            }
            if record.listPrice?.cacheRead != nil
                || catalogEntry?.capabilities.contains(.promptCaching) == true {
                resolved.insert(.promptCaching)
            }
            capabilities = resolved

            var tiers: [OpenAIServiceTier] = []
            if capSet.contains("fast") {
                tiers.append(.priority)
            }
            if capSet.contains("ultrafast") {
                tiers.append(.ultrafast)
            }
            supportedServiceTiers = tiers
        } else {
            capabilities = catalogEntry?.capabilities ?? [.streaming, .toolCalling]
            supportedServiceTiers = []
        }

        let contextWindow: Int = {
            if let reported = record.contextWindow, reported > 0 {
                return reported
            }
            return catalogEntry?.contextWindow ?? 128_000
        }()

        let maxOutputTokens: Int? = {
            guard let bundledMax = catalogEntry?.maxOutputTokens, bundledMax > 0 else {
                return nil
            }
            return min(bundledMax, contextWindow)
        }()

        let reasoningConfig: ModelReasoningConfig? = {
            guard capabilities.contains(.reasoning) else { return nil }
            return catalogEntry?.reasoningConfig
                ?? ModelCapabilityRegistry.defaultReasoningConfig(for: .ompPass, modelID: id)
                ?? ModelReasoningConfig(type: .effort, defaultEffort: .medium)
        }()

        let metadata: ModelCatalogMetadata? = supportedServiceTiers.isEmpty
            ? nil
            : ModelCatalogMetadata(supportedServiceTiers: supportedServiceTiers)

        return ModelInfo(
            id: id,
            name: displayName,
            capabilities: capabilities,
            contextWindow: contextWindow,
            maxOutputTokens: maxOutputTokens,
            reasoningConfig: reasoningConfig,
            catalogMetadata: metadata,
            isEnabled: true
        )
    }
}
