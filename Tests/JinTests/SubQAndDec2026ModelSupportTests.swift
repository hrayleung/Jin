import XCTest
@testable import Jin

final class SubQAndDec2026ModelSupportTests: XCTestCase {

    // MARK: - SubQ Provider & Catalog

    func testSubQProviderRegistrationAndCatalog() throws {
        XCTAssertEqual(ProviderType.subq.displayName, "SubQ")
        XCTAssertEqual(ProviderType.subq.defaultBaseURL, "https://api.subq.ai/v1")
        XCTAssertTrue(ProviderType.subq.supportsNativePDFUpload)
        XCTAssertEqual(LobeProviderIconCatalog.defaultIconID(for: .subq), "SubQ")
        XCTAssertTrue(
            ChatModelCapabilitySupport.adapterCanSendNativePDF(
                providerType: .subq,
                modelID: "subq-savant-1.4"
            )
        )

        let seed = DefaultProviderSeeds.subq
        XCTAssertEqual(seed.id, "subq")
        XCTAssertEqual(seed.type, .subq)
        XCTAssertEqual(seed.baseURL, "https://api.subq.ai/v1")
        XCTAssertEqual(seed.models.map(\.id), ["subq-savant-1.4", "subq-savant-latest"])

        for id in ["subq-savant-1.4", "subq-savant-latest"] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .subq), id)
            XCTAssertEqual(entry.contextWindow, 4_194_304, id)
            XCTAssertEqual(entry.maxOutputTokens, 4_194_304, id)
            XCTAssertTrue(entry.capabilities.contains(.streaming), id)
            XCTAssertTrue(entry.capabilities.contains(.toolCalling), id)
            XCTAssertTrue(entry.capabilities.contains(.vision), id)
            XCTAssertTrue(entry.capabilities.contains(.nativePDF), id)
            XCTAssertTrue(entry.capabilities.contains(.reasoning), id)
            XCTAssertTrue(entry.capabilities.contains(.promptCaching), id)
            XCTAssertEqual(entry.reasoningConfig?.type, .effort, id)
            XCTAssertEqual(entry.reasoningConfig?.defaultEffort, .high, id)
            XCTAssertEqual(entry.reasoningConfig?.supportedEfforts, [.low, .high, .max], id)
            XCTAssertFalse(
                ModelSettingsResolver.defaultReasoningCanDisable(for: .subq, modelID: id),
                id
            )
            XCTAssertEqual(
                ModelCapabilityRegistry.supportedReasoningEfforts(for: .subq, modelID: id),
                [.low, .high, .max],
                id
            )
        }
    }

    func testSubQAdapterBuildRequestOmitsTemperatureMapsEffortAndEncodesPDF() async throws {
        let config = ProviderConfig(
            id: "subq",
            name: "SubQ",
            type: .subq,
            apiKey: "subq-test-key",
            baseURL: "https://api.subq.ai/v1"
        )
        let adapter = SubQAdapter(providerConfig: config, apiKey: "subq-test-key")

        let pdfData = Data("%PDF-1.4 test".utf8)
        let message = Message(
            role: .user,
            content: [
                .text("Summarize this PDF"),
                .file(FileContent(mimeType: "application/pdf", filename: "doc.pdf", data: pdfData))
            ]
        )

        var controls = GenerationControls(
            temperature: 0.3,
            maxTokens: 2048,
            topP: 0.9,
            reasoning: ReasoningControls(enabled: true, effort: .max)
        )
        controls.pdfProcessingMode = .native

        let request = try await adapter.buildRequest(
            messages: [message],
            modelID: "subq-savant-1.4",
            controls: controls,
            tools: [],
            streaming: true
        )

        XCTAssertEqual(request.url?.absoluteString, "https://api.subq.ai/v1/chat/completions")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer subq-test-key")

        let body = try XCTUnwrap(
            JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any]
        )
        XCTAssertEqual(body["model"] as? String, "subq-savant-1.4")
        XCTAssertEqual(body["stream"] as? Bool, true)
        XCTAssertNil(body["temperature"], "SubQ Savant fixes temperature at 1 and rejects other values")
        XCTAssertEqual(body["top_p"] as? Double, 0.9)
        XCTAssertEqual(body["max_tokens"] as? Int, 2048)
        XCTAssertEqual(body["reasoning_effort"] as? String, "max")

        let messages = try XCTUnwrap(body["messages"] as? [[String: Any]])
        let content = try XCTUnwrap(messages.first?["content"] as? [[String: Any]])
        let filePart = try XCTUnwrap(content.first(where: { ($0["type"] as? String) == "file" }))
        let fileObj = try XCTUnwrap(filePart["file"] as? [String: Any])
        XCTAssertEqual(fileObj["filename"] as? String, "doc.pdf")
        XCTAssertEqual(
            fileObj["file_data"] as? String,
            "data:application/pdf;base64,\(pdfData.base64EncodedString())"
        )

        // Disabled reasoning must not send `"none"`.
        let disabledRequest = try await adapter.buildRequest(
            messages: [Message(role: .user, content: [.text("hi")])],
            modelID: "subq-savant-1.4",
            controls: GenerationControls(reasoning: ReasoningControls(enabled: false, effort: ReasoningEffort.none)),
            tools: [],
            streaming: false
        )
        let disabledBody = try XCTUnwrap(
            JSONSerialization.jsonObject(with: try XCTUnwrap(disabledRequest.httpBody)) as? [String: Any]
        )
        XCTAssertNil(disabledBody["reasoning_effort"])
    }

    // MARK: - December 4-8, 2026 Models

    func testOpenRouterDec2026Models() throws {
        for id in ["qwen/qwen4-35b-a3b", "qwen/qwen4-35b-a3b:tee"] {
            let entry = try XCTUnwrap(ModelCatalog.entry(for: id, provider: .openrouter), id)
            XCTAssertEqual(entry.contextWindow, 1_048_576, id)
            XCTAssertEqual(entry.maxOutputTokens, 65_536, id)
            XCTAssertTrue(entry.capabilities.contains(.streaming), id)
            XCTAssertTrue(entry.capabilities.contains(.toolCalling), id)
            XCTAssertTrue(entry.capabilities.contains(.vision), id)
            XCTAssertTrue(entry.capabilities.contains(.reasoning), id)
            XCTAssertEqual(entry.reasoningConfig?.supportedEfforts, [.none, .low, .high, .xhigh], id)
        }

        let tinsel = try XCTUnwrap(ModelCatalog.entry(for: "stealth/tinsel-alpha", provider: .openrouter))
        XCTAssertEqual(tinsel.contextWindow, 1_048_576)
        XCTAssertEqual(tinsel.maxOutputTokens, 943_718)
        XCTAssertTrue(tinsel.capabilities.contains(.vision))
        XCTAssertTrue(tinsel.capabilities.contains(.audio))
        XCTAssertTrue(tinsel.capabilities.contains(.reasoning))
        XCTAssertEqual(tinsel.reasoningConfig?.defaultEffort, .max)
    }

    func testVercelAIGatewayDec2026Models() throws {
        let qwen = try XCTUnwrap(ModelCatalog.entry(for: "alibaba/qwen4-35b-a3b", provider: .vercelAIGateway))
        XCTAssertEqual(qwen.contextWindow, 1_000_000)
        XCTAssertEqual(qwen.maxOutputTokens, 262_144)
        XCTAssertTrue(qwen.capabilities.contains(.vision))
        XCTAssertTrue(qwen.capabilities.contains(.promptCaching))
        XCTAssertEqual(qwen.reasoningConfig?.supportedEfforts, [.none, .low, .high, .xhigh])
        XCTAssertFalse(ModelCapabilityRegistry.supportsTopP(for: .vercelAIGateway, modelID: "alibaba/qwen4-35b-a3b"))

        let tinsel = try XCTUnwrap(ModelCatalog.entry(for: "stealth/tinsel-alpha", provider: .vercelAIGateway))
        XCTAssertEqual(tinsel.contextWindow, 1_048_576)
        XCTAssertEqual(tinsel.maxOutputTokens, 1_048_576)
        XCTAssertTrue(tinsel.capabilities.contains(.vision))
        XCTAssertEqual(tinsel.reasoningConfig?.supportedEfforts, [.max])
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .vercelAIGateway, modelID: "stealth/tinsel-alpha"))
        XCTAssertFalse(ModelCapabilityRegistry.supportsTopP(for: .vercelAIGateway, modelID: "stealth/tinsel-alpha"))
    }

    func testOpenCodeGoSubQSavant14Free() throws {
        let entry = try XCTUnwrap(ModelCatalog.entry(for: "subq-savant-1.4-free", provider: .opencodeGo))
        XCTAssertEqual(entry.contextWindow, 4_194_304)
        XCTAssertEqual(entry.maxOutputTokens, 4_194_304)
        XCTAssertTrue(entry.capabilities.contains(.vision))
        XCTAssertTrue(entry.capabilities.contains(.reasoning))
        XCTAssertTrue(entry.capabilities.contains(.promptCaching))
        XCTAssertFalse(entry.capabilities.contains(.nativePDF))
        XCTAssertEqual(entry.reasoningConfig?.supportedEfforts, [.low, .high, .max])
        XCTAssertTrue(OpenCodeGoAdapter.usesOpenAIResponsesEndpoint("subq-savant-1.4-free"))
        XCTAssertFalse(ModelSettingsResolver.defaultReasoningCanDisable(for: .opencodeGo, modelID: "subq-savant-1.4-free"))
        XCTAssertFalse(
            supportsOpenAIResponsesSamplingParameters(
                modelID: "subq-savant-1.4-free",
                reasoningEnabled: true,
                providerType: .opencodeGo
            )
        )
    }

    func testMorphLLMAndModalQwen435BA3B() throws {
        let morph = try XCTUnwrap(ModelCatalog.entry(for: "morph-qwen4-35b-a3b", provider: .morphllm))
        XCTAssertEqual(morph.contextWindow, 1_048_576)
        XCTAssertEqual(morph.maxOutputTokens, 65_536)
        XCTAssertTrue(morph.capabilities.contains(.streaming))

        let modal = try XCTUnwrap(ModelCatalog.entry(for: "Qwen/Qwen4-35B-A3B", provider: .modal))
        XCTAssertEqual(modal.contextWindow, 1_048_576)
        XCTAssertEqual(modal.maxOutputTokens, 65_536)
        XCTAssertTrue(modal.capabilities.contains(.vision))
        XCTAssertTrue(modal.capabilities.contains(.reasoning))
        XCTAssertEqual(modal.reasoningConfig?.supportedEfforts, [.none, .low, .high, .xhigh])
    }
}
