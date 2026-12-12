import AppKit
import XCTest
@testable import Jin

/// Folded-list / folded-blockquote contracts. The load-bearing invariant for
/// selection & persisted highlights: every `.prose` group satisfies
/// `attributedString.string == plainText` position-for-position, and every
/// `LinkRange` extracts the expected substring.
@MainActor
final class NativeMarkdownGroupBuilderTests: XCTestCase {
    private func groups(_ markdown: String) -> [NativeMarkdownGroup] {
        let theme = MarkdownTheme.resolved(appFontFamily: "", codeFontFamily: "")
        let key = NativeMarkdownCache.Key(
            markdownText: markdown,
            isStreaming: false,
            renderPlainText: false,
            appFontFamily: "",
            codeFontFamily: ""
        )
        return NativeMarkdownCache.compute(key: key, theme: theme).groups
    }

    private func proseGroups(_ markdown: String) -> [(attributed: NSAttributedString, plain: String, links: [LinkRange])] {
        groups(markdown).compactMap {
            if case let .prose(attributed, plain, links, _) = $0 {
                return (attributed, plain, links)
            }
            return nil
        }
    }

    private func assertOffsetContract(
        _ markdown: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let prose = proseGroups(markdown)
        XCTAssertFalse(prose.isEmpty, "expected at least one prose group", file: file, line: line)
        for group in prose {
            XCTAssertEqual(group.attributed.string, group.plain, "attributedString/plainText diverged", file: file, line: line)
            for link in group.links {
                XCTAssertTrue(
                    NSMaxRange(link.range) <= group.attributed.length,
                    "link range out of bounds",
                    file: file,
                    line: line
                )
            }
        }
    }

    // MARK: - Nested / loose lists fold into ONE prose group

    func testNestedTightListFoldsIntoSingleProseGroup() {
        let markdown = """
        \u{524D}\u{8A00}\u{6BB5}\u{843D}。

        - \u{4E00}\u{7EA7}\u{9879}\u{76EE} A
          - \u{4E8C}\u{7EA7}\u{9879}\u{76EE} A1
          - \u{4E8C}\u{7EA7}\u{9879}\u{76EE} A2
            - \u{4E09}\u{7EA7}\u{9879}\u{76EE} A2x
        - \u{4E00}\u{7EA7}\u{9879}\u{76EE} B

        \u{7ED3}\u{5C3E}\u{6BB5}\u{843D}。
        """
        let all = groups(markdown)
        XCTAssertEqual(all.count, 1, "everything is prose-only and must fold into one group; got \(all.count)")
        assertOffsetContract(markdown)

        let prose = proseGroups(markdown)[0]
        XCTAssertTrue(prose.plain.contains("•\t\u{4E00}\u{7EA7}\u{9879}\u{76EE} A"))
        XCTAssertTrue(prose.plain.contains("◦\t\u{4E8C}\u{7EA7}\u{9879}\u{76EE} A1"))
        XCTAssertTrue(prose.plain.contains("▪\t\u{4E09}\u{7EA7}\u{9879}\u{76EE} A2x"))
    }

    func testNestedListIndentIncreasesPerLevel() {
        let markdown = """
        - \u{4E00}\u{7EA7}
          - \u{4E8C}\u{7EA7}
        """
        let prose = proseGroups(markdown)[0]
        let text = prose.plain as NSString

        func headIndent(atMarker marker: String) -> CGFloat {
            let location = text.range(of: marker).location
            XCTAssertNotEqual(location, NSNotFound, "marker \(marker) missing")
            let style = prose.attributed.attribute(.paragraphStyle, at: location, effectiveRange: nil) as? NSParagraphStyle
            return style?.headIndent ?? -1
        }

        XCTAssertLessThan(headIndent(atMarker: "•\t"), headIndent(atMarker: "◦\t"))
    }

    func testLooseListWithMultiParagraphItemFolds() {
        let markdown = """
        1. \u{7B2C}\u{4E00}\u{6B65}\u{6807}\u{9898}

           \u{7B2C}\u{4E00}\u{6B65}\u{7684}\u{8865}\u{5145}\u{8BF4}\u{660E}\u{6BB5}\u{843D}。

        2. \u{7B2C}\u{4E8C}\u{6B65}
        """
        let all = groups(markdown)
        XCTAssertEqual(all.count, 1)
        assertOffsetContract(markdown)

        let prose = proseGroups(markdown)[0]
        XCTAssertTrue(prose.plain.contains("1.\t\u{7B2C}\u{4E00}\u{6B65}\u{6807}\u{9898}"))
        XCTAssertTrue(prose.plain.contains("\n\u{7B2C}\u{4E00}\u{6B65}\u{7684}\u{8865}\u{5145}\u{8BF4}\u{660E}\u{6BB5}\u{843D}。"), "continuation paragraph must carry no marker")
        XCTAssertTrue(prose.plain.contains("2.\t\u{7B2C}\u{4E8C}\u{6B65}"))
    }

    func testWideOrdinalMarkersGetWiderTextColumn() {
        let narrow = proseGroups("1. \u{9879}\u{76EE}\n2. \u{9879}\u{76EE}")[0]
        let wide = proseGroups("98. \u{9879}\u{76EE}\n99. \u{9879}\u{76EE}\n100. \u{9879}\u{76EE}")[0]

        func textColumn(_ group: (attributed: NSAttributedString, plain: String, links: [LinkRange])) -> CGFloat {
            let style = group.attributed.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
            return style?.headIndent ?? -1
        }

        XCTAssertGreaterThan(textColumn(wide), textColumn(narrow))
        XCTAssertTrue(wide.plain.contains("100.\t\u{9879}\u{76EE}"))
    }

    func testLinkInsideFoldedNestedListTranslatesCorrectly() {
        let markdown = """
        - \u{5916}\u{5C42}\u{9879}\u{76EE}
          - \u{53C2}\u{8003} [\u{6587}\u{6863}](https://example.com/docs) \u{94FE}\u{63A5}
        """
        let prose = proseGroups(markdown)[0]
        XCTAssertEqual(prose.links.count, 1)
        let linkText = (prose.attributed.string as NSString).substring(with: prose.links[0].range)
        XCTAssertEqual(linkText, "\u{6587}\u{6863}")
        XCTAssertEqual(prose.links[0].url.absoluteString, "https://example.com/docs")
    }

    // MARK: - Widget-bearing lists still take the legacy path

    func testListWithCodeBlockChildFallsBackToComplexList() {
        let markdown = """
        - \u{666E}\u{901A}\u{9879}\u{76EE}
        - \u{5E26}\u{4EE3}\u{7801}\u{7684}\u{9879}\u{76EE}

          ```swift
          let x = 1
          ```
        """
        let hasComplexList = groups(markdown).contains {
            if case .complexList = $0 { return true }
            return false
        }
        XCTAssertTrue(hasComplexList, "widget-bearing list must keep the per-item view path")
    }

    // MARK: - Folded blockquotes

    func testProseBlockQuoteFoldsWithDepthAttributeAndTint() {
        let markdown = """
        \u{5F15}\u{7528}\u{4E4B}\u{524D}\u{7684}\u{6BB5}\u{843D}。

        > \u{5F15}\u{7528}\u{7684}\u{7B2C}\u{4E00}\u{6BB5}。
        >
        > \u{5F15}\u{7528}\u{7684}\u{7B2C}\u{4E8C}\u{6BB5}。

        \u{5F15}\u{7528}\u{4E4B}\u{540E}\u{7684}\u{6BB5}\u{843D}。
        """
        let all = groups(markdown)
        XCTAssertEqual(all.count, 1, "prose-only quote must fold into the prose group")
        assertOffsetContract(markdown)

        let prose = proseGroups(markdown)[0]
        let text = prose.plain as NSString
        let quoteLocation = text.range(of: "\u{5F15}\u{7528}\u{7684}\u{7B2C}\u{4E00}\u{6BB5}").location
        XCTAssertNotEqual(quoteLocation, NSNotFound)

        let depth = prose.attributed.attribute(.jinBlockQuoteDepth, at: quoteLocation, effectiveRange: nil) as? NSNumber
        XCTAssertEqual(depth?.intValue, 1)

        let style = prose.attributed.attribute(.paragraphStyle, at: quoteLocation, effectiveRange: nil) as? NSParagraphStyle
        XCTAssertEqual(style?.headIndent, 13)

        let beforeLocation = text.range(of: "\u{5F15}\u{7528}\u{4E4B}\u{524D}").location
        XCTAssertNil(
            prose.attributed.attribute(.jinBlockQuoteDepth, at: beforeLocation, effectiveRange: nil),
            "non-quote prose must not carry the depth attribute"
        )
    }

    func testNestedBlockQuoteGetsDeeperDepth() {
        let markdown = """
        > \u{5916}\u{5C42}\u{5F15}\u{7528}。
        >
        > > \u{5185}\u{5C42}\u{5F15}\u{7528}。
        """
        assertOffsetContract(markdown)
        let prose = proseGroups(markdown)[0]
        let text = prose.plain as NSString

        let outer = prose.attributed.attribute(
            .jinBlockQuoteDepth,
            at: text.range(of: "\u{5916}\u{5C42}\u{5F15}\u{7528}").location,
            effectiveRange: nil
        ) as? NSNumber
        let inner = prose.attributed.attribute(
            .jinBlockQuoteDepth,
            at: text.range(of: "\u{5185}\u{5C42}\u{5F15}\u{7528}").location,
            effectiveRange: nil
        ) as? NSNumber
        XCTAssertEqual(outer?.intValue, 1)
        XCTAssertEqual(inner?.intValue, 2)
    }

    func testQuoteContainingListFolds() {
        let markdown = """
        > \u{5F15}\u{7528}\u{5F00}\u{5934}。
        >
        > - \u{5F15}\u{7528}\u{91CC}\u{7684}\u{9879}\u{76EE}\u{4E00}
        > - \u{5F15}\u{7528}\u{91CC}\u{7684}\u{9879}\u{76EE}\u{4E8C}
        """
        let all = groups(markdown)
        XCTAssertEqual(all.count, 1)
        assertOffsetContract(markdown)

        let prose = proseGroups(markdown)[0]
        XCTAssertTrue(prose.plain.contains("•\t\u{5F15}\u{7528}\u{91CC}\u{7684}\u{9879}\u{76EE}\u{4E00}"))
        // List inside the quote must be indented past the quote gutter.
        let text = prose.plain as NSString
        let style = prose.attributed.attribute(
            .paragraphStyle,
            at: text.range(of: "•\t").location,
            effectiveRange: nil
        ) as? NSParagraphStyle
        XCTAssertGreaterThan(style?.headIndent ?? -1, 13)
    }

    func testQuoteWithCodeBlockFallsBackToComplexQuote() {
        let markdown = """
        > \u{5F15}\u{7528}\u{6587}\u{5B57}
        >
        > ```swift
        > let x = 1
        > ```
        """
        let hasComplexQuote = groups(markdown).contains {
            if case .complexBlockQuote = $0 { return true }
            return false
        }
        XCTAssertTrue(hasComplexQuote)
    }

    // MARK: - Signature sensitivity

    func testFoldedListSignatureChangesWithNesting() {
        func proseSignature(_ markdown: String) -> UInt64? {
            for group in groups(markdown) {
                if case let .prose(_, _, _, signature) = group { return signature }
            }
            return nil
        }
        XCTAssertNotEqual(
            proseSignature("- A\n- B"),
            proseSignature("- A\n  - B"),
            "nesting structure must change the prose signature"
        )
    }
}
