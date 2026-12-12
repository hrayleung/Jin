import XCTest
@testable import Jin

final class MarkdownRenderPreparationTests: XCTestCase {
    func testRepairsScreenshotStyleHeadingsListsRulesAndInlineTable() {
        let input = """
        Here are the top news headlines for **April24,2026**:
        ### 🌍 World / Geopolitics- **U.S.–Iran Tensions:** President Trump has ordered U.S. forces to respond.
        - **Iranian Response:** Mojtaba Khamenei dismissed reports.
        ---
        ## 🇮🇳 India- **Politics:** The BJP has hit back at Rahul Gandhi.
        🔗 Cross-Cutting Themes| Theme | Description |
        |------|-------------|| Autonomous Systems | Moving from pilots |
        """

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertTrue(result.didChange)
        XCTAssertEqual(result.diagnostics.repairMode, .repaired)
        XCTAssertLessThanOrEqual(result.diagnostics.anomalyScoreAfter, result.diagnostics.anomalyScoreBefore)
        XCTAssertTrue(result.text.contains("### 🌍 World / Geopolitics\n- **U.S.–Iran Tensions:**"))
        XCTAssertTrue(result.text.contains("## 🇮🇳 India\n- **Politics:**"))
        XCTAssertTrue(result.text.contains("🔗 Cross-Cutting Themes\n\n| Theme | Description |"))
        XCTAssertTrue(result.text.contains("|------|-------------|\n| Autonomous Systems | Moving from pilots |"))
    }

    func testRepairsContentDetectedAnomaliesWithoutModelID() {
        let input = """
        ##5. Keep exact malformed output
        Text- Not a list---
        |------|-------------|
        """

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertTrue(result.didChange)
        XCTAssertEqual(result.diagnostics.repairMode, .repaired)
        XCTAssertTrue(result.text.contains("## 5. Keep exact malformed output"))
        XCTAssertTrue(result.text.contains("Text\n\n- Not a list"))
        XCTAssertTrue(result.text.contains("\n---\n"))
    }

    func testLeavesValidMarkdownUnchanged() {
        let input = """
        ## Valid heading

        - First item
        - Second item

        | Theme | Description |
        | --- | --- |
        | Autonomous Systems | Moving from pilots |
        """

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.diagnostics.repairMode, .none)
        XCTAssertEqual(result.text, input)
    }

    func testUnescapesLeadingEmphasisInUnicodeBulletLists() {
        let input = """
        • \\*Iran talks / Middle East:\\*
        The White House says talks may happen.

        • \\*\\*Markets:\\*\\*
        Stocks hit records.
        """

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertTrue(result.didChange)
        XCTAssertLessThan(result.diagnostics.anomalyScoreAfter, result.diagnostics.anomalyScoreBefore)
        XCTAssertTrue(result.text.contains("• *Iran talks / Middle East:*"))
        XCTAssertTrue(result.text.contains("• **Markets:**"))
    }

    func testUnescapesAllEscapedEmphasisRunsInOneLine() {
        let input = "- \\*\\*\u{8981}\u{70B9}\u{4E00}\\*\\*：\u{8BF4}\u{660E}\u{6587}\u{5B57}，\u{4EE5}\u{53CA} \\*\\*\u{8981}\u{70B9}\u{4E8C}\\*\\*：\u{8865}\u{5145}\u{8BF4}\u{660E}。"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertTrue(result.didChange)
        XCTAssertTrue(result.text.contains("**\u{8981}\u{70B9}\u{4E00}**"), "first run not unescaped: \(result.text.debugDescription)")
        XCTAssertTrue(result.text.contains("**\u{8981}\u{70B9}\u{4E8C}**"), "second run not unescaped: \(result.text.debugDescription)")
        XCTAssertFalse(result.text.contains("\\*"))
    }

    func testDoesNotUnescapeMidSentenceLiteralAsterisksOnUngatedLine() {
        // A line that does NOT start with an escaped run means the escapes
        // are intentional literals (e.g. teaching markdown syntax).
        let input = "\u{8F93}\u{5165} \\*\u{659C}\u{4F53}\\* \u{5373}\u{53EF}\u{663E}\u{793A}\u{661F}\u{53F7}。"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertEqual(result.text, input)
    }

    func testDoesNotRewriteModelTextQualityIssues() {
        let input = "The result was announced on April24,2026, involved of30 billion rupees, and mentioned age92."

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotUnescapeEscapedEmphasisInsideInlineCode() {
        let input = "Use `\\*literal\\*` when explaining escaped emphasis."

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotNormalizeInsideFencedCodeBlocks() {
        let input = """
        ```markdown
        ##5. Keep literal- Not a list---
        |------|-------------|
        ```
        ##6. Fix this
        """

        let normalized = MarkdownRenderPreparation.prepare(input)

        XCTAssertTrue(normalized.contains("##5. Keep literal- Not a list---"))
        XCTAssertTrue(normalized.contains("|------|-------------|"))
        XCTAssertTrue(normalized.contains("## 6. Fix this"))
    }

    func testMixedFenceDelimiterInsideCodeBlockDoesNotEndProtection() {
        let input = """
        ```markdown
        ~~~
        ##5. Keep literal- Not a list---
        ```
        ##6. Fix this
        """

        let normalized = MarkdownRenderPreparation.prepare(input)

        XCTAssertTrue(normalized.contains("##5. Keep literal- Not a list---"))
        XCTAssertTrue(normalized.contains("## 6. Fix this"))
    }

    func testLongerFenceRequiresMatchingLengthClosingFence() {
        let input = """
        ````markdown
        ```swift
        ##5. Keep literal- Not a list---
        ```
        ````
        ##6. Fix this
        """

        let normalized = MarkdownRenderPreparation.prepare(input)

        XCTAssertTrue(normalized.contains("##5. Keep literal- Not a list---"))
        XCTAssertTrue(normalized.contains("## 6. Fix this"))
    }

    func testDoesNotNormalizeInsideDisplayMathBlocks() {
        let input = """
        $$
        ##5. Keep literal- Not a list---
        $$
        ##6. Fix this
        """

        let normalized = MarkdownRenderPreparation.prepare(input)

        XCTAssertTrue(normalized.contains("##5. Keep literal- Not a list---"))
        XCTAssertTrue(normalized.contains("## 6. Fix this"))
    }

    func testStreamingPreparationDoesNotDependOnHardBreakPreference() {
        let input = """
        ##7. Cloud & AI InfrastructureToken costs have dropped.
        Strategic hybrid cloud- cloud for elasticity
        """

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)

        XCTAssertTrue(result.didChange)
        XCTAssertTrue(result.text.contains("## 7. Cloud & AI Infrastructure\nToken costs have dropped."))
        XCTAssertTrue(result.text.contains("Strategic hybrid cloud\n- cloud for elasticity"))
    }

    func testLeavesOrdinaryPipeTextUnchanged() {
        let input = "This paragraph talks about CLI | REST API | MCP Server usage without a table."

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    // MARK: - Screenshot regression: italic must not turn into a fake bullet

    func testDoesNotBreakValidItalicIntoBulletStreaming() {
        let input = "That said... yeah, there *is* some naivety here."
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertEqual(result.text, input, "italic *is* must survive intact")
        XCTAssertFalse(result.text.contains("\n* "))
    }

    func testDoesNotBreakValidItalicIntoBulletFinal() {
        let input = "That said... yeah, there *is* some naivety here."
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotBreakValidWillItalic() {
        let input = "But you *will* be if you keep letting it control your happiness."
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertEqual(result.text, input)
    }

    func testStillBreaksGenuineEmbeddedDashBullets() {
        // Real malformed: `Apples- bananas- cherries` should still split into
        // bullets — this regex transform must keep working for non-emphasis
        // candidates. Block-spacing then inserts a blank line before the
        // first list item.
        let input = "Fruits include apples- bananas- cherries"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)
        XCTAssertTrue(result.didChange)
        XCTAssertTrue(result.text.contains("apples\n\n- bananas"))
        XCTAssertTrue(result.text.contains("- bananas\n- cherries"))
    }

    // MARK: - Streaming completion: auto-close unclosed inline markers

    func testClosesUnclosedItalicAtParagraphEnd() {
        let input = "*hello\n\nworld"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertEqual(result.text, "*hello*\n\nworld")
    }

    func testClosesUnclosedBoldAtParagraphEnd() {
        let input = "**hello\n\nworld"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertEqual(result.text, "**hello**\n\nworld")
    }

    func testClosesUnclosedItalicAtEndOfStream() {
        // Mid-stream: trailing unclosed `*` gets closed for stable display.
        let input = "The next *step"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertEqual(result.text, "The next *step*")
    }

    func testClosesUnclosedFenceAtEndOfStream() {
        let input = "Here is code:\n```python\nprint(1)"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertTrue(result.text.hasSuffix("\n```"), "expected closing fence appended; got: \(result.text)")
        XCTAssertTrue(result.text.contains("```python\nprint(1)"))
    }

    func testDoesNotCloseInsideValidMultilineEmphasis() {
        // Soft-break inside one paragraph: emphasis is balanced; no synthetic close.
        let input = "*line1\nline2*"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertEqual(result.text, input)
    }

    func testStreamingMidEmphasisIsClosedOnEveryContentPrefix() {
        // After the `*` is followed by at least one non-whitespace character,
        // every subsequent streaming prefix must render with the italic auto-
        // closed (mainstream LLM-chat behavior — no flashing literal `*`).
        let full = "The next *step* is clear."
        let openIdx = full.firstIndex(of: "*")!
        let firstContentIdx = full.index(after: openIdx)
        let lengths = stride(
            from: full.distance(from: full.startIndex, to: firstContentIdx) + 1,
            through: full.count,
            by: 1
        )
        for length in lengths {
            let prefix = String(full.prefix(length))
            let result = MarkdownRenderPreparation.prepareForRender(prefix, isStreaming: true)
            let asterisks = result.text.filter { $0 == "*" }.count
            XCTAssertEqual(
                asterisks % 2,
                0,
                "prefix \(prefix.debugDescription) → \(result.text.debugDescription) has unbalanced *"
            )
        }
    }

    func testIntraWordUnderscoreIsNotMistakenForEmphasis() {
        // `snake_case_thing` must not trigger any repair or completion.
        let input = "Use snake_case_thing for variable names."
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testInlineCodeWithAsterisksIsLeftAlone() {
        let input = "Use `*foo*` literally to mean the literal asterisks."
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testCleanProseIsBypassedEntirely() {
        let input = "Yeah, maybe a little.\n\nBut not in the way you think."
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    // MARK: - Smushed `**bold title**` at end of heading line

    func testSplitsSmushedBoldTitleInH2WithEmojiPrefix() {
        let input = "## 🌍 Major Stories**Trump-Xi Summit in Beijing**"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertTrue(result.didChange)
        XCTAssertEqual(result.diagnostics.repairMode, .repaired)
        XCTAssertLessThan(result.diagnostics.anomalyScoreAfter, result.diagnostics.anomalyScoreBefore)
        XCTAssertTrue(result.text.contains("## 🌍 Major Stories\n**Trump-Xi Summit in Beijing**"))
    }

    func testSplitsSmushedBoldTitleAcrossMultipleSectionsScreenshotInput() {
        let input = """
        ## 🌍 Major Stories**Trump-Xi Summit in Beijing**
        President Trump is meeting with Xi Jinping in Beijing.

        **China Gains Edge on U.S. Amid Iran War**
        A confidential U.S. intelligence assessment circulating during the trip.

        ## 🏛️ U.S. News**Alex Murdaugh Convictions Overturned**
        The South Carolina Supreme Court overturned the murder convictions.

        ## 🌐 International**Kyiv Under Attack**
        Russian missiles and drones pounded Kyiv overnight.
        """

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertTrue(result.didChange)
        XCTAssertTrue(result.text.contains("## 🌍 Major Stories\n**Trump-Xi Summit in Beijing**"))
        XCTAssertTrue(result.text.contains("## 🏛️ U.S. News\n**Alex Murdaugh Convictions Overturned**"))
        XCTAssertTrue(result.text.contains("## 🌐 International\n**Kyiv Under Attack**"))
        // Already-correct subsection titles must not be duplicated or mangled.
        let correctOccurrences = result.text.components(separatedBy: "**China Gains Edge on U.S. Amid Iran War**").count - 1
        XCTAssertEqual(correctOccurrences, 1)
    }

    func testSplitsSmushedBoldTitleWhileStreaming() {
        let input = "## 🌍 Major Stories**Trump-Xi Summit in Beijing**"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertTrue(result.text.contains("## 🌍 Major Stories\n**Trump-Xi Summit in Beijing**"))
    }

    func testSplitsSmushedBoldTitleAtOtherHeadingLevels() {
        let h1Input = "# Top Section**Multi Word Subtitle Here**"
        let h1Result = MarkdownRenderPreparation.prepareForRender(h1Input, isStreaming: false)
        XCTAssertTrue(h1Result.text.contains("# Top Section\n**Multi Word Subtitle Here**"))

        let h3Input = "### Sub Section**Multi Word Subtitle Here**"
        let h3Result = MarkdownRenderPreparation.prepareForRender(h3Input, isStreaming: false)
        XCTAssertTrue(h3Result.text.contains("### Sub Section\n**Multi Word Subtitle Here**"))
    }

    func testDoesNotSplitHeadingWithSpacedBoldFollowedByPunctuation() {
        let input = "## Welcome to **Jin**!"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)
        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotSplitHeadingWithSpacedBoldReference() {
        let input = "## See **Section 3.2 for details**"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)
        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotSplitHeadingStartingWithBold() {
        let input = "## **Important multi word**: update available"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)
        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotSplitShortBoldAbbreviation() {
        let input = "## Note**TODO**"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)
        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotSplitSmushedSingleWordBold() {
        let input = "## Section**Subtitle**"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)
        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotSplitPunctuationLedBoldSubtitleInHeading() {
        let input = "### \u{7B2C}\u{4E00}\u{90E8}\u{5206}：MaxLinear**—— subtitle here**"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
        XCTAssertFalse(result.text.contains("MaxLinear\n**"))
    }

    func testDoesNotSplitWhenBoldNotAtEndOfLine() {
        let input = "## Section**Bold word here**More text after"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)
        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotSplitStreamingPartialBeforeClosingMarkers() {
        // Closing `**` hasn't arrived yet — the detector requires it at end
        // of line, so during streaming the smushed heading stays as one line
        // until the next chunk fills in the close.
        let input = "## 🌍 Major Stories**Trump-Xi Summit in Beij"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertFalse(result.text.contains("## 🌍 Major Stories\n**"))
    }

    func testStreamingUnclosedBoldHeadingStillGetsSyntheticClose() {
        let input = "## Foo**Bar Baz"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)

        XCTAssertTrue(result.didChange)
        XCTAssertEqual(result.text, "## Foo**Bar Baz**")
    }

    func testDoesNotSplitEscapedSmushedBoldMarkerInHeading() {
        let input = #"## Title\**not bold text**"#

        let finalResult = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)
        XCTAssertFalse(finalResult.didChange)
        XCTAssertEqual(finalResult.text, input)

        let streamingResult = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)
        XCTAssertFalse(streamingResult.didChange)
        XCTAssertEqual(streamingResult.text, input)
    }

    func testDoesNotSplitBoldInsideInlineCode() {
        let input = "## Use `**foo bar baz**` literally"
        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)
        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    // MARK: - CJK-glued embedded heading / ordered-list-marker repairs

    func testSplitsCJKGluedEmbeddedHeading() {
        let input = "##\u{4E8C}、\u{8457}\u{540D}\u{4E8B}\u{4EF6}\u{4E0E}\u{6295}\u{8D44}\u{6218}\u{5F79}###1.\u{65E9}\u{671F}\u{6210}\u{540D}\u{4F5C}：\u{9EA6}\u{5F53}\u{52B3}\u{4E0E}\u{52A0}\u{62FF}\u{5927}\u{592A}\u{5E73}\u{6D0B}\u{94C1}\u{8DEF}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertTrue(result.didChange)
        XCTAssertEqual(result.diagnostics.repairMode, .repaired)
        XCTAssertLessThan(result.diagnostics.anomalyScoreAfter, result.diagnostics.anomalyScoreBefore)
        XCTAssertTrue(
            result.text.contains("## \u{4E8C}、\u{8457}\u{540D}\u{4E8B}\u{4EF6}\u{4E0E}\u{6295}\u{8D44}\u{6218}\u{5F79}\n### 1.\u{65E9}\u{671F}\u{6210}\u{540D}\u{4F5C}：\u{9EA6}\u{5F53}\u{52B3}\u{4E0E}\u{52A0}\u{62FF}\u{5927}\u{592A}\u{5E73}\u{6D0B}\u{94C1}\u{8DEF}"),
            "expected CJK-glued ### to be split; got: \(result.text.debugDescription)"
        )
    }

    func testSplitsWhitespaceSeparatedEmbeddedHeadingConservatively() {
        let input = "\u{80CC}\u{666F}\u{8BF4}\u{660E} ###\u{4E0B}\u{4E00}\u{8282}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertTrue(result.didChange)
        XCTAssertEqual(result.text, "\u{80CC}\u{666F}\u{8BF4}\u{660E}\n\n### \u{4E0B}\u{4E00}\u{8282}")
    }

    func testDoesNotSplitInlineCJKDoubleHashProse() {
        let input = "\u{8FD9}\u{662F}\u{666E}\u{901A}\u{6BB5}\u{843D}，C\u{8BED}\u{8A00}\u{7684}##\u{8FD0}\u{7B97}\u{7B26}\u{7528}\u{4E8E}\u{5B8F}\u{62FC}\u{63A5}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.diagnostics.repairMode, .none)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotSplitSpacedInlineCJKDoubleHashProse() {
        let input = "\u{8FD9}\u{662F}\u{666E}\u{901A}\u{6BB5}\u{843D}，C\u{8BED}\u{8A00}\u{7684} ##\u{8FD0}\u{7B97}\u{7B26}\u{7528}\u{4E8E}\u{5B8F}\u{62FC}\u{63A5}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.diagnostics.repairMode, .none)
        XCTAssertEqual(result.text, input)
    }

    func testSplitsCJKGluedOrderedListMarkerInHeading() {
        let input = "##\u{4E09}、\u{6295}\u{8D44}\u{98CE}\u{683C}\u{4E0E}\u{6301}\u{4ED3}\u{7279}\u{70B9}1. **\u{6781}\u{5EA6}\u{96C6}\u{4E2D}**：\u{901A}\u{5E38}\u{5C06}\u{8D44}\u{91D1}\u{96C6}\u{4E2D}\u{5728}5–10\u{53EA}\u{9AD8}\u{5EA6}\u{786E}\u{4FE1}\u{7684}\u{80A1}\u{7968}\u{4E0A}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertTrue(result.didChange)
        XCTAssertEqual(result.diagnostics.repairMode, .repaired)
        XCTAssertLessThan(result.diagnostics.anomalyScoreAfter, result.diagnostics.anomalyScoreBefore)
        XCTAssertTrue(
            result.text.contains("## \u{4E09}、\u{6295}\u{8D44}\u{98CE}\u{683C}\u{4E0E}\u{6301}\u{4ED3}\u{7279}\u{70B9}\n1. **\u{6781}\u{5EA6}\u{96C6}\u{4E2D}**："),
            "expected CJK-glued ordered-list marker to be split out of heading; got: \(result.text.debugDescription)"
        )
    }

    func testCJKEmphasisBoundaryDoesNotInsertZeroWidthSpaceBeforeTrailingPunctuation() {
        let input = "1. **\u{6781}\u{5EA6}\u{96C6}\u{4E2D}**：\u{901A}\u{5E38}\u{5C06}\u{8D44}\u{91D1}\u{96C6}\u{4E2D}\u{5728}5–10\u{53EA}\u{9AD8}\u{5EA6}\u{786E}\u{4FE1}\u{7684}\u{80A1}\u{7968}\u{4E0A}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testHeadingOnlyOrderedListRepairDoesNotScanSplitBodyLine() {
        let input = "## \u{6807}\u{9898}- \u{9879}\u{76EE} \u{4E2D}\u{6982}\u{80A1}1. \u{662F}\u{666E}\u{901A}\u{53E5}\u{5B50}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertTrue(result.didChange)
        XCTAssertTrue(result.text.contains("## \u{6807}\u{9898}\n- \u{9879}\u{76EE} \u{4E2D}\u{6982}\u{80A1}1. \u{662F}\u{666E}\u{901A}\u{53E5}\u{5B50}"))
        XCTAssertFalse(result.text.contains("\n1. \u{662F}\u{666E}\u{901A}\u{53E5}\u{5B50}"))
    }

    func testCJKGluedTransformsApplyDuringStreaming() {
        let input = "##\u{4E8C}、\u{8457}\u{540D}\u{4E8B}\u{4EF6}\u{4E0E}\u{6295}\u{8D44}\u{6218}\u{5F79}###1.\u{65E9}\u{671F}\u{6210}\u{540D}\u{4F5C}：\u{9EA6}\u{5F53}\u{52B3}\u{4E0E}\u{52A0}\u{62FF}\u{5927}\u{592A}\u{5E73}\u{6D0B}\u{94C1}\u{8DEF}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)

        XCTAssertTrue(result.didChange)
        XCTAssertTrue(
            result.text.contains("## \u{4E8C}、\u{8457}\u{540D}\u{4E8B}\u{4EF6}\u{4E0E}\u{6295}\u{8D44}\u{6218}\u{5F79}\n### 1.\u{65E9}\u{671F}\u{6210}\u{540D}\u{4F5C}：\u{9EA6}\u{5F53}\u{52B3}\u{4E0E}\u{52A0}\u{62FF}\u{5927}\u{592A}\u{5E73}\u{6D0B}\u{94C1}\u{8DEF}"),
            "streaming repair should split the same way; got: \(result.text.debugDescription)"
        )
    }

    func testDoesNotSplitNonHeadingCJKOrderedListMarker() {
        // Heading-gated repair must not fire on regular paragraphs that happen
        // to contain a digit glued to a Han character. Splitting
        // those would turn ordinary prose into spurious list items.
        let input = "\u{8FD9}\u{662F}\u{4E00}\u{6BB5}\u{666E}\u{901A}\u{6BB5}\u{843D}1. \u{5217}\u{4E3E}\u{4E00}\u{4E0B}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testLeavesCleanCJKHeadingUnchanged() {
        let input = """
        ## \u{56DB}、\u{603B}\u{7ED3}

        \u{6F58}\u{5174}\u{5E7F}\u{573A}\u{662F}\u{534E}\u{5C14}\u{8857}\u{6700}\u{5177}\u{620F}\u{5267}\u{6027}\u{7684}\u{5BF9}\u{51B2}\u{57FA}\u{91D1}。
        """

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotSplitTableRowOnEscapedAsteriskBullet() {
        // Regression: `A\*` (the model escaped the asterisk to print "A*") was
        // mistaken for an embedded bullet (` * level…`), splitting the table row
        // into a one-cell row plus a stray bullet list. The escaped marker must
        // stay literal so the row survives intact.
        let input = """
        | \u{7EF4}\u{5EA6} | NSDI | MobiHoc |
        | :--- | :--- | :--- |
        | **CORE Ranking** | A / A\\* \u{7EA7}\u{522B}（\u{7CFB}\u{7EDF}\u{65B9}\u{5411}\u{516C}\u{8BA4}\u{7684}\u{6BBF}\u{5802}\u{7EA7}\u{4F1A}\u{8BAE}） | B \u{7EA7}\u{522B}（\u{5386}\u{53F2}\u{4E0A}\u{66FE}\u{4E3A} A \u{7EA7}，\u{504F}\u{91CD}\u{7406}\u{8BBA}） |
        """

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.text.contains("\n* "), "escaped \\* must not become a bullet; got: \(result.text.debugDescription)")
        XCTAssertTrue(
            result.text.contains("| **CORE Ranking** | A / A\\* \u{7EA7}\u{522B}（\u{7CFB}\u{7EDF}\u{65B9}\u{5411}\u{516C}\u{8BA4}\u{7684}\u{6BBF}\u{5802}\u{7EA7}\u{4F1A}\u{8BAE}） | B \u{7EA7}\u{522B}（\u{5386}\u{53F2}\u{4E0A}\u{66FE}\u{4E3A} A \u{7EA7}，\u{504F}\u{91CD}\u{7406}\u{8BBA}） |"),
            "table row should remain on one line; got: \(result.text.debugDescription)"
        )
    }

    func testDoesNotSplitDigitGluedPlusMarkerInCJKProse() {
        // Regression: `600+ papers per year` — the `+` after a digit is a count, not a
        // bullet. It was splitting `（600+ papers per year）` into a paragraph plus a
        // stray bullet list (`+ papers）…`).
        let input = "\u{867D}\u{7136}\u{8FD1}\u{5E74}\u{6765}\u{968F}\u{7740}\u{6295}\u{7A3F}\u{91CF}\u{6FC0}\u{589E}（\u{6BCF}\u{5E74} 600+ \u{7BC7}），\u{5F55}\u{7528}\u{8BBA}\u{6587}\u{6570}\u{91CF}\u{6709}\u{6240}\u{589E}\u{52A0}。"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.diagnostics.repairMode, .none)
        XCTAssertEqual(result.text, input)
        XCTAssertFalse(result.text.contains("\n+ "))
    }

    func testDoesNotSplitDigitGluedDashMarkerInCJKProse() {
        let input = "\u{5F55}\u{7528}\u{7387}\u{5728} 600- \u{7BC7}\u{4E4B}\u{95F4}\u{6CE2}\u{52A8}。"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.text.contains("\n- "), "digit-glued dash must not become a bullet; got: \(result.text.debugDescription)")
    }

    func testDoesNotSplitTableRowOnCJKClosingParenPlusOperator() {
        // Regression: cell text `（NUMA）+ more strategies` matches the embedded-bullet
        // pattern (`）+ more`). Splitting mid-row ends the GFM table early and
        // dumps later rows as pipe prose under a stray list item.
        let controlRow = "| **\u{63A7}\u{5236}\u{8303}\u{56F4}** | \u{4EC5} CPU affinity | CPU + \u{5185}\u{5B58}\u{8282}\u{70B9}（NUMA）+ \u{66F4}\u{591A}\u{7B56}\u{7565} |"
        let mandatoryRow = "| **\u{5F3A}\u{5236}\u{6027}** | \u{8F83}\u{5F31}（\u{8FDB}\u{7A0B}\u{53EF}\u{81EA}\u{884C}\u{4FEE}\u{6539}） | \u{5F3A}（\u{8986}\u{76D6} affinity \u{8BBE}\u{7F6E}） |"
        let structureRow = "| **\u{5C42}\u{6B21}/\u{7ED3}\u{6784}** | \u{65E0} | \u{652F}\u{6301}\u{5D4C}\u{5957}、exclusive \u{7B49} |"
        let input = """
        | \u{65B9}\u{9762} | taskset | cpuset |
        | --- | --- | --- |
        \(controlRow)
        \(mandatoryRow)
        \(structureRow)
        """

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange, "intact table must not open repair; got: \(result.text.debugDescription)")
        XCTAssertEqual(result.diagnostics.repairMode, .none)
        XCTAssertFalse(result.text.contains("\n+ "), "CJK ）+ operator must not become a bullet; got: \(result.text.debugDescription)")
        XCTAssertTrue(result.text.contains(controlRow), "control-range row must stay on one line; got: \(result.text.debugDescription)")
        XCTAssertTrue(result.text.contains(mandatoryRow), "mandatory row must remain; got: \(result.text.debugDescription)")
        XCTAssertTrue(result.text.contains(structureRow), "structure row must remain; got: \(result.text.debugDescription)")
    }

    func testDoesNotSplitTableRowOnOrderedListLikeCell() {
        let row = "| \u{6B65}\u{9AA4} | \u{8BF4}\u{660E} | 1. \u{521D}\u{59CB}\u{5316}\u{7F13}\u{5B58}\u{540E}\u{7EE7}\u{7EED} |"
        let input = """
        | A | B | C |
        | --- | --- | --- |
        \(row)
        """

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.text.contains("\n1. "), "ordered marker inside table cell must not split; got: \(result.text.debugDescription)")
        XCTAssertTrue(result.text.contains(row), "ordered-list-like cell row must stay intact; got: \(result.text.debugDescription)")
    }

    func testDoesNotSplitTableRowWithoutEdgePipesOnCJKPlusOperator() {
        // GFM allows rows without leading/trailing pipes. The shatter guard
        // must still treat them as table rows so `）+ ` is not bullet-split.
        let controlRow = "\u{63A7}\u{5236}\u{8303}\u{56F4} | \u{4EC5} CPU affinity | CPU + \u{5185}\u{5B58}\u{8282}\u{70B9}（NUMA）+ \u{66F4}\u{591A}\u{7B56}\u{7565}"
        let mandatoryRow = "\u{5F3A}\u{5236}\u{6027} | \u{8F83}\u{5F31}（\u{8FDB}\u{7A0B}\u{53EF}\u{81EA}\u{884C}\u{4FEE}\u{6539}） | \u{5F3A}（\u{8986}\u{76D6} affinity \u{8BBE}\u{7F6E}）"
        let input = """
        \u{65B9}\u{9762} | taskset | cpuset
        --- | --- | ---
        \(controlRow)
        \(mandatoryRow)
        """

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.text.contains("\n+ "), "no-edge-pipe table row must not bullet-split; got: \(result.text.debugDescription)")
        XCTAssertTrue(result.text.contains(controlRow), "control row must stay on one line; got: \(result.text.debugDescription)")
        XCTAssertTrue(result.text.contains(mandatoryRow), "mandatory row must remain; got: \(result.text.debugDescription)")
        XCTAssertTrue(
            MarkdownRenderPreparation.looksLikeTableRow(controlRow),
            "no-edge-pipe control row should be detected as a table row"
        )
    }

    func testOrdinaryPipeProseIsNotTreatedAsTableRow() {
        let prose = "This paragraph talks about CLI | REST API | MCP Server usage without a table."
        XCTAssertFalse(
            MarkdownRenderPreparation.looksLikeTableRow(prose),
            "sentence-like pipe prose must not be classified as a table row"
        )
    }
}
