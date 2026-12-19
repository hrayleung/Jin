import AppKit
import SwiftUI
import XCTest
@testable import Jin

@MainActor
final class ProblematicConversationRenderingTests: XCTestCase {
    func testMobiHocNSDIAnswerParsesExpectedTable() {
        let theme = MarkdownTheme.resolved(appFontFamily: "", codeFontFamily: "")
        let key = NativeMarkdownCache.Key(
            markdownText: Self.mobiHocNSDIAnswer,
            isStreaming: false,
            renderPlainText: false,
            appFontFamily: "",
            codeFontFamily: ""
        )

        let parsed = NativeMarkdownCache.compute(key: key, theme: theme)

        let tableGroups = parsed.groups.compactMap { group -> (header: [InlineRun], rows: [[InlineRun]])? in
            guard case let .table(header, alignments, rows, _) = group else { return nil }
            XCTAssertEqual(alignments.count, header.count)
            return (header, rows)
        }
        XCTAssertEqual(tableGroups.count, 1)
        XCTAssertEqual(tableGroups.first?.header.map { $0.plainText }, ["\u{7EF4}\u{5EA6}", "MobiHoc", "NSDI"])
        XCTAssertEqual(tableGroups.first?.rows.count, 5)
    }

    func testMobiHocNSDIAnswerLayoutCompletes() {
        let theme = MarkdownTheme.resolved(appFontFamily: "", codeFontFamily: "")
        let key = NativeMarkdownCache.Key(
            markdownText: Self.mobiHocNSDIAnswer,
            isStreaming: false,
            renderPlainText: false,
            appFontFamily: "",
            codeFontFamily: ""
        )
        let parsed = NativeMarkdownCache.compute(key: key, theme: theme)

        let host = NSHostingView(rootView: markdownGroupsView(parsed.groups, theme: theme))
        host.frame = CGRect(x: 0, y: 0, width: 760, height: 1)
        host.layoutSubtreeIfNeeded()

        let size = host.fittingSize
        XCTAssertGreaterThan(size.width, 0)
        XCTAssertGreaterThan(size.height, 0)
        XCTAssertLessThan(size.height, 4_000)
    }

    func testSACHopperNumericRangesLayoutAndOptionalSnapshot() throws {
        let theme = MarkdownTheme.resolved(appFontFamily: "", codeFontFamily: "")
        for isStreaming in [false, true] {
            let key = NativeMarkdownCache.Key(
                markdownText: Self.sacHopperExcerpt,
                isStreaming: isStreaming,
                renderPlainText: false,
                appFontFamily: "",
                codeFontFamily: ""
            )
            let parsed = NativeMarkdownCache.compute(key: key, theme: theme)
            XCTAssertTrue(parsed.layout.flatText.contains("5~10 \u{4E2A} seed"))
            XCTAssertTrue(parsed.layout.flatText.contains("2~4 \u{6838}"))

            let host = NSHostingView(rootView: markdownGroupsView(parsed.groups, theme: theme)
                .padding(24)
                .background(Color(nsColor: .textBackgroundColor))
                .environment(\.colorScheme, .light))
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 808, height: 800),
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.appearance = NSAppearance(named: .aqua)
            window.contentView = host
            for _ in 0..<4 {
                RunLoop.current.run(until: Date().addingTimeInterval(0.05))
                host.layoutSubtreeIfNeeded()
                window.setContentSize(NSSize(width: 808, height: max(1, host.fittingSize.height)))
            }
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
            XCTAssertGreaterThan(host.fittingSize.height, 200)
            XCTAssertLessThan(host.fittingSize.height, 1_200)

            // Opt in when visually checking this regression; normal test runs
            // still exercise real AppKit layout without leaving image files.
            if let directory = ProcessInfo.processInfo.environment["JIN_MARKDOWN_SNAPSHOT_DIR"] {
                let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                host.cacheDisplay(in: host.bounds, to: bitmap)
                let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
                let output = URL(fileURLWithPath: directory, isDirectory: true)
                try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
                let state = isStreaming ? "streaming" : "final"
                try png.write(to: output.appendingPathComponent("sac-hopper-\(state).png"))
            }
        }
    }

    func testThinkingBlockWithMobiHocNSDIReasoningLayoutCompletes() {
        let previousMode = UserDefaults.standard.string(forKey: AppPreferenceKeys.thinkingBlockDisplayMode)
        UserDefaults.standard.set(ThinkingBlockDisplayMode.expanded.rawValue, forKey: AppPreferenceKeys.thinkingBlockDisplayMode)
        defer {
            if let previousMode {
                UserDefaults.standard.set(previousMode, forKey: AppPreferenceKeys.thinkingBlockDisplayMode)
            } else {
                UserDefaults.standard.removeObject(forKey: AppPreferenceKeys.thinkingBlockDisplayMode)
            }
        }

        let host = NSHostingView(rootView: ThinkingBlockView(thinking: ThinkingBlock(text: Self.mobiHocNSDIThinking)))
        host.frame = CGRect(x: 0, y: 0, width: 760, height: 1)
        host.layoutSubtreeIfNeeded()

        let size = host.fittingSize
        XCTAssertGreaterThan(size.width, 0)
        XCTAssertGreaterThan(size.height, 0)
        XCTAssertLessThan(size.height, 2_000)
    }

    func testConstrainedWidthMessageLikeStackLayoutCompletes() {
        let host = NSHostingView(
            rootView: ConstrainedWidth(360) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "network")
                        Text("Assistant")
                        Text("model-preview")
                            .font(.caption2)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(Self.messageLikeLongText)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 8) {
                            Text("Tool")
                            Spacer(minLength: 0)
                            Text("Complete")
                        }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.12)))

                    HStack(spacing: 8) {
                        Text("Copy")
                        Spacer(minLength: 0)
                        Text("2:43 PM")
                    }
                    .padding(.horizontal, 12)
                }
                .layoutValue(key: ConstrainedWidthContentVersionKey.self, value: .version(1))
            }
        )
        host.frame = CGRect(x: 0, y: 0, width: 760, height: 1)
        host.layoutSubtreeIfNeeded()

        let size = host.fittingSize
        XCTAssertGreaterThan(size.width, 0)
        XCTAssertGreaterThan(size.height, 0)
        XCTAssertLessThanOrEqual(size.width, 360)
        XCTAssertLessThan(size.height, 800)
    }

    private func markdownGroupsView(_ groups: [NativeMarkdownGroup], theme: MarkdownTheme) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(groups.enumerated()), id: \.offset) { offset, group in
                NativeGroupView(group: group, path: [offset])
            }
        }
        .frame(width: 760, alignment: .leading)
        .environment(\.markdownTheme, theme)
    }

    private static let sacHopperExcerpt = """
    ## 64 \u{6838}\u{7684}\u{6B63}\u{786E}\u{6253}\u{5F00}\u{65B9}\u{5F0F}：\u{5E76}\u{884C}\u{8DD1} seed

    RL \u{65B9}\u{5DEE}\u{5927}，\u{4F60}\u{672C}\u{6765}\u{5C31}\u{9700}\u{8981} 5~10 \u{4E2A} seed \u{624D}\u{80FD}\u{4E0B}\u{7ED3}\u{8BBA}。\u{5355}\u{4E2A} SAC \u{5B9E}\u{9A8C}\u{53EA}\u{7528} 2~4 \u{6838}，\u{6240}\u{4EE5}：

    - **\u{540C}\u{65F6}\u{8DD1} 8~16 \u{4E2A}\u{72EC}\u{7ACB}\u{5B9E}\u{9A8C}**（\u{4E0D}\u{540C} seed / \u{4E0D}\u{540C}\u{8D85}\u{53C2}），\u{7528} `taskset` \u{7ED1}\u{6838}\u{9694}\u{79BB}
    - \u{8FD9}\u{6BD4}“\u{5355}\u{5B9E}\u{9A8C}\u{5F00} 64 \u{4E2A} actor”\u{7684}\u{6837}\u{672C}\u{6548}\u{7387}\u{9AD8}\u{51E0}\u{4E2A}\u{6570}\u{91CF}\u{7EA7}——\u{56E0}\u{4E3A} SAC \u{6839}\u{672C}\u{6D88}\u{5316}\u{4E0D}\u{4E86}\u{90A3}\u{4E48}\u{591A}\u{6570}\u{636E}
    - \u{6CE8}\u{610F}：\u{5982}\u{679C}\u{53EA}\u{6709}\u{4E00}\u{5F20} GPU，\u{591A}\u{4E2A}\u{5B9E}\u{9A8C}\u{5171}\u{4EAB} GPU \u{65F6} learner \u{4F1A}\u{4E92}\u{76F8}\u{6392}\u{961F}，\u{8FD9}\u{65F6}\u{9650}\u{5236}\u{5E76}\u{884C}\u{6570}\u{5230} 4~8 \u{4E2A}\u{6BD4}\u{8F83}\u{5408}\u{7406}

    **\u{9884}\u{671F}\u{8868}\u{73B0}**：1M \u{6B65}\u{6536}\u{655B}\u{5230} **3000~3500** return。\u{7EAF} CPU \u{7EA6} 2~4 \u{5C0F}\u{65F6}。

    \u{5220}\u{9664}\u{7EBF}\u{8BED}\u{6CD5}\u{68C0}\u{67E5}：~~\u{5DF2}\u{5F03}\u{7528}\u{914D}\u{7F6E}~~，\u{4FDD}\u{7559}\u{666E}\u{901A}\u{8303}\u{56F4} 5~10、2~4。
    """

    private static let messageLikeLongText = """
    This message exercises the same nested stack shape as a chat row: a compact \
    header, a padded message surface, and a footer with spacers. It is long \
    enough to require wrapping under the constrained bubble width.
    """

    private static let mobiHocNSDIThinking = """
    **Comparing MobiHoc and NSDI**

    I'm currently evaluating MobiHoc and NSDI, two distinct yet valuable conferences. My focus is on understanding their specific contributions to distributed systems and networking research. I'm particularly interested in how their publication scopes and accepted work differ, and what this implies for researchers in these overlapping fields.

    **Analyzing Conference Characteristics**

    My current thinking is focused on dissecting the core attributes of MobiHoc. This involves detailing its full name, its specific research emphasis on mobile and ad hoc networking, and its historical standing within the academic community. I'm also investigating the associated SIG MOBILE, a key aspect of its identity.

    **Comparing Network Conference Themes**

    I'm currently analyzing the core focuses of MobiHoc, particularly its emphasis on mobile ad hoc networks, wireless communication, and mobile computing. This allows me to begin drawing distinctions with other related conferences.

    **Distinguishing Research Trajectories**

    I'm now comparing MobiHoc's broad scope in wireless and mobile networks, including its historical theoretical bent and recent systems expansion, against NSDI's systems-focused, practical evaluation of networked systems. This comparison highlights differences in their core methodologies.

    **Synthesizing Conference Methodologies**

    I'm contrasting MobiHoc's historical strength in theoretical, algorithmic, and simulation-based approaches for wireless and mobile networks with NSDI's firm grounding in practical system design, implementation, and rigorous real-world evaluation for large-scale networked and distributed systems. This highlights their distinct research paradigms.

    **Evaluating Conference Criteria**

    I am now contrasting MobiHoc's typical 15-20% acceptance rate and its focused impact on wireless theory and protocols with NSDI's similarly selective rate, but broader systems impact and hyper-scaler adoption, to understand their community reach.

    **Understanding Community Focus**

    I'm delving into the specific communities each conference serves. MobiHoc is firmly within ACM SIGMOBILE, while NSDI attracts a broader range of systems and networking researchers, influencing production deployments significantly.

    **Identifying Key Distinctions**

    I'm now focusing on the contrasting industry presence and community affiliations. MobiHoc leans academic with some telecom ties, whereas NSDI boasts significant hyperscaler involvement and draws from broader systems research communities.

    **Refining Core Distinctions**

    I'm refining my understanding by comparing MobiHoc's theoretical and algorithmic focus in wireless, versus NSDI's practical systems design and real-world evaluation emphasis. This highlights their distinct research paradigms and impact on industry.

    **Clarifying Academic Tiers**

    I'm now processing the academic prestige, noting NSDI as CCF-A while MobiHoc is CCF-B. This distinction immediately clarifies their differing tiers of influence and recognition within the broader computer science landscape.

    **Guiding Future Submissions**

    I'm now synthesizing the information to provide actionable advice. My focus is on directing research towards NSDI for highly scalable, cloud, or ML systems work, and towards MobiHoc for theoretical wireless, mobile network optimization, or ad-hoc routing problems, while acknowledging MobiHoc's strong academic standing within the wireless community.
    """

    private static let mobiHocNSDIAnswer = """
    **MobiHoc** \u{548C} **NSDI** \u{90FD}\u{662F}\u{8BA1}\u{7B97}\u{673A}\u{7F51}\u{7EDC}\u{4E0E}\u{901A}\u{4FE1}\u{9886}\u{57DF}\u{7684}\u{9876}\u{7EA7}\u{5B66}\u{672F}\u{4F1A}\u{8BAE}，\u{4F46}\u{5B83}\u{4EEC}\u{5728}**\u{5B66}\u{672F}\u{5B9A}\u{4F4D}、\u{7814}\u{7A76}\u{4FA7}\u{91CD}\u{70B9}、\u{65B9}\u{6CD5}\u{8BBA}\u{4EE5}\u{53CA}\u{5DE5}\u{4E1A}\u{754C}\u{5F71}\u{54CD}\u{529B}**\u{4E0A}\u{6709}\u{7740}\u{975E}\u{5E38}\u{663E}\u{8457}\u{7684}\u{5DEE}\u{5F02}。

    \u{4EE5}\u{4E0B}\u{4ECE}\u{591A}\u{4E2A}\u{7EF4}\u{5EA6}\u{5BF9}\u{8FD9}\u{4E24}\u{4E2A}\u{4F1A}\u{8BAE}\u{8FDB}\u{884C}\u{6DF1}\u{5EA6}\u{5BF9}\u{6BD4}：

    ---

    ### 1. \u{57FA}\u{672C}\u{4FE1}\u{606F}\u{4E0E}\u{5B66}\u{672F}\u{58F0}\u{8A89}

    | \u{7EF4}\u{5EA6} | MobiHoc | NSDI |
    | :--- | :--- | :--- |
    | **\u{5168}\u{79F0}** | ACM International Symposium on Theory, Algorithmic Foundations, and Protocol Design for Mobile Networks and Mobile Computing | USENIX Symposium on Networked Systems Design and Implementation |
    | **\u{4E3B}\u{529E}\u{7EC4}\u{7EC7}** | ACM SIGMOBILE | USENIX（\u{8054}\u{5408} ACM SIGCOMM/SIGOPS） |
    | **CCF \u{63A8}\u{8350}\u{5206}\u{533A}** | **CCF-B \u{7C7B}**（\u{7F51}\u{7EDC}\u{4E0E}\u{901A}\u{4FE1}\u{65B9}\u{5411}） | **CCF-A \u{7C7B}**（\u{7F51}\u{7EDC}\u{4E0E}\u{901A}\u{4FE1}\u{65B9}\u{5411}） |
    | **\u{5B66}\u{672F}\u{5730}\u{4F4D}** | \u{79FB}\u{52A8}\u{81EA}\u{7EC4}\u{7EC7}\u{7F51}\u{7EDC}（Ad Hoc）\u{548C}\u{79FB}\u{52A8}\u{8BA1}\u{7B97}\u{9886}\u{57DF}\u{7684}**\u{7ECF}\u{5178}\u{9AD8}\u{6C34}\u{5E73}\u{4F1A}\u{8BAE}**，\u{504F}\u{91CD}\u{7406}\u{8BBA}\u{4E0E}\u{7B97}\u{6CD5}。 | \u{8BA1}\u{7B97}\u{673A}\u{7CFB}\u{7EDF}\u{4E0E}\u{7F51}\u{7EDC}\u{9886}\u{57DF}\u{7684}**\u{56DB}\u{5927}\u{9876}\u{4F1A}\u{4E4B}\u{4E00}**（\u{4E0E} SIGCOMM、SOSP、OSDI \u{5E76}\u{5217}），\u{542B}\u{91D1}\u{91CF}\u{6781}\u{9AD8}。 |
    | **\u{5F55}\u{7528}\u{7387}** | \u{901A}\u{5E38}\u{5728} **15% ~ 20%** \u{5DE6}\u{53F3}（\u{7ADE}\u{4E89}\u{975E}\u{5E38}\u{6FC0}\u{70C8}）。 | \u{901A}\u{5E38}\u{5728} **15% ~ 20%** \u{5DE6}\u{53F3}（\u{6295}\u{7A3F}\u{91CF}\u{6781}\u{5927}，\u{5BA1}\u{7A3F}\u{6781}\u{4E25}）。 |

    ---

    ### 2. \u{7814}\u{7A76}\u{65B9}\u{5411}\u{4E0E}\u{6838}\u{5FC3}\u{8BAE}\u{9898}（Research Scope）

    #### **MobiHoc：\u{805A}\u{7126}“\u{79FB}\u{52A8}、\u{65E0}\u{7EBF}\u{4E0E}\u{7F51}\u{7EDC}\u{7406}\u{8BBA}”**
    MobiHoc \u{6700}\u{521D}\u{4E13}\u{6CE8}\u{4E8E}\u{79FB}\u{52A8}\u{81EA}\u{7EC4}\u{7EC7}\u{7F51}\u{7EDC}（Ad Hoc）\u{548C}\u{4F20}\u{611F}\u{5668}\u{7F51}\u{7EDC}，\u{8FD1}\u{5E74}\u{6765}\u{5176}\u{8303}\u{56F4}\u{5DF2}\u{6269}\u{5C55}\u{5230}\u{4E0B}\u{4E00}\u{4EE3}\u{65E0}\u{7EBF}\u{7F51}\u{7EDC}、\u{79FB}\u{52A8}\u{8BA1}\u{7B97}\u{548C}\u{52A8}\u{6001}\u{7F51}\u{7EDC}\u{7CFB}\u{7EDF}。
    *   **\u{6838}\u{5FC3}\u{4E3B}\u{9898}**：5G/6G \u{8702}\u{7A9D}\u{7F51}\u{7EDC}、Open-RAN、\u{901A}\u{611F}\u{4E00}\u{4F53}\u{5316}（ISAC）、\u{6BEB}\u{7C73}\u{6CE2}/\u{592A}\u{8D6B}\u{5179}\u{901A}\u{4FE1}、\u{53EF}\u{91CD}\u{6784}\u{667A}\u{80FD}\u{8868}\u{9762}（RIS）、\u{7269}\u{8054}\u{7F51}（IoT）、\u{79FB}\u{52A8}\u{8FB9}\u{7F18}\u{8BA1}\u{7B97}（MEC）、\u{65E0}\u{7EBF}\u{7F51}\u{7EDC}\u{4E2D}\u{7684}\u{8054}\u{90A6}\u{5B66}\u{4E60}\u{7B49}。
    *   **\u{7814}\u{7A76}\u{5BF9}\u{8C61}**：\u{901A}\u{5E38}\u{662F}**\u{65E0}\u{7EBF}\u{94FE}\u{8DEF}、\u{79FB}\u{52A8}\u{8282}\u{70B9}、\u{62D3}\u{6251}\u{52A8}\u{6001}\u{53D8}\u{5316}\u{7684}\u{7F51}\u{7EDC}**。

    #### **NSDI：\u{805A}\u{7126}“\u{5927}\u{89C4}\u{6A21}\u{7F51}\u{7EDC}\u{7CFB}\u{7EDF}\u{8BBE}\u{8BA1}\u{4E0E}\u{5B9E}\u{73B0}”**
    NSDI \u{7684}\u{6838}\u{5FC3}\u{662F} **“System”（\u{7CFB}\u{7EDF}）**。\u{5B83}\u{5173}\u{6CE8}\u{5982}\u{4F55}\u{8BBE}\u{8BA1}、\u{5B9E}\u{73B0}\u{548C}\u{8BC4}\u{4F30}\u{5927}\u{89C4}\u{6A21}\u{7684}、\u{5B9E}\u{7528}\u{7684}\u{7F51}\u{7EDC}\u{5316}\u{548C}\u{5206}\u{5E03}\u{5F0F}\u{7CFB}\u{7EDF}。
    *   **\u{6838}\u{5FC3}\u{4E3B}\u{9898}**：\u{6570}\u{636E}\u{4E2D}\u{5FC3}\u{7F51}\u{7EDC}（Datacenter Networks）、\u{4E91}\u{57FA}\u{7840}\u{8BBE}\u{65BD}、\u{8F6F}\u{4EF6}\u{5B9A}\u{4E49}\u{7F51}\u{7EDC}（SDN）、RDMA/\u{667A}\u{80FD}\u{7F51}\u{5361}（SmartNIC）、\u{5206}\u{5E03}\u{5F0F}\u{5B58}\u{50A8}、\u{5927}\u{6A21}\u{578B}（LLM）\u{5206}\u{5E03}\u{5F0F}\u{8BAD}\u{7EC3}\u{4E0E}\u{63A8}\u{7406}\u{7CFB}\u{7EDF}（\u{5982} GPU \u{96C6}\u{7FA4}\u{7F51}\u{7EDC}\u{4F18}\u{5316}）、\u{7F51}\u{7EDC}\u{865A}\u{62DF}\u{5316}\u{7B49}。
    *   **\u{7814}\u{7A76}\u{5BF9}\u{8C61}**：\u{901A}\u{5E38}\u{662F}**\u{6709}\u{7EBF}\u{7F51}\u{7EDC}、\u{5927}\u{89C4}\u{6A21}\u{5206}\u{5E03}\u{5F0F}\u{7CFB}\u{7EDF}、\u{4E91}\u{5E73}\u{53F0}、\u{6570}\u{636E}\u{4E2D}\u{5FC3}**。

    ---

    ### 3. \u{7814}\u{7A76}\u{65B9}\u{6CD5}\u{8BBA}（Methodology）\u{7684}\u{5DEE}\u{5F02}

    \u{8FD9}\u{662F}\u{4E24}\u{8005}\u{6700}\u{672C}\u{8D28}\u{7684}\u{533A}\u{522B}：

    *   **MobiHoc \u{504F}\u{5411}“\u{7406}\u{8BBA}、\u{7B97}\u{6CD5}\u{4E0E}\u{6570}\u{5B66}\u{5EFA}\u{6A21}”**：
        *   MobiHoc \u{975E}\u{5E38}\u{770B}\u{91CD}**\u{7406}\u{8BBA}\u{6DF1}\u{5EA6}**。\u{8BBA}\u{6587}\u{4E2D}\u{5E38}\u{89C1}\u{6392}\u{961F}\u{8BBA}、\u{535A}\u{5F08}\u{8BBA}、\u{674E}\u{96C5}\u{666E}\u{8BFA}\u{592B}\u{4F18}\u{5316}（Lyapunov Optimization）、\u{51F8}\u{4F18}\u{5316}、\u{56FE}\u{8BBA}\u{7B49}\u{6570}\u{5B66}\u{5DE5}\u{5177}。
        *   \u{867D}\u{7136}\u{8FD1}\u{5E74}\u{6765} MobiHoc \u{4E5F}\u{5F00}\u{59CB}\u{63A5}\u{6536}\u{7CFB}\u{7EDF}\u{548C}\u{5B9E}\u{9A8C}\u{7C7B}\u{8BBA}\u{6587}，\u{4F46}\u{5176}\u{4E3B}\u{6D41}\u{4F9D}\u{7136}\u{504F}\u{5411}\u{4E8E}\u{901A}\u{8FC7}\u{6570}\u{5B66}\u{5EFA}\u{6A21}、\u{7B97}\u{6CD5}\u{8BBE}\u{8BA1}\u{548C}\u{7F51}\u{7EDC}\u{4EFF}\u{771F}（\u{5982} ns-3）\u{6765}\u{89E3}\u{51B3}\u{65E0}\u{7EBF}\u{7F51}\u{7EDC}\u{4E2D}\u{7684}\u{8D44}\u{6E90}\u{5206}\u{914D}、\u{8DEF}\u{7531}\u{548C}\u{8C03}\u{5EA6}\u{95EE}\u{9898}。
    *   **NSDI \u{4E25}\u{683C}\u{9075}\u{5FAA}“Design and Implementation”（\u{8BBE}\u{8BA1}\u{4E0E}\u{5B9E}\u{73B0}）**：
        *   NSDI \u{662F}\u{4E00}\u{95E8}**\u{786C}\u{6838}\u{7CFB}\u{7EDF}\u{8BFE}**。\u{8BBA}\u{6587}\u{5FC5}\u{987B}\u{5305}\u{542B}\u{4E00}\u{4E2A}**\u{771F}\u{5B9E}\u{6784}\u{5EFA}\u{7684}\u{7CFB}\u{7EDF}（Working System）**，\u{5E76}\u{8FDB}\u{884C}\u{5927}\u{89C4}\u{6A21}\u{7684}\u{771F}\u{5B9E}\u{90E8}\u{7F72}\u{6216}\u{539F}\u{578B}\u{8BC4}\u{4F30}。
        *   NSDI \u{51E0}\u{4E4E}\u{4E0D}\u{63A5}\u{6536}\u{7EAF}\u{7406}\u{8BBA}、\u{7EAF}\u{6570}\u{5B66}\u{63A8}\u{5BFC}\u{6216}\u{4EC5}\u{9760}\u{7B80}\u{5355}\u{4EFF}\u{771F}\u{7684}\u{8BBA}\u{6587}。\u{5B83}\u{8981}\u{6C42}\u{4F5C}\u{8005}\u{8BF4}\u{6E05}\u{695A}“\u{7CFB}\u{7EDF}\u{662F}\u{5982}\u{4F55}\u{89E3}\u{51B3}\u{5B9E}\u{9645}\u{5DE5}\u{7A0B}\u{74F6}\u{9888}\u{7684}”，\u{5E76}\u{63D0}\u{4F9B}\u{8BE6}\u{5B9E}\u{7684}\u{5B9E}\u{9A8C}\u{6570}\u{636E}（\u{5982}\u{541E}\u{5410}\u{91CF}、\u{5EF6}\u{8FDF}、CPU/GPU \u{5F00}\u{9500}\u{7B49}）。

    ---

    ### 4. \u{5DE5}\u{4E1A}\u{754C}\u{5F71}\u{54CD}\u{529B}\u{4E0E}\u{793E}\u{533A}\u{751F}\u{6001}

    *   **MobiHoc \u{7684}\u{793E}\u{533A}**：
        *   \u{4E3B}\u{8981}\u{7531}\u{5B66}\u{672F}\u{754C}（\u{5C24}\u{5176}\u{662F}\u{65E0}\u{7EBF}\u{901A}\u{4FE1}、\u{7F51}\u{7EDC}\u{4F18}\u{5316}、\u{79FB}\u{52A8}\u{8BA1}\u{7B97}\u{9886}\u{57DF}\u{7684}\u{5B66}\u{8005}）\u{548C}\u{90E8}\u{5206}\u{7535}\u{4FE1}\u{5DE8}\u{5934}（\u{5982}\u{9AD8}\u{901A}、\u{7231}\u{7ACB}\u{4FE1}、\u{534E}\u{4E3A}\u{7B49}\u{65E0}\u{7EBF}\u{7814}\u{7A76}\u{90E8}\u{95E8}）\u{7EC4}\u{6210}。
        *   \u{7814}\u{7A76}\u{6210}\u{679C}\u{504F}\u{5411}\u{4E8E}\u{524D}\u{6CBF}\u{63A2}\u{7D22}\u{548C}\u{7406}\u{8BBA}\u{5960}\u{57FA}，\u{8DDD}\u{79BB}\u{771F}\u{6B63}\u{7684}\u{5DE5}\u{4E1A}\u{754C}\u{5927}\u{89C4}\u{6A21}\u{843D}\u{5730}\u{901A}\u{5E38}\u{6709}\u{4E00}\u{5B9A}\u{8DDD}\u{79BB}。
    *   **NSDI \u{7684}\u{793E}\u{533A}**：
        *   \u{7531}\u{9876}\u{5C16}\u{5B66}\u{672F}\u{754C}\u{4E0E}\u{5934}\u{90E8}\u{4E92}\u{8054}\u{7F51}/\u{4E91}\u{8BA1}\u{7B97}\u{5DE8}\u{5934}（\u{5982} Google、Meta、\u{5FAE}\u{8F6F}、\u{963F}\u{91CC}、\u{5B57}\u{8282}\u{8DF3}\u{52A8}\u{7B49}）\u{5171}\u{540C}\u{4E3B}\u{5BFC}。
        *   NSDI \u{4E0A}\u{7684}\u{5F88}\u{591A}\u{8BBA}\u{6587}\u{76F4}\u{63A5}\u{6765}\u{81EA}\u{4E8E}\u{8FD9}\u{4E9B}\u{5DE8}\u{5934}\u{7684}\u{5B9E}\u{9645}\u{751F}\u{4EA7}\u{7CFB}\u{7EDF}（\u{4F8B}\u{5982} Google \u{7684} TPU \u{96C6}\u{7FA4}\u{7F51}\u{7EDC}、\u{5B57}\u{8282}\u{8DF3}\u{52A8}\u{7684}\u{5927}\u{6A21}\u{578B}\u{8BAD}\u{7EC3}\u{7F51}\u{7EDC}\u{4F18}\u{5316}\u{7B49}）。\u{5176}\u{7814}\u{7A76}\u{6210}\u{679C}\u{5F80}\u{5F80}\u{80FD}\u{76F4}\u{63A5}\u{63A8}\u{52A8}\u{5DE5}\u{4E1A}\u{754C}\u{4E0B}\u{4E00}\u{4EE3}\u{6570}\u{636E}\u{4E2D}\u{5FC3}\u{548C}\u{4E91}\u{67B6}\u{6784}\u{7684}\u{53D8}\u{9769}。

    ---

    ### \u{603B}\u{7ED3}：\u{6211}\u{8BE5}\u{6295}\u{54EA}\u{4E00}\u{4E2A}？

    *   **\u{9009}\u{62E9}\u{6295} MobiHoc \u{7684}\u{60C5}\u{51B5}**：
        *   \u{4F60}\u{7684}\u{7814}\u{7A76}\u{80CC}\u{666F}\u{662F}**\u{65E0}\u{7EBF}\u{901A}\u{4FE1}、\u{79FB}\u{52A8}\u{8BA1}\u{7B97}\u{6216}\u{7269}\u{8054}\u{7F51}**。
        *   \u{4F60}\u{7684}\u{8BBA}\u{6587}\u{6838}\u{5FC3}\u{8D21}\u{732E}\u{662F}**\u{7B97}\u{6CD5}\u{8BBE}\u{8BA1}、\u{6570}\u{5B66}\u{8BC1}\u{660E}、\u{7F51}\u{7EDC}\u{5EFA}\u{6A21}\u{6216}\u{534F}\u{8BAE}\u{4F18}\u{5316}**（\u{4F8B}\u{5982}：\u{8BBE}\u{8BA1}\u{4E86}\u{4E00}\u{4E2A}\u{65E0}\u{7EBF}\u{8FB9}\u{7F18}\u{8BA1}\u{7B97}\u{7684}\u{5728}\u{7EBF}\u{8C03}\u{5EA6}\u{7B97}\u{6CD5}，\u{5E76}\u{8BC1}\u{660E}\u{4E86}\u{5176}\u{7ADE}\u{4E89}\u{6BD4}）。
        *   \u{4F60}\u{6CA1}\u{6709}\u{6761}\u{4EF6}\u{642D}\u{5EFA}\u{5927}\u{89C4}\u{6A21}\u{7684}\u{771F}\u{5B9E}\u{7269}\u{7406}\u{7CFB}\u{7EDF}，\u{4E3B}\u{8981}\u{4F9D}\u{8D56}\u{4EFF}\u{771F}（Simulation）\u{6765}\u{9A8C}\u{8BC1}\u{60F3}\u{6CD5}。
    *   **\u{9009}\u{62E9}\u{6295} NSDI \u{7684}\u{60C5}\u{51B5}**：
        *   \u{4F60}\u{7684}\u{7814}\u{7A76}\u{80CC}\u{666F}\u{662F}**\u{8BA1}\u{7B97}\u{673A}\u{7CFB}\u{7EDF}、\u{5206}\u{5E03}\u{5F0F}\u{7CFB}\u{7EDF}、\u{4E91}\u{8BA1}\u{7B97}\u{6216}\u{7F51}\u{7EDC}\u{67B6}\u{6784}**。
        *   \u{4F60}**\u{4EB2}\u{624B}\u{5B9E}\u{73B0}\u{4E86}\u{4E00}\u{4E2A}\u{7CFB}\u{7EDF}\u{539F}\u{578B}**（\u{5199}\u{4E86}\u{6210}\u{5343}\u{4E0A}\u{4E07}\u{884C}\u{4EE3}\u{7801}），\u{5E76}\u{5728}\u{771F}\u{5B9E}\u{6D4B}\u{8BD5}\u{5E8A}（Testbed）\u{6216}\u{771F}\u{5B9E}\u{7F51}\u{7EDC}\u{73AF}\u{5883}\u{4E2D}\u{8FDB}\u{884C}\u{4E86}\u{8BC4}\u{6D4B}。
        *   \u{4F60}\u{7684}\u{5DE5}\u{4F5C}\u{89E3}\u{51B3}\u{4E86}\u{5927}\u{89C4}\u{6A21}\u{7F51}\u{7EDC}\u{7CFB}\u{7EDF}\u{4E2D}\u{7684}\u{5B9E}\u{9645}\u{75DB}\u{70B9}（\u{4F8B}\u{5982}：\u{5982}\u{4F55}\u{8BA9} 10000 \u{5F20} GPU \u{5728}\u{5927}\u{6A21}\u{578B}\u{8BAD}\u{7EC3}\u{65F6}\u{7684}\u{7F51}\u{7EDC}\u{901A}\u{4FE1}\u{6548}\u{7387}\u{63D0}\u{5347} 30%）。
    """
}
