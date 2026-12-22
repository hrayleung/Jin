import XCTest
@testable import Jin

final class StreamingResponseAccumulatorTests: XCTestCase {
    func testSnapshotBuildsAssistantPartsInStreamOrderAndTagsThinkingProvider() throws {
        var accumulator = StreamingResponseAccumulator(providerType: .anthropic)

        accumulator.appendTextDelta("Hel")
        accumulator.appendTextDelta("lo")
        accumulator.appendThinkingDelta(.thinking(textDelta: "think", signature: "sig_1"))
        accumulator.appendThinkingDelta(.thinking(textDelta: "ing", signature: "sig_1"))
        accumulator.appendThinkingDelta(.redacted(data: "redacted", id: nil))

        let snapshot = accumulator.snapshot()

        XCTAssertTrue(snapshot.hasRenderableAssistantContent)
        XCTAssertEqual(snapshot.assistantParts.count, 3)

        guard case .text(let text) = snapshot.assistantParts[0] else {
            return XCTFail("Expected text content part")
        }
        XCTAssertEqual(text, "Hello")

        guard case .thinking(let thinking) = snapshot.assistantParts[1] else {
            return XCTFail("Expected thinking content part")
        }
        XCTAssertEqual(thinking.text, "thinking")
        XCTAssertEqual(thinking.signature, "sig_1")
        XCTAssertEqual(thinking.provider, ProviderType.anthropic.rawValue)

        guard case .redactedThinking(let redacted) = snapshot.assistantParts[2] else {
            return XCTFail("Expected redacted thinking content part")
        }
        XCTAssertEqual(redacted.data, "redacted")
        XCTAssertEqual(redacted.provider, ProviderType.anthropic.rawValue)
        XCTAssertNil(redacted.id)
    }

    /// Claude can send two thinking blocks in a row. Each needs its own signature on the next
    /// request. These are the deltas the Anthropic stream parser emits for them.
    func testSnapshotKeepsBackToBackSignedThinkingBlocksApart() {
        var accumulator = StreamingResponseAccumulator(providerType: .anthropic)
        for (text, signature) in [("First.", "sig_1"), ("Second.", "sig_2")] {
            accumulator.appendThinkingDelta(.thinking(textDelta: "", signature: ""))
            accumulator.appendThinkingDelta(.thinking(textDelta: text, signature: ""))
            accumulator.appendThinkingDelta(.thinking(textDelta: "", signature: signature))
        }
        // A block with hidden thinking has a signature but no text.
        accumulator.appendThinkingDelta(.thinking(textDelta: "", signature: ""))
        accumulator.appendThinkingDelta(.thinking(textDelta: "", signature: "sig_3"))

        let blocks = accumulator.snapshot().assistantParts.compactMap { part -> [String?]? in
            guard case .thinking(let block) = part else { return nil }
            return [block.text, block.signature]
        }
        XCTAssertEqual(blocks, [["First.", "sig_1"], ["Second.", "sig_2"], ["", "sig_3"]])
    }

    func testSnapshotPreservesMetaEncryptedReasoningItemID() {
        var accumulator = StreamingResponseAccumulator(providerType: .meta)
        accumulator.appendThinkingDelta(.redacted(data: "enc_blob_abc", id: "rs_123"))

        let snapshot = accumulator.snapshot()
        guard case .redactedThinking(let redacted) = snapshot.assistantParts.first else {
            return XCTFail("Expected redacted thinking")
        }
        XCTAssertEqual(redacted.data, "enc_blob_abc")
        XCTAssertEqual(redacted.id, "rs_123")
        XCTAssertEqual(redacted.provider, ProviderType.meta.rawValue)
    }

    func testSnapshotMergesToolCallsAndKeepsToolOnlyOutputNonRenderable() throws {
        var accumulator = StreamingResponseAccumulator()
        accumulator.upsertToolCall(
            ToolCall(
                id: "call_1",
                name: "",
                arguments: ["query": AnyCodable("swift")],
                signature: "sig_old",
                providerContext: ["thread": "a"]
            )
        )
        accumulator.upsertToolCall(
            ToolCall(
                id: "call_1",
                name: "search",
                arguments: ["limit": AnyCodable(3)],
                signature: nil,
                providerContext: ["turn": "b"]
            )
        )

        let snapshot = accumulator.snapshot()
        let call = try XCTUnwrap(snapshot.toolCalls.first)

        XCTAssertFalse(snapshot.hasRenderableAssistantContent)
        XCTAssertEqual(snapshot.toolCalls.count, 1)
        XCTAssertEqual(call.name, "search")
        XCTAssertEqual(call.arguments["query"]?.value as? String, "swift")
        XCTAssertEqual(call.arguments["limit"]?.value as? Int, 3)
        XCTAssertEqual(call.signature, "sig_old")
        XCTAssertEqual(call.providerContext?["thread"], "a")
        XCTAssertEqual(call.providerContext?["turn"], "b")
    }

    func testSnapshotMarksActivityOnlyOutputRenderable() {
        var accumulator = StreamingResponseAccumulator()
        XCTAssertFalse(accumulator.snapshot().hasRenderableAssistantContent)

        accumulator.upsertSearchActivity(
            SearchActivity(id: "search_1", type: "search", status: .completed)
        )

        let snapshot = accumulator.snapshot()
        XCTAssertTrue(snapshot.hasRenderableAssistantContent)
        XCTAssertEqual(snapshot.searchActivities.count, 1)
    }
}
