import AppKit
import Markdown
import XCTest
@testable import Jin

final class MarkdownStrikethroughRenderingTests: XCTestCase {
    private let theme: MarkdownTheme = .resolved(appFontFamily: "", codeFontFamily: "")
    private let reportedParagraph = "RL \u{65B9}\u{5DEE}\u{5927}，\u{4F60}\u{672C}\u{6765}\u{5C31}\u{9700}\u{8981} 5~10 \u{4E2A} seed \u{624D}\u{80FD}\u{4E0B}\u{7ED3}\u{8BBA}。\u{5355}\u{4E2A} SAC \u{5B9E}\u{9A8C}\u{53EA}\u{7528} 2~4 \u{6838}，\u{6240}\u{4EE5}："

    func testReportedNumericRangesStayLiteralInFinalAndStreamingOutput() throws {
        for isStreaming in [false, true] {
            let parsed = parse(reportedParagraph, isStreaming: isStreaming)
            let run = try paragraph(in: parsed)

            XCTAssertEqual(run.plainText, reportedParagraph)
            XCTAssertEqual(run.attributedString.string, reportedParagraph)
            XCTAssertEqual(struckText(in: run.attributedString), "")
            XCTAssertTrue(parsed.layout.flatText.contains(reportedParagraph))
        }
    }

    func testEveryStreamingPrefixPreservesNumericRangesWithoutStrikingProse() throws {
        for length in 1...reportedParagraph.count {
            let prefix = String(reportedParagraph.prefix(length))
            let run = try paragraph(in: parse(prefix, isStreaming: true))

            // CommonMark trims trailing whitespace at an unfinished paragraph.
            XCTAssertEqual(run.plainText, prefix.trimmingCharacters(in: .whitespaces))
            XCTAssertEqual(struckText(in: run.attributedString), "", "prefix: \(prefix)")
        }
    }

    func testSingleTildesPreserveTheirDelimitersAndNestedFormatting() throws {
        let cases = [
            ("~text~", "~text~"),
            ("\u{524D}\u{6587}🙂 ~**\u{91CD}\u{70B9}** \u{548C} *\u{659C}\u{4F53}*~ \u{540E}\u{6587}", "\u{524D}\u{6587}🙂 ~\u{91CD}\u{70B9} \u{548C} \u{659C}\u{4F53}~ \u{540E}\u{6587}"),
            ("~`5~10`~", "~5~10~"),
            ("~&amp;~", "~&~"),
            ("5~10 \u{4E2A} seed\n\u{6BCF}\u{4E2A} 2~4 \u{6838}", "5~10 \u{4E2A} seed \u{6BCF}\u{4E2A} 2~4 \u{6838}"),
            ("\u{5728}\u{5F88}\u{957F}\u{7684}\u{524D}\u{6587}\u{4E4B}\u{540E}\u{4F7F}\u{7528} 5~10 \u{4E2A} seed\n2~4 \u{6838}", "\u{5728}\u{5F88}\u{957F}\u{7684}\u{524D}\u{6587}\u{4E4B}\u{540E}\u{4F7F}\u{7528} 5~10 \u{4E2A} seed 2~4 \u{6838}"),
        ]
        for (source, expected) in cases {
            let run = try paragraph(in: parse(source))
            XCTAssertEqual(run.plainText, expected, source)
            XCTAssertEqual(struckText(in: run.attributedString), "", source)
        }

        let run = try paragraph(in: parse("~**\u{91CD}\u{70B9}**~"))
        let boldFont = try XCTUnwrap(run.attributedString.attribute(.font, at: 1, effectiveRange: nil) as? NSFont)
        XCTAssertTrue(NSFontManager.shared.traits(of: boldFont).contains(.boldFontMask))
    }

    func testDoubleTildeStrikethroughStillRendersWithNumericRanges() throws {
        let cases = [
            ("~~gone~~ `code` here", "gone code here", "gone"),
            ("~~\u{65E7}\u{914D}\u{7F6E}~~：5~10 \u{4E2A} seed，2~4 \u{6838}", "\u{65E7}\u{914D}\u{7F6E}：5~10 \u{4E2A} seed，2~4 \u{6838}", "\u{65E7}\u{914D}\u{7F6E}"),
            ("~~5~10 \u{4E2A} seed，2~4 \u{6838}~~", "5~10 \u{4E2A} seed，2~4 \u{6838}", "5~10 \u{4E2A} seed，2~4 \u{6838}"),
            ("~~**\u{65E7}\u{914D}\u{7F6E}**~~", "\u{65E7}\u{914D}\u{7F6E}", "\u{65E7}\u{914D}\u{7F6E}"),
        ]
        for (source, expected, expectedStrike) in cases {
            let run = try paragraph(in: parse(source))
            XCTAssertEqual(run.plainText, expected, source)
            XCTAssertEqual(struckText(in: run.attributedString), expectedStrike, source)
        }
    }

    func testMultilineDelimiterFallbackHandlesLineEndingsAndEscapes() throws {
        for newline in ["\n", "\r\n", "\r"] {
            let cases = [
                ("\u{8F83}\u{957F}\u{7684}\u{4E2D}\u{6587}\u{524D}\u{6587}🙂 5~10\(newline)2~4", "\u{8F83}\u{957F}\u{7684}\u{4E2D}\u{6587}\u{524D}\u{6587}🙂 5~10 2~4", ""),
                ("\u{8F83}\u{957F}\u{7684}\u{4E2D}\u{6587}\u{524D}\u{6587}🙂 ~~\u{65E7}\u{914D}\u{7F6E}\(newline)\u{5DF2}\u{5F03}\u{7528}~~", "\u{8F83}\u{957F}\u{7684}\u{4E2D}\u{6587}\u{524D}\u{6587}🙂 \u{65E7}\u{914D}\u{7F6E} \u{5DF2}\u{5F03}\u{7528}", "\u{65E7}\u{914D}\u{7F6E} \u{5DF2}\u{5F03}\u{7528}"),
                ("\u{8F83}\u{957F}\u{7684}\u{4E2D}\u{6587}\u{524D}\u{6587}🙂 \\~~\u{5185}\u{5BB9}\(newline)\u{7ED3}\u{675F}~", "\u{8F83}\u{957F}\u{7684}\u{4E2D}\u{6587}\u{524D}\u{6587}🙂 ~~\u{5185}\u{5BB9} \u{7ED3}\u{675F}~", ""),
                ("\u{8F83}\u{957F}\u{7684}\u{4E2D}\u{6587}\u{524D}\u{6587}🙂 \\~~~\u{5185}\u{5BB9}\(newline)\u{7ED3}\u{675F}~~", "\u{8F83}\u{957F}\u{7684}\u{4E2D}\u{6587}\u{524D}\u{6587}🙂 ~\u{5185}\u{5BB9} \u{7ED3}\u{675F}", "\u{5185}\u{5BB9} \u{7ED3}\u{675F}"),
            ]
            for (source, expected, expectedStrike) in cases {
                let run = try paragraph(in: parse(source))
                XCTAssertEqual(run.plainText, expected, source)
                XCTAssertEqual(struckText(in: run.attributedString), expectedStrike, source)
            }
        }
    }

    func testLinkLabelsKeepLiteralTildesAndCorrectClickableRange() throws {
        let destination = "https://example.com/~user/5~10"
        let run = try paragraph(in: parse("[5~10 \u{4E2A} seed，2~4 \u{6838}](\(destination))"))

        XCTAssertEqual(run.plainText, "5~10 \u{4E2A} seed，2~4 \u{6838}")
        XCTAssertEqual(struckText(in: run.attributedString), "")
        XCTAssertEqual(run.linkURLs.count, 1)
        let link = try XCTUnwrap(run.linkURLs.first)
        XCTAssertEqual(link.url.absoluteString, destination)
        XCTAssertEqual(link.range, NSRange(location: 0, length: run.attributedString.length))
    }

    func testCodeAutolinksAndEscapedTildesAreUnchanged() throws {
        let cases = [
            ("`5~10 \u{4E2A} seed，2~4 \u{6838}`", "5~10 \u{4E2A} seed，2~4 \u{6838}"),
            (#"5\~10 \#u{4E2A} seed，2\~4 \#u{6838}"#, "5~10 \u{4E2A} seed，2~4 \u{6838}"),
            ("<https://example.com/~user/5~10>", "https://example.com/~user/5~10"),
        ]
        for (source, expected) in cases {
            let run = try paragraph(in: parse(source))
            XCTAssertEqual(run.plainText, expected, source)
            XCTAssertEqual(struckText(in: run.attributedString), "", source)
        }

        let parsed = parse("~~~text\n5~10 \u{4E2A} seed，2~4 \u{6838}\n~~~")
        guard case let .codeBlock(_, source, _) = parsed.blocks.first else {
            return XCTFail("expected fenced code block")
        }
        XCTAssertEqual(source, "5~10 \u{4E2A} seed，2~4 \u{6838}\n")
    }

    func testTableCellsKeepRangesAfterEscapedPipesAndInlineCode() {
        let parsed = parse("""
        | \u{914D}\u{7F6E} | \u{5907}\u{6CE8} |
        | --- | --- |
        | a\\|b `x\\|y` 5~10 \u{4E2A} seed，2~4 \u{6838} | ~~\u{65E7}\u{914D}\u{7F6E}~~ |
        """)
        guard case let .table(_, _, rows) = parsed.blocks.first else {
            return XCTFail("expected table block")
        }
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0][0].plainText, "a|b x|y 5~10 \u{4E2A} seed，2~4 \u{6838}")
        XCTAssertEqual(struckText(in: rows[0][0].attributedString), "")
        XCTAssertEqual(struckText(in: rows[0][1].attributedString), "\u{65E7}\u{914D}\u{7F6E}")
    }

    func testProgrammaticallyConstructedStrikethroughKeepsItsStyle() {
        let strike = Strikethrough([Markdown.Text("gone")])
        let run = MarkdownInlineRenderer(theme: theme).render(inlineChildren: [strike])

        XCTAssertEqual(run.plainText, "gone")
        XCTAssertEqual(struckText(in: run.attributedString), "gone")
    }

    private func parse(_ source: String, isStreaming: Bool = false) -> NativeMarkdownCache.Value {
        NativeMarkdownCache.compute(
            key: .init(
                markdownText: source,
                isStreaming: isStreaming,
                renderPlainText: false,
                appFontFamily: "",
                codeFontFamily: ""
            ),
            theme: theme
        )
    }

    private func paragraph(in parsed: NativeMarkdownCache.Value) throws -> InlineRun {
        XCTAssertEqual(parsed.blocks.count, 1)
        let block = try XCTUnwrap(parsed.blocks.first)
        guard case let .paragraph(run) = block else {
            XCTFail("expected paragraph, got \(block)")
            throw NSError(domain: "MarkdownStrikethroughRenderingTests", code: 1)
        }
        return run
    }

    private func struckText(in attributed: NSAttributedString) -> String {
        var text = ""
        attributed.enumerateAttribute(
            .strikethroughStyle,
            in: NSRange(location: 0, length: attributed.length)
        ) { value, range, _ in
            if let style = value as? Int, style != 0 {
                text.append((attributed.string as NSString).substring(with: range))
            }
        }
        return text
    }
}
