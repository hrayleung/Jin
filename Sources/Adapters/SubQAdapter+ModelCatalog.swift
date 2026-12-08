import Foundation

extension SubQAdapter {
    func validateAPIKey(_ key: String) async throws -> Bool {
        let request = makeGETRequest(
            url: try validatedURL("\(baseURL)/models"),
            apiKey: key,
            includeUserAgent: false
        )

        do {
            _ = try await networkManager.sendRequest(request)
            return true
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            return false
        }
    }

    func fetchAvailableModels() async throws -> [ModelInfo] {
        let request = makeGETRequest(
            url: try validatedURL("\(baseURL)/models"),
            apiKey: apiKey,
            includeUserAgent: false
        )

        let (data, _) = try await networkManager.sendRequest(request)
        let response = try JSONDecoder().decode(SubQModelsResponse.self, from: data)

        return response.data
            .filter { !Self.isDecisionOnlyModel($0.id) }
            .map { $0.modelInfo() }
    }

    static func isDecisionOnlyModel(_ modelID: String) -> Bool {
        modelID.lowercased().hasPrefix("subq-snap")
    }
}

private struct SubQModelsResponse: Decodable {
    let data: [SubQModelEntry]
}

private struct SubQModelEntry: Decodable {
    let id: String
    let name: String?

    func modelInfo() -> ModelInfo {
        if let catalogEntry = ModelCatalog.entry(for: id, provider: .subq) {
            return ModelInfo(
                id: id,
                name: name ?? catalogEntry.displayName,
                capabilities: catalogEntry.capabilities,
                contextWindow: catalogEntry.contextWindow,
                maxOutputTokens: catalogEntry.maxOutputTokens,
                reasoningConfig: catalogEntry.reasoningConfig
            )
        }

        return ModelInfo(
            id: id,
            name: name ?? id,
            capabilities: [.streaming, .toolCalling, .vision, .nativePDF, .reasoning],
            contextWindow: 4_194_304,
            maxOutputTokens: nil,
            reasoningConfig: ModelReasoningConfig(
                type: .effort,
                defaultEffort: .high,
                supportedEfforts: [.low, .high, .max]
            )
        )
    }
}
