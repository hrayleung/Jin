import JinSearchKernel
import XCTest
@testable import Jin

final class ConversationSearchTextTests: XCTestCase {
    func testKeepsTextQuotesAndFileNames() throws {
        let text = try searchText(of: [
            .text("First part"),
            .quote(QuoteContent(quotedText: "Quoted words")),
            .file(FileContent(mimeType: "application/pdf", filename: "report.pdf", extractedText: "Not this")),
            .text("Last part")
        ])
        XCTAssertEqual(text.string, "First part Quoted words report.pdf Last part")
    }

    func testSkipsThinkingAndMedia() throws {
        let text = try searchText(of: [
            .thinking(ThinkingBlock(text: "Internal reasoning")),
            .redactedThinking(RedactedThinkingBlock(data: "c2VjcmV0")),
            .image(ImageContent(mimeType: "image/png", data: Data(repeating: 0xFF, count: 5_000))),
            .audio(AudioContent(mimeType: "audio/wav", data: Data([1, 2]), title: "Song")),
            .video(VideoContent(mimeType: "video/mp4", url: URL(string: "https://example.com/clip"))),
            .text("Visible text")
        ])
        XCTAssertEqual(text.string, "Visible text")
    }

    func testUnreadableContentAddsNothing() {
        for content in ["", "invalid json", "{}", "[", "[{\"type\":\"text\"}]", "[{\"text\":\"no type\"}]"] {
            XCTAssertEqual(searchText(ofStored: [content]).string, "", content)
        }
    }

    func testMarksOnlyTheLinesThatNeedCare() throws {
        let messages = ["Plain, 中文。\nStep ①\nCafé\nplain", "Mind the gap ⚠️\n\nx\u{0302}", "plain", "⑤"]
        let text = searchText(ofStored: try messages.map {
            String(decoding: try JSONEncoder().encode([ContentPart.text($0)]), as: UTF8.self)
        })
        XCTAssertEqual(text.string, messages.joined(separator: "\n"))
        let special = text.specialLines.map { lines in
            (String(decoding: text.bytes[lines.range], as: UTF8.self), lines.kind)
        }
        XCTAssertEqual(special.map(\.0), ["Step ①\nCafé", "Mind the gap ⚠️", "x\u{0302}", "⑤"])
        XCTAssertEqual(special.map(\.1), [.plainWithoutDigits, .needsFoundation, .needsFoundation, .plainWithoutDigits])
    }

    func testRepairsBrokenText() {
        let broken = Array(#"[{"type":"text","text":"a"#.utf8) + [0xFF, 0xE6] + Array(#"b"}]"#.utf8)
        var text = ConversationSearchText()
        var scratch: [UInt8] = []
        broken.withUnsafeBufferPointer { text.append(storedContent: $0, scratch: &scratch) }
        XCTAssertEqual(text.string, "a\u{FFFD}\u{FFFD}b")
        XCTAssertEqual(text.specialLines, [.init(range: 0..<text.bytes.count, kind: .needsFoundation)])
    }

    func testFindsTheLineAroundAnOffset() {
        let text = searchText(ofStored: [#"[{"type":"text","text":"one\ntwo\n\nfour"}]"#])
        XCTAssertEqual([0, 3, 4, 7, 8, 9, 13].map { text.line(around: $0) }, [0..<3, 0..<3, 4..<7, 4..<7, 8..<8, 9..<13, 9..<13])
    }

    func testLeavesUnusualJSONToTheDecoder() {
        // Valid, but JSONEncoder would not escape a key.
        XCTAssertEqual(searchText(ofStored: [#"[{"type":"text","te\u0078t":"found"}]"#]).string, "found")
    }

    /// The kernel reads the JSON itself, so hold it to what decoding `ContentPart` gives.
    func testKernelAgreesWithTheDecoder() throws {
        let words = [
            "plain", "\"quoted\"", "back\\slash", "a/b", "line\nbreak", "\ttab", "\u{8}\u{C}\u{1}\u{1F}", "中文", "é", "🚀👩🏽‍🚀",
            "\u{2028}", "\\", "\\\"", "[{\"type\":\"text\"}]", "}", "]", ",", ":", "", "\\u0041", "\u{FFFF}", "\u{0}"
        ]
        var generator = SeededGenerator(seed: 2)
        func phrase() -> String {
            (0..<Int.random(in: 0...6, using: &generator)).map { _ in words.randomElement(using: &generator)! }.joined()
        }
        let encoders = [JSONEncoder(), JSONEncoder(), JSONEncoder()]
        encoders[1].outputFormatting = [.prettyPrinted, .sortedKeys]
        encoders[2].outputFormatting = [.withoutEscapingSlashes]

        for round in 0..<3_000 {
            let parts = (0..<Int.random(in: 0...5, using: &generator)).map { _ -> ContentPart in
                switch Int.random(in: 0..<8, using: &generator) {
                case 0, 1: .text(phrase())
                case 2: .quote(QuoteContent(
                    sourceMessageID: UUID(), sourceRole: .user, sourceModelName: phrase(), quotedText: phrase(),
                    prefixContext: phrase(), suffixContext: phrase()
                ))
                case 3: .file(FileContent(
                    mimeType: "text/plain", filename: phrase(), data: Data(phrase().utf8),
                    url: URL(fileURLWithPath: "/tmp/a b"), extractedText: phrase()
                ))
                case 4: .image(ImageContent(mimeType: "image/png", data: Data((0..<99).map { _ in .random(in: 0...255, using: &generator) })))
                case 5: .thinking(ThinkingBlock(text: phrase(), signature: phrase(), provider: "x"))
                case 6: .audio(AudioContent(mimeType: "audio/mp3", data: Data([0xFB, 0xFF]), title: phrase()))
                default: .redactedThinking(RedactedThinkingBlock(data: phrase(), provider: phrase(), id: phrase()))
                }
            }
            let content = try encoders[round % encoders.count].encode(parts)
            var output = [UInt8](repeating: 0, count: content.count)
            let length = content.withUnsafeBytes {
                jin_search_extract($0.bindMemory(to: UInt8.self).baseAddress, $0.count, &output, output.count)
            }
            XCTAssertGreaterThanOrEqual(length, 0, "declined \(String(decoding: content, as: UTF8.self))")
            let expected = ConversationSearchText.decodedText(of: content) ?? ""
            XCTAssertEqual(Array(output.prefix(max(0, length))), Array(expected.utf8))
        }
    }

    // MARK: - Helpers

    private func searchText(of parts: [ContentPart]) throws -> ConversationSearchText {
        searchText(ofStored: [String(decoding: try JSONEncoder().encode(parts), as: UTF8.self)])
    }

    private func searchText(ofStored contents: [String]) -> ConversationSearchText {
        var text = ConversationSearchText()
        var scratch = [UInt8](repeating: 0, count: 8)
        for content in contents {
            Array(content.utf8).withUnsafeBufferPointer { text.append(storedContent: $0, scratch: &scratch) }
        }
        return text
    }
}

private extension ConversationSearchText {
    var string: String { String(decoding: bytes, as: UTF8.self) }
}
