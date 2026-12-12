import Foundation

/// Corpus of real-LLM-shaped markdown documents for the no-text-loss suites.
///
/// `documents` must always pass every tier. `pendingFixDocuments` reproduce
/// known text-swallowing bugs — each entry names the fix that graduates it
/// into `documents`; the suites run them with the same assertions, so a fix
/// lands together with its corpus move (red → green).
enum MarkdownTextLossCorpus {
    struct Entry {
        let name: String
        let text: String
        /// True when the text contains `$…$` / `\(…\)` shapes — Tier 3 skips
        /// those because inline math legitimately collapses spans to U+FFFC.
        var containsInlineMathSyntax: Bool {
            text.contains("$") || text.contains("\\(")
        }
    }

    static let documents: [Entry] = [
        Entry(name: "cjkBoldFlanking", text: """
        **\u{65B0}\u{52A0}\u{5761}\u{56FD}\u{9645}\u{4EF2}\u{88C1}\u{4E2D}\u{5FC3}（SIAC）**\u{5BF9}\u{8BE5}\u{88C1}\u{51B3}\u{5177}\u{6709}\u{7BA1}\u{8F96}\u{6743}。**\u{7F8E}\u{56FD}\u{8054}\u{90A6}\u{50A8}\u{5907}\u{59D4}\u{5458}\u{4F1A}（Fed）**\u{7684}\u{51B3}\u{8BAE}\u{663E}\u{793A}，\
        \u{901A}\u{80C0}\u{538B}\u{529B}\u{4ECD}\u{7136}\u{5B58}\u{5728}。\u{4ED6}**——\u{526F}\u{6807}\u{9898}\u{91CC}\u{7684}\u{7834}\u{6298}\u{53F7}**\u{4E5F}\u{8981}\u{4FDD}\u{6301}\u{52A0}\u{7C97}。
        """),

        Entry(name: "latinExponents", text: """
        \u{8BA1}\u{7B97} f(x)**2 \u{4E0E} g(y)**3 \u{7684}\u{5DEE}\u{503C}，\u{518D}\u{52A0}\u{4E0A} h(z)**4 \u{7684}\u{4FEE}\u{6B63}\u{9879}。Python \u{91CC}\u{5199}\u{4F5C} a**b \u{8868}\u{793A}\u{5E42}\u{8FD0}\u{7B97}。
        """),

        Entry(name: "currencyAndTickers", text: """
        \u{9884}\u{7B97}\u{5728} $100–$200 \u{4E4B}\u{95F4}；\u{53E6}\u{5916} $5 \u{548C} $10 \u{7684}\u{5DEE}\u{4EF7}\u{53EF}\u{4EE5}\u{5FFD}\u{7565}。\u{5173}\u{6CE8} $AAPL、$TSLA \u{4E24}\u{53EA}\u{80A1}\u{7968}，\
        \u{4EE5}\u{53CA} 100$~200$ \u{7684}\u{533A}\u{95F4}\u{62A5}\u{4EF7}。\u{8F6C}\u{4E49}\u{5199}\u{6CD5} \\$50 \u{4E5F}\u{5E38}\u{89C1}。
        """),

        Entry(name: "displayMathCleanPair", text: """
        \u{8D28}\u{80FD}\u{65B9}\u{7A0B}\u{5982}\u{4E0B}：

        $$
        E = mc^2
        $$

        \u{5176}\u{4E2D} m \u{662F}\u{8D28}\u{91CF}，c \u{662F}\u{5149}\u{901F}。
        """),

        Entry(name: "displayMathBracketPair", text: """
        \u{79EF}\u{5206}\u{5F62}\u{5F0F}：

        \\[
        \\int_0^1 x^2 \\, dx = \\frac{1}{3}
        \\]

        \u{4EE5}\u{4E0A}\u{63A8}\u{5BFC}\u{5B8C}\u{6BD5}。
        """),

        Entry(name: "displayMathSingleLineStandalone", text: """
        \u{4E0B}\u{9762}\u{7ED9}\u{51FA}\u{5355}\u{884C}\u{516C}\u{5F0F}：

        $$E = mc^2$$

        \u{8BF4}\u{660E}\u{7ED3}\u{675F}。
        """),

        Entry(name: "displayMathUnclosedStreamingTail", text: """
        \u{63A8}\u{5BFC}\u{8FC7}\u{7A0B}：

        $$
        \\int_0^1 x \\, dx
        """),

        Entry(name: "inlineMathSimple", text: """
        \u{5F53} $x > 0$ \u{65F6}\u{51FD}\u{6570} $f(x) = x^2$ \u{5355}\u{8C03}\u{9012}\u{589E}，\u{4E14} \\(g(x) = e^x\\) \u{6052}\u{4E3A}\u{6B63}。
        """),

        Entry(name: "escapedEmphasisMultiRun", text: """
        - \\*\\*\u{8981}\u{70B9}\u{4E00}\\*\\*：\u{8BF4}\u{660E}\u{6587}\u{5B57}，\u{4EE5}\u{53CA} \\*\\*\u{8981}\u{70B9}\u{4E8C}\\*\\*：\u{8865}\u{5145}\u{8BF4}\u{660E}。
        - \\*\u{5355}\u{661F}\u{53F7}\u{8F6C}\u{4E49}\\* \u{4E5F}\u{5E94}\u{8BE5}\u{88AB}\u{8FD8}\u{539F}。
        """),

        Entry(name: "smushedBoldTitleHeading", text: """
        ## \u{6295}\u{8D44}\u{5206}\u{6790}**\u{6838}\u{5FC3}\u{89C2}\u{70B9}\u{4E0E}\u{98CE}\u{9669}\u{63D0}\u{793A}**
        \u{6B63}\u{6587}\u{4ECE}\u{8FD9}\u{91CC}\u{5F00}\u{59CB}，\u{9700}\u{8981}\u{5B8C}\u{6574}\u{4FDD}\u{7559}。
        """),

        Entry(name: "headingCamelIdentifier", text: """
        ## MarkdownRenderPreparation \u{6A21}\u{5757}\u{8BE6}\u{89E3}
        \u{6B63}\u{6587}\u{5185}\u{5BB9}\u{5728}\u{8FD9}\u{91CC}\u{7EE7}\u{7EED}，\u{63CF}\u{8FF0}\u{6A21}\u{5757}\u{7684}\u{804C}\u{8D23}\u{4E0E}\u{8FB9}\u{754C}。
        """),

        Entry(name: "cjkEmbeddedHeading", text: """
        \u{524D}\u{4E00}\u{6BB5}\u{603B}\u{7ED3}\u{4E86}\u{6574}\u{573A}\u{6218}\u{5F79}###1.\u{65E9}\u{671F}\u{9636}\u{6BB5}\u{7684}\u{90E8}\u{7F72}\u{4E0E}\u{540E}\u{52E4}\u{8865}\u{7ED9}\u{60C5}\u{51B5}，\u{9700}\u{8981}\u{62C6}\u{5206}\u{6210}\u{6807}\u{9898}。
        """),

        Entry(name: "inlineTableGlued", text: """
        \u{4E0B}\u{9762}\u{662F}\u{5BF9}\u{6BD4}\u{8868}：| \u{7EF4}\u{5EA6} | A \u{65B9}\u{6848} | B \u{65B9}\u{6848} | | :--- | :--- | :--- | | \u{6210}\u{672C} | \u{4F4E} | \u{9AD8} |
        """),

        Entry(name: "fencedCodeWithMarkdownChars", text: """
        \u{793A}\u{4F8B}\u{4EE3}\u{7801}：

        ```python
        # \u{4E0D}\u{662F}\u{6807}\u{9898}
        price = "$100"
        bold = "**not bold**"
        path = "C:\\\\Users\\\\test\\\\*.txt"
        $$ = "literal dollars"
        ```

        \u{4EE3}\u{7801}\u{7ED3}\u{675F}\u{540E}\u{7684}\u{6B63}\u{6587}。
        """),

        Entry(name: "inlineCodeWindowsPath", text: """
        \u{8DEF}\u{5F84}\u{5199}\u{4F5C} `C:\\Users\\test\\*.txt`，\u{6CE8}\u{610F}\u{53CD}\u{659C}\u{6760}；\u{547D}\u{4EE4}\u{662F} `grep -- "--flag"`。
        """),

        Entry(name: "healthyDocWithTrailingUnclosedBold", text: """
        ## \u{5B63}\u{5EA6}\u{603B}\u{7ED3}

        \u{672C}\u{5B63}\u{5EA6}\u{8425}\u{6536}\u{7A33}\u{5B9A}\u{589E}\u{957F}，\u{6BDB}\u{5229}\u{7387}\u{7EF4}\u{6301}\u{5728}\u{5408}\u{7406}\u{533A}\u{95F4}。\u{7814}\u{53D1}\u{6295}\u{5165}\u{6301}\u{7EED}\u{589E}\u{52A0}，\u{65B0}\u{4EA7}\u{54C1}\u{6309}\u{8BA1}\u{5212}\u{63A8}\u{8FDB}。

        - \u{8425}\u{6536}\u{540C}\u{6BD4}\u{589E}\u{957F} 12%
        - \u{6BDB}\u{5229}\u{7387} 38.5%
        - \u{7ECF}\u{8425}\u{73B0}\u{91D1}\u{6D41}\u{4E3A}\u{6B63}

        \u{4E0B}\u{5B63}\u{5EA6}\u{5C55}\u{671B}：**\u{91CD}\u{70B9}\u{5173}\u{6CE8}\u{4F9B}\u{5E94}\u{94FE}\u{98CE}\u{9669}
        """),

        Entry(name: "nestedLooseList", text: """
        \u{6539}\u{9020}\u{65B9}\u{6848}\u{5206}\u{4E3A}\u{4E09}\u{6B65}：

        1. \u{51C6}\u{5907}\u{9636}\u{6BB5}

           \u{8BC4}\u{4F30}\u{73B0}\u{6709}\u{67B6}\u{6784}，\u{5217}\u{51FA}\u{4F9D}\u{8D56}\u{6E05}\u{5355}。

           - \u{76D8}\u{70B9} **\u{6838}\u{5FC3}\u{6A21}\u{5757}** \u{4E0E} [\u{6587}\u{6863}](https://example.com/docs)
           - \u{6807}\u{8BB0} `deprecated` \u{63A5}\u{53E3}

        2. \u{5B9E}\u{65BD}\u{9636}\u{6BB5}

           \u{6309}\u{6A21}\u{5757}\u{9010}\u{4E2A}\u{8FC1}\u{79FB}，\u{4FDD}\u{6301}\u{53CC}\u{8DD1}。

        3. \u{9A8C}\u{6536}\u{9636}\u{6BB5}
        """),

        Entry(name: "taskList", text: """
        \u{53D1}\u{5E03}\u{524D}\u{68C0}\u{67E5}：

        - [x] \u{5355}\u{5143}\u{6D4B}\u{8BD5}\u{5168}\u{7EFF}
        - [ ] \u{66F4}\u{65B0} CHANGELOG
        - [ ] \u{901A}\u{77E5}\u{76F8}\u{5173}\u{56E2}\u{961F}
        """),

        Entry(name: "quoteWithList", text: """
        \u{5F15}\u{7528}\u{539F}\u{6587}\u{5982}\u{4E0B}：

        > \u{7B2C}\u{4E00}\u{6BB5}\u{5F15}\u{7528}\u{6587}\u{5B57}。
        >
        > - \u{5F15}\u{7528}\u{91CC}\u{7684}\u{5217}\u{8868}\u{9879}\u{4E00}
        > - \u{5F15}\u{7528}\u{91CC}\u{7684}\u{5217}\u{8868}\u{9879}\u{4E8C}
        >
        > \u{5F15}\u{7528}\u{7684}\u{7ED3}\u{5C3E}\u{6BB5}\u{843D}。
        """),

        Entry(name: "orderedListWideMarkers", text: """
        \u{6761}\u{6B3E}\u{5217}\u{8868}（\u{4ECE} 95 \u{5F00}\u{59CB}）：

        95. \u{7B2C}\u{4E5D}\u{5341}\u{4E94}\u{6761}\u{7684}\u{5185}\u{5BB9}
        96. \u{7B2C}\u{4E5D}\u{5341}\u{516D}\u{6761}\u{7684}\u{5185}\u{5BB9}
        97. \u{7B2C}\u{4E5D}\u{5341}\u{4E03}\u{6761}\u{7684}\u{5185}\u{5BB9}
        """),

        Entry(name: "linkHeavy", text: """
        \u{53C2}\u{8003} [\u{5B98}\u{65B9}\u{6587}\u{6863}](https://example.com/docs?q=1&lang=zh) \u{4E0E} https://news.example.org/a/b，\
        \u{53E6}\u{89C1} <https://auto.example.net/path>。
        """),

        Entry(name: "mermaidBlock", text: """
        \u{6D41}\u{7A0B}\u{5982}\u{4E0B}：

        ```mermaid
        graph TD
            A[\u{5F00}\u{59CB}] --> B{\u{5224}\u{65AD}}
            B -->|\u{662F}| C[\u{7ED3}\u{675F}]
        ```

        \u{56FE}\u{540E}\u{8BF4}\u{660E}\u{6587}\u{5B57}。
        """),

        Entry(name: "htmlBlockAndInline", text: """
        \u{6B63}\u{6587}\u{91CC}\u{6709} <b>\u{5185}\u{8054}\u{6807}\u{7B7E}</b> \u{548C}\u{5B9E}\u{4F53} &amp; \u{7B26}\u{53F7}。

        <div class="note">
        \u{72EC}\u{7ACB}\u{7684} HTML \u{5757}\u{5185}\u{5BB9}。
        </div>

        \u{7ED3}\u{5C3E}\u{6BB5}\u{843D}。
        """),

        Entry(name: "brLineBreaksInTable", text: """
        | \u{8BC4}\u{4EF7}\u{7EF4}\u{5EA6} | \u{7EC4}\u{5408} A | \u{7EC4}\u{5408} B |
        | :--- | :--- | :--- |
        | **\u{8BA1}\u{7B97}\u{673A}\u{9876}\u{7EA7}\u{8363}\u{8A89}** | **ACM SIGOPS Ritchie Award**<br>*(\u{5168}\u{7403} Systems \u{9886}\u{57DF}\u{6700}\u{9AD8}\u{5956})* | AMD Spotlight Award、<br>\u{7701}\u{79D1}\u{6280}\u{8FDB}\u{6B65}\u{7279}\u{7B49}\u{5956} |
        | \u{7CFB}\u{7EDF} / \u{67B6}\u{6784}\u{9876}\u{7EA7}\u{4F1A}\u{8BAE}<br>(EuroSys/NSDI/ASPLOS) | 12 \u{7BC7}<br>(EuroSys × 5, NSDI × 3) | 4–5 \u{7BC7}<br>(ASPLOS × 2) |

        \u{8868}\u{683C}\u{4E4B}\u{5916}\u{7684}\u{6BB5}\u{843D}\u{4E5F}\u{4F1A}\u{51FA}\u{73B0} <br> \u{6362}\u{884C}，<br/>\u{4EE5}\u{53CA}\u{81EA}\u{95ED}\u{5408}\u{5199}\u{6CD5}。
        """),

        Entry(name: "thematicBreakGlued", text: """
        \u{4E0A}\u{4E00}\u{6BB5}\u{843D}\u{7684}\u{7ED3}\u{5C3E}---### \u{65B0}\u{7684}\u{5C0F}\u{8282}
        \u{5C0F}\u{8282}\u{6B63}\u{6587}\u{5185}\u{5BB9}。
        """),

        Entry(name: "emojiAndVariationSelectors", text: """
        ✅️ \u{5DF2}\u{5B8C}\u{6210}\u{4E8B}\u{9879} 👍，**\u{52A0}\u{7C97}\u{7684}\u{8868}\u{60C5} 🎉 \u{6587}\u{672C}**，\u{4EE5}\u{53CA}\u{7EC4}\u{5408} emoji 👨‍👩‍👧‍👦 \u{4E00}\u{5BB6}。
        """),

        Entry(name: "strikethroughAndUnderscore", text: """
        ~~\u{5DF2}\u{5220}\u{9664}\u{7684}\u{5185}\u{5BB9}~~ \u{4ECD}\u{8981}\u{53EF}\u{8BFB}；snake_case_identifier \u{4E0E} __\u{53CC}\u{4E0B}\u{5212}\u{7EBF}__ \u{5171}\u{5B58}。
        """),

        Entry(name: "kitchenSink", text: """
        # \u{7EFC}\u{5408}\u{793A}\u{4F8B}

        \u{6BB5}\u{843D}\u{4E00}\u{5305}\u{542B} **\u{52A0}\u{7C97}**、*\u{659C}\u{4F53}*、`code` \u{4E0E} [\u{94FE}\u{63A5}](https://example.com)。

        ## \u{6570}\u{636E}\u{8868}

        | \u{6307}\u{6807} | \u{6570}\u{503C} |
        | :--- | ---: |
        | \u{6536}\u{5165} | 1,234 |
        | \u{6210}\u{672C} | 567 |

        > \u{5F15}\u{7528}：\u{6CE8}\u{610F} **\u{5F15}\u{7528}\u{91CC}\u{7684}\u{52A0}\u{7C97}（\u{5E26}\u{62EC}\u{53F7}）**\u{5BF9}\u{9F50}\u{95EE}\u{9898}。

        1. \u{7B2C}\u{4E00}\u{6B65}
        2. \u{7B2C}\u{4E8C}\u{6B65}

        ```swift
        let value = compute(input: "**raw**")
        ```

        ---

        \u{7ED3}\u{5C3E}\u{6BB5}\u{843D}。
        """),

        Entry(name: "longCJKDocumentOver4000", text: Self.longCJKDocument),

        // Graduated by the display-math delimiter unification.
        Entry(name: "displayMathOrphanCloser", text: """
        \u{524D}\u{6587}\u{6BB5}\u{843D}\u{9700}\u{8981}\u{4FDD}\u{7559}。

        $$E = mc^2
        $$

        \u{8FD9}\u{4E00}\u{6BB5}\u{4EE5}\u{53CA}\u{4E0B}\u{9762}\u{7684}\u{6807}\u{9898}\u{4E0D}\u{80FD}\u{6D88}\u{5931}。

        ## \u{540E}\u{7EED}\u{6807}\u{9898}

        \u{6536}\u{5C3E}\u{53E5}\u{5B50}\u{4E5F}\u{8981}\u{5728}。
        """),

        Entry(name: "displayMathCloserWithContent", text: """
        $$
        E = mc^2 $$

        \u{540E}\u{6587}\u{4E0D}\u{80FD}\u{88AB}\u{541E}，\u{5305}\u{62EC}\u{8FD9}\u{53E5}\u{8BDD}。

        ## \u{540E}\u{7EED}\u{5C0F}\u{8282}

        \u{5C0F}\u{8282}\u{6B63}\u{6587}。
        """),

        Entry(name: "displayMathCloserWithLeadingProseRemainder", text: """
        $$
        E = mc^2
        $$\u{7ED3}\u{8BBA}\u{5199}\u{5728}\u{95ED}\u{5408}\u{7B26}\u{540E}\u{9762}。

        \u{6B63}\u{6587}\u{7EE7}\u{7EED}。
        """),

        // Graduated by removing `.parseBlockDirectives` from the parse options.
        Entry(name: "atPrefixedProse", text: """
        \u{54CD}\u{5E94}\u{5F0F}\u{6837}\u{5F0F}\u{5199}\u{6CD5}：

        @media (max-width: 600px) { display: none; }

        \u{4E0A}\u{9762}\u{7684} CSS \u{7247}\u{6BB5}\u{5FC5}\u{987B}\u{539F}\u{6837}\u{53EF}\u{89C1}。
        """),
    ]

    /// Known-lossy reproductions. Each names the fix that moves it up.
    static let pendingFixDocuments: [Entry] = []

    static var allDocuments: [Entry] { documents + pendingFixDocuments }

    // MARK: - Long document (> 4000 characters, exercises the plain streaming path)

    private static let longCJKDocument: String = {
        var sections: [String] = ["# \u{5927}\u{89C4}\u{6A21}\u{5206}\u{5E03}\u{5F0F}\u{7CFB}\u{7EDF}\u{8BBE}\u{8BA1}\u{7EFC}\u{8FF0}\n"]
        for index in 1...14 {
            sections.append("""
            ## \u{7B2C} \(index) \u{7AE0}：\u{4E00}\u{81F4}\u{6027}\u{4E0E}\u{53EF}\u{7528}\u{6027}\u{7684}\u{6743}\u{8861}

            \u{5728}\u{5927}\u{89C4}\u{6A21}\u{5206}\u{5E03}\u{5F0F}\u{7CFB}\u{7EDF}\u{4E2D}，**\u{4E00}\u{81F4}\u{6027}（Consistency）**、\u{53EF}\u{7528}\u{6027}（Availability）\u{4E0E}\u{5206}\u{533A}\u{5BB9}\u{5FCD}\u{6027}\
            （Partition tolerance）\u{4E4B}\u{95F4}\u{7684}\u{6743}\u{8861}\u{662F}\u{8BBE}\u{8BA1}\u{7684}\u{6838}\u{5FC3}\u{547D}\u{9898}。\u{5DE5}\u{7A0B}\u{5B9E}\u{8DF5}\u{4E2D}\u{5E38}\u{89C1}\u{7684}\u{505A}\u{6CD5}\u{662F}\u{6309}\u{4E1A}\u{52A1}\u{8BED}\u{4E49}\
            \u{5206}\u{7EA7}：\u{4EA4}\u{6613}\u{94FE}\u{8DEF}\u{9009}\u{62E9}\u{5F3A}\u{4E00}\u{81F4}，\u{8BFB}\u{591A}\u{5199}\u{5C11}\u{7684}\u{65C1}\u{8DEF}\u{573A}\u{666F}\u{9009}\u{62E9}\u{6700}\u{7EC8}\u{4E00}\u{81F4}。\u{7B2C} \(index) \u{7AE0}\u{7ED9}\u{51FA}\u{7684}\u{53C2}\u{8003}\u{5B9E}\u{73B0}\
            \u{4F7F}\u{7528}\u{4E86}\u{79DF}\u{7EA6}（lease）\u{673A}\u{5236}\u{4E0E}\u{591A}\u{6570}\u{6D3E}\u{5199}\u{5165}，\u{914D}\u{5408} `quorum = n/2 + 1` \u{7684}\u{8BFB}\u{5199}\u{7EA6}\u{675F}。

            - \u{5199}\u{8DEF}\u{5F84}：\u{5BA2}\u{6237}\u{7AEF} → \u{534F}\u{8C03}\u{8005} → \u{591A}\u{6570}\u{6D3E}\u{526F}\u{672C}，\u{8D85}\u{65F6} \(100 + index) ms \u{91CD}\u{8BD5}
            - \u{8BFB}\u{8DEF}\u{5F84}：\u{672C}\u{5730}\u{526F}\u{672C}\u{4F18}\u{5148}，\u{843D}\u{540E}\u{8D85}\u{8FC7}\u{9608}\u{503C}\u{65F6}\u{89E6}\u{53D1} read-repair
            - \u{6545}\u{969C}\u{68C0}\u{6D4B}：phi-accrual，\u{9608}\u{503C} \(8 + index % 3)

            > \u{6CE8}\u{610F}：**\u{8DE8}\u{673A}\u{623F}\u{590D}\u{5236}（geo-replication）**\u{7684}\u{5EF6}\u{8FDF}\u{5C3E}\u{90E8}\u{901A}\u{5E38}\u{7531}\u{6162}\u{76D8}\u{4E0E} GC \u{505C}\u{987F}\u{4E3B}\u{5BFC}，\
            > \u{800C}\u{4E0D}\u{662F}\u{7F51}\u{7EDC}\u{672C}\u{8EAB}。

            ```text
            replica_set_\(index): [node-a, node-b, node-c]
            commit_index: \(1000 + index * 7)
            ```
            """)
        }
        return sections.joined(separator: "\n")
    }()
}
