import XCTest
@testable import Jin

/// The DeepSeek adapter keys image input and thinking controls by exact model ID, separately from the
/// catalog. In the agent-text ablation, every run that added a DeepSeek model had to find and update those
/// lists by hand. This test fails as soon as the adapter and the catalog disagree about a DeepSeek model.
final class DeepSeekAdapterCatalogConsistencyTests: XCTestCase {
    private let records = ModelCatalog.orderedRecords[.deepseek] ?? []

    func testUserImagesAreSentExactlyForCatalogVisionModels() async throws {
        XCTAssertFalse(records.isEmpty)
        let png = try XCTUnwrap(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="))
        for record in records {
            let body = try await requestBody(
                modelID: record.id,
                content: [.text("Describe this."), .image(ImageContent(mimeType: "image/png", data: png))],
                controls: GenerationControls()
            )
            let sentImage = String(decoding: try JSONSerialization.data(withJSONObject: body), as: UTF8.self)
                .contains("image_url")
            XCTAssertEqual(
                sentImage,
                record.capabilities.contains(.vision),
                "\(record.id): the catalog and DeepSeekAdapter disagree about image input"
            )
        }
    }

    func testReasoningEffortIsSentExactlyForCatalogEffortModels() async throws {
        for record in records {
            let body = try await requestBody(
                modelID: record.id,
                content: [.text("hi")],
                controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: .high))
            )
            let effortModel = record.capabilities.contains(.reasoning) && record.reasoningConfig?.type == .effort
            XCTAssertEqual(
                body["reasoning_effort"] != nil,
                effortModel,
                "\(record.id): the catalog and DeepSeekAdapter disagree about reasoning_effort"
            )
            if effortModel {
                XCTAssertEqual((body["thinking"] as? [String: Any])?["type"] as? String, "enabled", record.id)
            }
        }
    }

    func testDeclaredEffortBandsReachTheWire() async throws {
        for record in records {
            guard let band = record.reasoningConfig?.supportedEfforts, record.reasoningConfig?.type == .effort else {
                continue
            }
            for effort in band where effort != .none {
                let body = try await requestBody(
                    modelID: record.id,
                    content: [.text("hi")],
                    controls: GenerationControls(reasoning: ReasoningControls(enabled: true, effort: effort))
                )
                XCTAssertEqual(
                    body["reasoning_effort"] as? String,
                    effort.rawValue,
                    "\(record.id): declares \(effort.rawValue) in its effort band but the adapter sends something else"
                )
            }
        }
    }

    private func requestBody(
        modelID: String,
        content: [ContentPart],
        controls: GenerationControls
    ) async throws -> [String: Any] {
        let config = ProviderConfig(
            id: "deepseek",
            name: "DeepSeek",
            type: .deepseek,
            apiKey: "test-key",
            baseURL: "https://api.deepseek.com/v1"
        )
        let adapter = DeepSeekAdapter(
            providerConfig: config,
            apiKey: "test-key",
            networkManager: NetworkManager(configuration: .ephemeral)
        )
        let request = try await adapter.buildRequest(
            messages: [Message(role: .user, content: content)],
            modelID: modelID,
            controls: controls,
            tools: [],
            streaming: false
        )
        return try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    }
}
