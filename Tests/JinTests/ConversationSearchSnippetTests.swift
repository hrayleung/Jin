import XCTest
@testable import Jin

final class ConversationSearchSnippetTests: XCTestCase {
    func testFindsMatchAndShowsContext() throws {
        let snippet = try snippet(from: "The quick brown fox jumps over the lazy dog", query: "fox")
        XCTAssertEqual(snippet.before, "The quick brown ")
        XCTAssertEqual(snippet.match, "fox")
        XCTAssertEqual(snippet.after, " jumps over the lazy dog")
    }

    func testKeepsTheCaseOfTheText() throws {
        XCTAssertEqual(try snippet(from: "Hello World", query: "hello").match, "Hello")
    }

    func testAddsEllipsisWhereTextIsCut() throws {
        let text = String(repeating: "x", count: 50) + "TARGET" + String(repeating: "y", count: 200)
        let snippet = try snippet(from: text, query: "TARGET")
        XCTAssertEqual(snippet.before, "…" + String(repeating: "x", count: 20))
        XCTAssertEqual(snippet.match, "TARGET")
        XCTAssertEqual(snippet.after, String(repeating: "y", count: 54) + "…")
    }

    func testNoEllipsisForShortText() throws {
        XCTAssertEqual(try snippet(from: "hello world", query: "hello").joined, "hello world")
    }

    func testCollapsesNewlines() throws {
        XCTAssertEqual(try snippet(from: "Hello\nworld\nfoo", query: "world").joined, "Hello world foo")
    }

    func testHandlesCJKText() throws {
        let snippet = try snippet(from: "这是一段中文测试文本，用于验证搜索功能", query: "搜索")
        XCTAssertEqual(snippet.match, "搜索")
        XCTAssertEqual(snippet.after, "功能")
    }

    func testCountsCharactersAndNotBytes() throws {
        // A family is one character of 25 bytes. None may be cut in half.
        let family = "👨‍👩‍👧‍👦"
        let snippet = try snippet(
            from: String(repeating: family, count: 30) + "here" + String(repeating: family, count: 90),
            query: "here"
        )
        XCTAssertEqual(snippet.before, "…" + String(repeating: family, count: 20))
        XCTAssertEqual(snippet.after, String(repeating: family, count: 56) + "…")
    }

    func testLongQueryIsCutToo() throws {
        let text = String(repeating: "long ", count: 40)
        let snippet = try snippet(from: text, query: text.trimmingCharacters(in: .whitespaces))
        XCTAssertEqual(snippet.before, "")
        XCTAssertEqual(snippet.match.count, 80)
        XCTAssertEqual(snippet.after, "…")
    }

    /// The same words as before the search was rebuilt, wherever in the text the match is.
    func testCutsTextWhereTheFirstVersionDid() throws {
        let words = ["swift", "搜索", "é", "⚠️", "line\nbreak", "two  spaces", "\r\n", "👩🏽‍🚀", "x"]
        var generator = SeededGenerator(seed: 1)
        for _ in 0..<500 {
            let text = (0..<Int.random(in: 1...60, using: &generator))
                .map { _ in words.randomElement(using: &generator)! }.joined(separator: " ") + " needle "
                + (0..<Int.random(in: 0...60, using: &generator))
                .map { _ in words.randomElement(using: &generator)! }.joined(separator: " ")
            XCTAssertEqual(try snippet(from: text, query: "needle").joined, firstVersion(from: text, query: "needle"))
        }
    }

    // MARK: - Helpers

    private func snippet(from text: String, query: String) throws -> ConversationSearchSnippet {
        let range = try XCTUnwrap(text.range(of: query, options: .caseInsensitive))
        let start = text.utf8.distance(from: text.startIndex, to: range.lowerBound)
        let end = text.utf8.distance(from: text.startIndex, to: range.upperBound)
        return ConversationSearchSnippet(text: Array(text.utf8), match: start..<end)
    }

    private func firstVersion(from text: String, query: String) -> String? {
        guard let range = text.range(of: query) else { return nil }
        let start = text.index(range.lowerBound, offsetBy: -20, limitedBy: text.startIndex) ?? text.startIndex
        let end = text.index(start, offsetBy: 80, limitedBy: text.endIndex) ?? text.endIndex
        let shown = text[start..<end].components(separatedBy: .newlines).joined(separator: " ")
        return (start > text.startIndex ? "…" : "") + shown + (end < text.endIndex ? "…" : "")
    }
}

private extension ConversationSearchSnippet {
    var joined: String { before + match + after }
}

/// Random, but the same on every run.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &* 0x9E37_79B9_7F4A_7C15 | 1
    }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}
