import AppKit
import Markdown
import XCTest
@testable import Jin

/// `<br>` is the only way to break a line inside a GFM table cell, so models
/// emit it constantly. Before the fix it rendered as the literal text `<br>`
/// in an inline-code chip.
final class MarkdownHTMLLineBreakTests: XCTestCase {
    private let theme: MarkdownTheme = .resolved(appFontFamily: "", codeFontFamily: "")

    // MARK: - Tag recognition

    func testRecognisesBreakTagSpellings() {
        for tag in ["<br>", "<br/>", "<br />", "<BR>", "<Br/>", "<br\t/>", "</br>", "<br  >"] {
            XCTAssertTrue(MarkdownHTMLLineBreak.isBreakTag(tag), "expected \(tag) to be a break tag")
        }
    }

    func testRejectsNonBreakTags() {
        for tag in ["<b>", "<br class=\"x\">", "<break>", "<brx>", "<b r>", "<>", "br", "<bra/>", ""] {
            XCTAssertFalse(MarkdownHTMLLineBreak.isBreakTag(tag), "expected \(tag) not to be a break tag")
        }
    }

    func testBreakOnlyBlockDetection() {
        XCTAssertTrue(MarkdownHTMLLineBreak.isBreakOnlyBlock("<br>\n"))
        XCTAssertTrue(MarkdownHTMLLineBreak.isBreakOnlyBlock("<br/>\n<br />\n"))
        // Type-7 HTML blocks run to the next blank line, so a block that also
        // carries text must stay intact — dropping it would delete the text.
        XCTAssertFalse(MarkdownHTMLLineBreak.isBreakOnlyBlock("<br>\n\u{540E}\u{7EED}\u{6B63}\u{6587}\n"))
        XCTAssertFalse(MarkdownHTMLLineBreak.isBreakOnlyBlock("<div>\n\u{5185}\u{5BB9}\n</div>\n"))
        XCTAssertFalse(MarkdownHTMLLineBreak.isBreakOnlyBlock("\n"))
    }

    // MARK: - Rendering

    func testInlineBreakRendersAsNewlineInParagraph() {
        let run = paragraphRun(parsing: "\u{6BB5}\u{843D}\u{4E00}<br>\u{6BB5}\u{843D}\u{4E8C}<br/>\u{6BB5}\u{843D}\u{4E09}<br />\u{6BB5}\u{843D}\u{56DB}")

        XCTAssertEqual(run.plainText, "\u{6BB5}\u{843D}\u{4E00}\n\u{6BB5}\u{843D}\u{4E8C}\n\u{6BB5}\u{843D}\u{4E09}\n\u{6BB5}\u{843D}\u{56DB}")
        XCTAssertEqual(run.attributedString.string, run.plainText)
    }

    func testInlineBreakInsideTableCellRendersAsNewline() {
        let markdown = """
        | \u{8BC4}\u{4EF7}\u{7EF4}\u{5EA6} | \u{7EC4}\u{5408} |
        | :--- | :--- |
        | \u{7CFB}\u{7EDF} / \u{67B6}\u{6784}\u{9876}\u{7EA7}\u{4F1A}\u{8BAE}<br>(EuroSys/NSDI) | **12 \u{7BC7}**<br>*(EuroSys × 5)* |
        """
        let document = Document(parsing: markdown)
        let blocks = MarkdownASTWalker(theme: theme).walk(document: document)

        XCTAssertEqual(blocks.count, 1)
        guard case let .table(_, _, rows) = blocks[0] else {
            return XCTFail("expected table block, got \(blocks[0])")
        }
        XCTAssertEqual(rows[0][0].plainText, "\u{7CFB}\u{7EDF} / \u{67B6}\u{6784}\u{9876}\u{7EA7}\u{4F1A}\u{8BAE}\n(EuroSys/NSDI)")
        XCTAssertEqual(rows[0][1].plainText, "12 \u{7BC7}\n(EuroSys × 5)")
    }

    func testBreakInsideEmphasisKeepsSurroundingStyling() {
        // The break must not close the bold frame: both halves stay bold.
        let run = paragraphRun(parsing: "**\u{4E0A}\u{534A}<br>\u{4E0B}\u{534A}**")

        XCTAssertEqual(run.plainText, "\u{4E0A}\u{534A}\n\u{4E0B}\u{534A}")
        let fonts = fontRuns(in: run.attributedString)
        XCTAssertEqual(fonts.count, 1, "bold styling should span the break, got \(fonts.count) font runs")
        XCTAssertTrue(
            fonts[0].fontDescriptor.symbolicTraits.contains(.bold),
            "text around a <br> inside ** ** must stay bold"
        )
    }

    func testNonBreakInlineHTMLStaysLiteral() {
        // Raw HTML execution stays off by policy — only `<br>` is special.
        let run = paragraphRun(parsing: "\u{6B63}\u{6587}\u{91CC}\u{6709} <b>\u{5185}\u{8054}\u{6807}\u{7B7E}</b>。")

        XCTAssertEqual(run.plainText, "\u{6B63}\u{6587}\u{91CC}\u{6709} <b>\u{5185}\u{8054}\u{6807}\u{7B7E}</b>。")
    }

    func testStandaloneBreakBlockIsDropped() {
        let document = Document(parsing: "\u{4E0A}\u{6587}\u{6BB5}\u{843D}。\n\n<br>\n\n\u{4E0B}\u{6587}\u{6BB5}\u{843D}。")
        let blocks = MarkdownASTWalker(theme: theme).walk(document: document)

        XCTAssertEqual(blocks.count, 2, "the <br>-only block should not render, got \(blocks)")
        for block in blocks {
            if case .htmlBlock = block { XCTFail("expected no html block, got \(blocks)") }
        }
    }

    func testHTMLBlockCarryingTextIsStillRendered() {
        let document = Document(parsing: "<div class=\"note\">\n\u{5757}\u{5185}\u{5BB9}。\n</div>")
        let blocks = MarkdownASTWalker(theme: theme).walk(document: document)

        guard case let .htmlBlock(text) = blocks.first else {
            return XCTFail("expected an html block, got \(blocks)")
        }
        XCTAssertTrue(text.contains("\u{5757}\u{5185}\u{5BB9}。"))
    }

    func testBreakLaysOutAsASecondLineAtAWidthThatWouldNotWrap() {
        // The property the user actually sees: two lines, not one long line
        // with a literal `<br>` in the middle.
        let broken = paragraphRun(parsing: "\u{9876}\u{7EA7}\u{8363}\u{8A89}<br>(\u{5168}\u{7403}\u{6700}\u{9AD8}\u{5956})")
        let unbroken = paragraphRun(parsing: "\u{9876}\u{7EA7}\u{8363}\u{8A89} (\u{5168}\u{7403}\u{6700}\u{9AD8}\u{5956})")

        XCTAssertEqual(lineFragmentCount(for: unbroken.attributedString, width: 600), 1)
        XCTAssertEqual(lineFragmentCount(for: broken.attributedString, width: 600), 2)
    }

    // MARK: - Helpers

    private func paragraphRun(parsing markdown: String) -> InlineRun {
        let document = Document(parsing: markdown)
        let blocks = MarkdownASTWalker(theme: theme).walk(document: document)
        guard case let .paragraph(run) = blocks.first else {
            XCTFail("expected a paragraph block, got \(blocks)")
            return .empty
        }
        return run
    }

    private func lineFragmentCount(for attributed: NSAttributedString, width: CGFloat) -> Int {
        let storage = NSTextStorage(attributedString: attributed)
        let layout = JinMarkdownLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        layout.ensureLayout(for: container)

        var count = 0
        var glyphIndex = 0
        while glyphIndex < layout.numberOfGlyphs {
            var glyphRange = NSRange()
            layout.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: &glyphRange)
            count += 1
            glyphIndex = glyphRange.upperBound
        }
        return count
    }

    private func fontRuns(in attributed: NSAttributedString) -> [NSFont] {
        var fonts: [NSFont] = []
        attributed.enumerateAttribute(
            .font,
            in: NSRange(location: 0, length: attributed.length),
            options: []
        ) { value, _, _ in
            if let font = value as? NSFont { fonts.append(font) }
        }
        return fonts
    }
}
