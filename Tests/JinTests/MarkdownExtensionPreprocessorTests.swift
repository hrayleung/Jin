import XCTest
@testable import Jin

final class MarkdownExtensionPreprocessorTests: XCTestCase {
    func testDisplayMathAtDocumentStartDoesNotInsertLeadingBlankLine() {
        let input = "$$x^2$$"

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertEqual(output, "```math\nx^2\n```")
    }

    func testDisplayMathAfterParagraphKeepsSingleSeparator() {
        let input = "intro\n$$x^2$$"

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertEqual(output, "intro\n```math\nx^2\n```")
    }

    // MARK: - Delimiter unification (opener/closer with content)

    func testOpenerWithTrailingContentOpensBlock() {
        let input = "$$E = mc^2\n$$\n\u{540E}\u{6587}。"

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertEqual(output, "```math\nE = mc^2\n```\n\u{540E}\u{6587}。")
    }

    func testCloserWithLeadingContentClosesBlock() {
        let input = "$$\nE = mc^2 $$\n\u{540E}\u{6587}。"

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertEqual(output, "```math\nE = mc^2\n```\n\u{540E}\u{6587}。")
    }

    func testCloserWithTrailingProseEmitsRemainderAsProse() {
        let input = "$$\nE = mc^2\n$$\u{7ED3}\u{8BBA}。"

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertEqual(output, "```math\nE = mc^2\n```\n\u{7ED3}\u{8BBA}。")
    }

    func testOrphanCloserDoesNotSwallowFollowingProse() {
        let input = """
        \u{524D}\u{6587}。

        $$E = mc^2
        $$

        \u{8FD9}\u{4E00}\u{6BB5}\u{4E0D}\u{80FD}\u{6D88}\u{5931}。

        ## \u{540E}\u{7EED}\u{6807}\u{9898}
        """

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertTrue(output.contains("\u{8FD9}\u{4E00}\u{6BB5}\u{4E0D}\u{80FD}\u{6D88}\u{5931}。"), "prose after math was swallowed:\n\(output)")
        XCTAssertTrue(output.contains("## \u{540E}\u{7EED}\u{6807}\u{9898}"), "heading after math was swallowed:\n\(output)")
        XCTAssertTrue(output.contains("```math\nE = mc^2\n```"), "math block missing:\n\(output)")
    }

    func testUnclosedEmptyDelimiterLineSurvivesAtEOF() {
        let input = "\u{7ED3}\u{5C3E}\u{6BB5}\u{843D}。\n$$"

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertEqual(output, "\u{7ED3}\u{5C3E}\u{6BB5}\u{843D}。\n$$")
    }

    func testUnclosedOpenerWithContentEmitsPartialMathDuringStreaming() {
        let input = "\u{63A8}\u{5BFC}：\n$$\\int_0^1 x \\, dx"

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertEqual(output, "\u{63A8}\u{5BFC}：\n```math\n\\int_0^1 x \\, dx\n```")
    }

    func testBracketBlockStillClosesWithContentCloser() {
        let input = "\\[\nx^2 \\]\n\u{540E}\u{6587}。"

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertEqual(output, "```math\nx^2\n```\n\u{540E}\u{6587}。")
    }

    func testEscapedBracketProseIsNotTreatedAsMath() {
        let input = "\u{5F15}\u{7528}\u{6587}\u{732E} \\[1\\] \u{4E0E} \\[2\\] \u{7684}\u{7ED3}\u{8BBA}。"

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertEqual(output, input)
    }

    func testMixedInlineDollarsLineIsLeftAlone() {
        let input = "$$a$$b$$ \u{6DF7}\u{5408}\u{884C}\u{4FDD}\u{6301}\u{539F}\u{6837}。"

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertEqual(output, input)
    }

    func testFencedCodeBlockShieldsDollarLines() {
        let input = "```text\n$$not math\n$$\n```\n\u{6B63}\u{6587}。"

        let output = MarkdownExtensionPreprocessor.preprocess(input)

        XCTAssertEqual(output, input)
    }
}
