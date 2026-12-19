import XCTest
@testable import Jin

final class MarkdownLinearScanRegressionTests: XCTestCase {
    func testReportedCJKHeadingListAndTableAnswerParsesPromptly() async {
        let input = """
        **\u{6709}\u{7684}，\u{800C}\u{4E14}\u{73B0}\u{5728}\u{8FDC}\u{7A0B} IDE \u{5DF2}\u{7ECF}\u{5377}\u{5F97}\u{5F88}\u{6210}\u{719F}\u{4E86}。 **

        B \u{8FD9}\u{79CD}「\u{591A}\u{53F0}\u{670D}\u{52A1}\u{5668}\u{5929}\u{5929}\u{76F4}\u{63A5} SSH \u{4E0A}\u{53BB}\u{6539}\u{5206}\u{5E03}\u{5F0F}\u{72B6}\u{6001}\u{673A}（\u{8FD8}\u{662F} Scala）」\u{7684}\u{573A}\u{666F}，\u{5176}\u{5B9E}**\u{5B8C}\u{5168}\u{6709}\u{5408}\u{9002}\u{7684} IDE**，\u{53EA}\u{662F}\u{4ED6}\u{9009}\u{62E9}\u{4E86} nvim \u{800C}\u{5DF2}。\u{4E0B}\u{9762}\u{6309}「\u{771F}\u{6B63}\u{80FD}\u{7528}、\u{4E0D}\u{62D6}\u{540E}\u{817F}」\u{7684}\u{6807}\u{51C6}\u{7ED9}\u{4F60}\u{6392}\u{4E2A}\u{5E8F}：

        ### 1. \u{6700}\u{63A8}\u{8350}\u{7ED9} B \u{8FD9}\u{79CD}\u{4EBA}\u{7684}：VS Code Remote - SSH + Metals（Scala）
        - **\u{4F53}\u{9A8C}**：\u{672C}\u{5730} VS Code \u{754C}\u{9762}，\u{4EE3}\u{7801}、\u{7EC8}\u{7AEF}、Git、\u{8C03}\u{8BD5}\u{5168}\u{5728}\u{8FDC}\u{7A0B}\u{670D}\u{52A1}\u{5668}\u{4E0A}\u{8DD1}。
        - \u{591A}\u{53F0}\u{670D}\u{52A1}\u{5668}？\u{76F4}\u{63A5}\u{52A0}\u{591A}\u{4E2A} SSH target，\u{4E00}\u{952E}\u{5207}\u{6362}，\u{8DDF} tmux \u{8DF3} session \u{4E00}\u{6837}\u{5FEB}。
        - Scala \u{652F}\u{6301}：Metals \u{63D2}\u{4EF6}\u{73B0}\u{5728}\u{5DF2}\u{7ECF}\u{975E}\u{5E38}\u{5F3A}（\u{8BED}\u{4E49}\u{9AD8}\u{4EAE}、\u{8DF3}\u{8F6C}、\u{91CD}\u{6784}、\u{8C03}\u{8BD5}\u{90FD}\u{4E1D}\u{6ED1}）。
        - \u{8D44}\u{6E90}：\u{672C}\u{5730}\u{51E0}\u{4E4E}\u{4E0D}\u{5403}\u{5185}\u{5B58}，\u{6240}\u{6709}\u{7F16}\u{8BD1}/\u{7D22}\u{5F15}\u{90FD}\u{5728}\u{670D}\u{52A1}\u{5668}\u{4E0A}。
        - lazygit \u{4E5F}\u{80FD}\u{76F4}\u{63A5}\u{5728} VS Code \u{96C6}\u{6210}\u{7EC8}\u{7AEF}\u{91CC}\u{7528}。
        - **\u{5F88}\u{591A}\u{4EBA}\u{4ECE} nvim \u{5207}\u{8FC7}\u{6765}\u{540E}\u{5C31}\u{56DE}\u{4E0D}\u{53BB}\u{4E86}**，\u{5C24}\u{5176}\u{662F}\u{8981}\u{770B}\u{590D}\u{6742} call hierarchy \u{6216} debug \u{72B6}\u{6001}\u{673A}\u{7684}\u{65F6}\u{5019}。

        ### 2. JetBrains \u{5B98}\u{65B9}\u{8FDC}\u{7A0B}\u{65B9}\u{6848}（Gateway / Remote Development）
        - CLion / IntelliJ / Fleet \u{90FD}\u{652F}\u{6301}。
        - 2023 \u{5E74}\u{540E}\u{5DF2}\u{7ECF}\u{5F88}\u{597D}\u{7528}\u{4E86}：\u{672C}\u{5730}\u{53EA}\u{8DD1} UI，\u{540E}\u{7AEF}（\u{7D22}\u{5F15}、\u{7F16}\u{8BD1}、\u{8C03}\u{8BD5}）\u{5168}\u{5728}\u{670D}\u{52A1}\u{5668}。
        - \u{5BF9} Scala：IntelliJ \u{7684} Scala \u{63D2}\u{4EF6}\u{4F9D}\u{7136}\u{662F}\u{4E1A}\u{754C}\u{6700}\u{5F3A}（\u{6BD4} Metals \u{8FD8}\u{5F3A}\u{4E00}\u{70B9}，\u{5C24}\u{5176}\u{662F}\u{9690}\u{5F0F}、\u{7C7B}\u{578B}\u{63A8}\u{65AD}）。
        - \u{591A}\u{673A}：\u{53EF}\u{4EE5}\u{540C}\u{65F6}\u{8FDE}\u{591A}\u{53F0}，\u{6216}\u{8005}\u{7528} Gateway \u{7BA1}\u{7406}。
        - **\u{7F3A}\u{70B9}**：\u{8FD8}\u{662F}\u{6BD4} VS Code \u{91CD}\u{4E00}\u{70B9}，\u{542F}\u{52A8}\u{548C}\u{540C}\u{6B65}\u{5076}\u{5C14}\u{4F1A}\u{5361}（\u{5C24}\u{5176}\u{662F}\u{8D85}\u{5927} monorepo）。
        - \u{4F46}\u{5982}\u{679C}\u{4F60}\u{9700}\u{8981}\u{5F3A}\u{529B}\u{91CD}\u{6784}、\u{6570}\u{636E}\u{5E93}\u{5DE5}\u{5177}、HTTP client \u{8FD9}\u{4E9B}，\u{5B83}\u{5B8C}\u{80DC}。

        ### 3. \u{7EAF}\u{7EC8}\u{7AEF}\u{515A}\u{8FDB}\u{9636}\u{7248}（B \u{73B0}\u{5728}\u{7528}\u{7684}\u{5347}\u{7EA7}）
        - nvim + remote LSP（\u{5DF2}\u{7ECF}\u{5728}\u{7528}）
        - \u{518D}\u{52A0} **nvim-remote** \u{6216} **distant.nvim**，\u{53EF}\u{4EE5}\u{76F4}\u{63A5}\u{628A}\u{672C}\u{5730} nvim \u{53D8}\u{6210}「\u{8FDC}\u{7A0B} IDE \u{524D}\u{7AEF}」。
        - \u{6216}\u{8005}\u{7528} **Helix** / **Zed**（Zed \u{7684} remote \u{4E5F}\u{5728}\u{5FEB}\u{901F}\u{5B8C}\u{5584}）。

        ### 4. \u{4E91} IDE（\u{4E0D}\u{592A}\u{9002}\u{5408} B）
        - GitHub Codespaces、Gitpod、Cursor Remote：\u{66F4}\u{9002}\u{5408}「\u{4ECE}\u{96F6}\u{62C9}\u{4ED3}\u{5E93}」，\u{4E0D}\u{9002}\u{5408}「\u{5DF2}\u{7ECF}\u{5728}\u{8DD1}\u{7684}\u{591A}\u{53F0}\u{751F}\u{4EA7}/\u{6D4B}\u{8BD5}\u{670D}\u{52A1}\u{5668}\u{4E0A}\u{76F4}\u{63A5}\u{6539}」。

        ### \u{771F}\u{5B9E}\u{5BF9}\u{6BD4}（\u{9488}\u{5BF9} B \u{7684}\u{573A}\u{666F}）

        | \u{65B9}\u{6848}                  | \u{591A}\u{673A}\u{5207}\u{6362}\u{901F}\u{5EA6} | Scala \u{652F}\u{6301} | \u{8D44}\u{6E90}\u{5360}\u{7528} | \u{8C03}\u{8BD5}\u{72B6}\u{6001}\u{673A} | \u{5B66}\u{4E60}\u{6210}\u{672C} | B \u{4F1A}\u{4E0D}\u{4F1A}\u{7528}？ |
        |-----------------------|--------------|------------|----------|------------|----------|--------------|
        | **nvim + lazygit**    | ★★★★★        | ★★★★       | \u{6781}\u{4F4E}     | \u{9760}\u{65E5}\u{5FD7}     | \u{5DF2}\u{7CBE}\u{901A}   | \u{6B63}\u{5728}\u{7528}       |
        | **VS Code Remote-SSH**| ★★★★★        | ★★★★★      | \u{4F4E}       | \u{56FE}\u{5F62}\u{5316}\u{65AD}\u{70B9} | \u{6781}\u{4F4E}     | \u{5F88}\u{53EF}\u{80FD}\u{4F1A}     |
        | **JetBrains Gateway** | ★★★★         | ★★★★★      | \u{4E2D}       | \u{6700}\u{5F3A}       | \u{4F4E}       | \u{53EF}\u{80FD}\u{5ACC}\u{91CD}     |
        | \u{672C}\u{5730} IDE + \u{540C}\u{6B65}       | ★★           | ★★★★★      | \u{9AD8}       | \u{5F3A}         | -        | \u{7EDD}\u{5BF9}\u{4E0D}\u{7528}     |

        **\u{7ED3}\u{8BBA}：**
        - \u{6709}！\u{800C}\u{4E14} **VS Code Remote-SSH + Metals** \u{51E0}\u{4E4E}\u{662F}\u{4E3A} B \u{8FD9}\u{79CD}\u{4EBA}\u{91CF}\u{8EAB}\u{5B9A}\u{505A}\u{7684}。
        - \u{5F88}\u{591A}\u{548C} B \u{4E00}\u{6837}\u{7684}\u{5206}\u{5E03}\u{5F0F}/Scala \u{5927}\u{4F6C}，\u{73B0}\u{5728}\u{90FD}\u{662F}「nvim \u{5199}\u{5C0F}\u{6539}\u{52A8} + VS Code Remote \u{505A}\u{590D}\u{6742}\u{8C03}\u{8BD5}/\u{91CD}\u{6784}」\u{53CC}\u{4FEE}。
        - B \u{575A}\u{6301}\u{7EAF} nvim，\u{66F4}\u{591A}\u{662F}**\u{4FE1}\u{4EF0} + \u{6781}\u{81F4}\u{6548}\u{7387}**，\u{4E0D}\u{662F}「\u{6CA1}\u{6709}\u{5408}\u{9002}\u{7684} IDE」。

        \u{5982}\u{679C}\u{4F60}\u{4E5F}\u{662F}\u{8FD9}\u{79CD}\u{591A}\u{673A}\u{670D}\u{52A1}\u{5668} coding \u{7684}，\u{6211}\u{5F3A}\u{70C8}\u{5EFA}\u{8BAE}\u{5148}\u{8BD5}\u{4E00}\u{4E0B} VS Code Remote-SSH，5 \u{5206}\u{949F}\u{5C31}\u{80FD}\u{8FDE}\u{4E0A}，\u{4F53}\u{9A8C}\u{4F1A}\u{8BA9}\u{4F60}\u{91CD}\u{65B0}\u{601D}\u{8003}「\u{8981}\u{4E0D}\u{8981}\u{5F7B}\u{5E95}\u{629B}\u{5F03} IDE」。

        \u{8981}\u{4E0D}\u{8981}\u{6211}\u{76F4}\u{63A5}\u{7ED9}\u{4F60}\u{4E00}\u{5957}「Scala + \u{591A}\u{670D}\u{52A1}\u{5668}」\u{7684} VS Code Remote \u{6700}\u{4F73}\u{914D}\u{7F6E}？
        """
        let theme = await MainActor.run {
            MarkdownTheme.resolved(appFontFamily: "", codeFontFamily: "")
        }
        let key = NativeMarkdownCache.Key(
            markdownText: input,
            isStreaming: false,
            renderPlainText: false,
            appFontFamily: "",
            codeFontFamily: ""
        )

        let clock = ContinuousClock()
        let elapsed = clock.measure {
            let value = NativeMarkdownCache.compute(key: key, theme: theme)
            XCTAssertFalse(value.blocks.isEmpty)
            XCTAssertTrue(value.blocks.contains { block in
                if case .table = block { return true }
                return false
            })
        }

        XCTAssertLessThan(elapsed, .seconds(1))
    }

    func testMalformedDelimiterHeavyInputStaysBoundedAndLossless() {
        // Every backtick run has a unique length, so none can close another.
        // This is the adversarial shape that previously rescanned the complete
        // suffix once per opener in both preservation and tokenization.
        let backticks = (1...450)
            .map { String(repeating: "`", count: $0) }
            .joined(separator: "x")
        let strayDollars = String(repeating: "$a ", count: 4_000)
        let input = backticks + "\n" + strayDollars

        let clock = ContinuousClock()
        let elapsed = clock.measure {
            let preserved = MarkdownRenderPreparation.preserveInlineCode(in: input) { $0 }
            XCTAssertEqual(preserved, input)
            _ = MarkdownInlineTokenizer.tokenize(input)
            let mathSegments = InlineMath.split(strayDollars)
            XCTAssertEqual(mathSegments, [.text(strayDollars)])
            XCTAssertEqual(MarkdownInlineMathPreprocessor.prepare(input).text, input)
        }

        XCTAssertLessThan(elapsed, .seconds(3))
    }

    func testRegexReplacementWalksProtectedRangesInSourceOrder() {
        let input = Array(repeating: "*protected* - replace", count: 4_000)
            .joined(separator: "\n")
        let protectedRanges = MarkdownInlineTokenizer.emphasisRanges(in: input)

        let clock = ContinuousClock()
        let elapsed = clock.measure {
            let result = MarkdownRenderPreparation.replacingOutsideRanges(
                pattern: "-",
                in: input,
                protectedRanges: protectedRanges,
                with: "+"
            )
            XCTAssertEqual(result.filter { $0 == "+" }.count, 4_000)
            XCTAssertEqual(result.filter { $0 == "*" }.count, 8_000)
        }

        XCTAssertLessThan(elapsed, .seconds(3))
    }
}
