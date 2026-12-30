import XCTest
@testable import Jin

/// Expected requests follow `packages/ai/src/images/openai-images.ts` in can1357/oh-my-pi.
final class OMPPassGrokImageTests: XCTestCase {
    private typealias Answer = FakeStencilCloud.Answer
    private static let image = Answer.json(#"{"data": [{"b64_json": "iVBORw==", "mime_type": "image/png"}]}"#)

    private func photo(width: Int, height: Int) -> ContentPart {
        .image(ImageContent(mimeType: "image/png", data: GLBFixture.png(width: width, height: height)))
    }

    private func ask(
        _ cloud: FakeStencilCloud,
        _ messages: [Message],
        modelID: String = "xai/grok-imagine-image-2.0",
        controls: XAIImageGenerationControls? = nil
    ) async throws -> [ContentPart] {
        let adapter = OMPPassAdapter(
            providerConfig: ProviderConfig(id: "omp", name: "omp pass", type: .ompPass, baseURL: cloud.origin),
            apiKey: "sk-omp-test",
            networkManager: cloud.networkManager
        )
        let stream = try await adapter.sendMessage(
            messages: messages, modelID: modelID, controls: GenerationControls(xaiImageGeneration: controls), tools: [], streaming: true
        )
        var parts: [ContentPart] = []
        for try await case .contentDelta(let part) in stream { parts.append(part) }
        return parts
    }

    func testAPromptBecomesOneSquareImageByDefault() async throws {
        let cloud = FakeStencilCloud { _ in Self.image }
        let parts = try await ask(cloud, [Message(role: .user, content: [.text("A lighthouse")])])
        guard case .image(let image)? = parts.first else { return XCTFail("\(parts)") }
        XCTAssertEqual(image.mimeType, "image/png")
        XCTAssertEqual(image.data, Data(base64Encoded: "iVBORw=="))

        let request = try XCTUnwrap(cloud.requests.first)
        XCTAssertEqual(request.route, "POST /v1/images/generations")
        XCTAssertEqual(request.headers["Authorization"], "Bearer sk-omp-test")
        XCTAssertTrue(request.headers["X-Stencil-Client"]?.hasPrefix("Jin/") == true)
        XCTAssertEqual(request.json, [
            "model": .string("xai/grok-imagine-image-2.0"), "prompt": .string("A lighthouse"), "n": .number(1),
            "aspect_ratio": .string("1:1"), "resolution": .string("1k"), "response_format": .string("b64_json"),
        ])
    }

    func testOnlyTheNewerModelTakesQualityAndResolution() async throws {
        let controls = XAIImageGenerationControls(count: 3, aspectRatio: .ratio16x9, resolution: .res2k, quality: .low)
        for (model, resolution, quality) in [
            ("xai/grok-imagine-image-2.0", "2k", JSONValue.string("low")), ("xai/grok-imagine-image", "1k", nil),
        ] {
            let cloud = FakeStencilCloud { _ in Self.image }
            _ = try await ask(cloud, [Message(role: .user, content: [.text("A lighthouse")])], modelID: model, controls: controls)
            let body = try XCTUnwrap(cloud.requests.first?.json)
            XCTAssertEqual(body["n"], .number(3))
            XCTAssertEqual(body["aspect_ratio"], .string("16:9"))
            XCTAssertEqual(body["resolution"], .string(resolution), model)
            XCTAssertEqual(body["quality"], quality, model)
        }
    }

    func testPhotosAreEditedInTheirOwnShape() async throws {
        let cloud = FakeStencilCloud { _ in Self.image }
        _ = try await ask(cloud, [
            Message(role: .user, content: [.text("An unrelated first question")]),
            Message(role: .assistant, content: [photo(width: 5, height: 5)]),
            Message(role: .user, content: [photo(width: 32, height: 18), photo(width: 10, height: 10), .text("Put them together")]),
        ])
        let request = try XCTUnwrap(cloud.requests.first)
        XCTAssertEqual(request.route, "POST /v1/images/edits")
        XCTAssertEqual(request.json?["aspect_ratio"], .string("16:9"))
        XCTAssertEqual(request.json?["prompt"], .string("Put them together"), "New photos start afresh")
        let links = (request.json?["images"]?.arrayValue ?? []).compactMap { $0.objectValue?["image_url"]?.stringValue }
        XCTAssertEqual(links.count, 2, "Only the photos of this message")
        XCTAssertTrue(links.allSatisfy { $0.hasPrefix("data:image/png;base64,") })
    }

    func testAFollowUpEditsTheLatestImage() async throws {
        let cloud = FakeStencilCloud { _ in Self.image }
        _ = try await ask(cloud, [
            Message(role: .user, content: [.text("A lighthouse")]),
            Message(role: .assistant, content: [photo(width: 9, height: 16)]),
            Message(role: .user, content: [.text("Make it night")]),
        ])
        let request = try XCTUnwrap(cloud.requests.first)
        XCTAssertEqual(request.route, "POST /v1/images/edits")
        XCTAssertEqual(request.json?["images"]?.arrayValue?.count, 1)
        XCTAssertEqual(request.json?["aspect_ratio"], .string("9:16"))
        let prompt = request.json?["prompt"]?.stringValue ?? ""
        XCTAssertTrue(prompt.contains("A lighthouse") && prompt.contains("Make it night"), prompt)
    }

    func testEditsFallBackToTheGenerationRouteOnlyWhenTheirsIsMissing() async throws {
        let messages = [Message(role: .user, content: [photo(width: 4, height: 4), .text("Brighter")])]
        let older = FakeStencilCloud { $0.url.path.hasSuffix("edits") ? .json("{}", status: 404) : Self.image }
        let parts = try await ask(older, messages)
        XCTAssertEqual(parts.count, 1)
        XCTAssertEqual(older.requests.map(\.route), ["POST /v1/images/edits", "POST /v1/images/generations"])
        XCTAssertEqual(older.requests[0].json, older.requests[1].json)

        let refusing = FakeStencilCloud { _ in .json(#"{"error": {"type": "plan_limit", "message": "Limit reached."}}"#, status: 429) }
        do {
            _ = try await ask(refusing, messages)
            XCTFail("Refused")
        } catch {
            XCTAssertTrue(error.localizedDescription.hasPrefix("Limit reached."), error.localizedDescription)
        }
        XCTAssertEqual(refusing.requests.count, 1)
    }

    func testTooManyPhotosNeverLeaveTheMac() async {
        let cloud = FakeStencilCloud { _ in Self.image }
        let photos = (1...6).map { _ in photo(width: 2, height: 2) }
        do {
            _ = try await ask(cloud, [Message(role: .user, content: photos + [.text("Collage")])])
            XCTFail("Cloud takes five")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("at most 5"), error.localizedDescription)
        }
        XCTAssertEqual(cloud.requests.count, 0)
    }

    func testClosestRatios() {
        XCTAssertEqual(XAIAspectRatio.closest(to: CGSize(width: 4032, height: 3024)), .ratio4x3)
        XCTAssertEqual(XAIAspectRatio.closest(to: CGSize(width: 1080, height: 1920)), .ratio9x16)
        XCTAssertEqual(XAIAspectRatio.closest(to: CGSize(width: 1000, height: 1010)), .ratio1x1)
        XCTAssertEqual(XAIAspectRatio.closest(to: CGSize(width: 9000, height: 100)), .ratio5x2)
        XCTAssertNil(XAIAspectRatio.closest(to: .zero))
    }

    func testOnlyGrokImageModelsUseTheImageAPI() {
        XCTAssertEqual(OMPPassModelSupport.grokImageModelID("xai/grok-imagine-image-2.0"), "grok-imagine-image-2.0")
        XCTAssertEqual(OMPPassModelSupport.grokImageModelID("XAI/Grok-Imagine-Image"), "grok-imagine-image")
        XCTAssertNil(OMPPassModelSupport.grokImageModelID("xai/grok-4.7"))
        XCTAssertNil(OMPPassModelSupport.grokImageModelID("grok-imagine-image"), "Without the prefix it is another provider's")
        XCTAssertNil(OMPPassModelSupport.grokImageModelID("fal/flux/schnell"))
    }
}
