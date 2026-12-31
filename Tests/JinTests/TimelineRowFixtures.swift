import AppKit
import SwiftUI
@testable import Jin

/// Shared fixtures for the timeline geometry probes. The prose is the real
/// content of the conversation that reproduced the "clipped bubble + giant
/// gap" report (markdown headings, bold runs, numbered weaknesses, a CJK
/// tail) — the shapes where SwiftUI's ideal size and its width-wrapped size
/// diverge, which is what the whole bug family turns on.
@MainActor
enum TimelineRowFixtures {

    // MARK: - Rows

    static func item(
        role: String,
        text: String? = nil,
        blocks: [RenderedMessageBlock]? = nil,
        copyText: String? = nil
    ) -> MessageRenderItem {
        MessageRenderItem(
            id: UUID(),
            role: role,
            timestamp: Date(timeIntervalSince1970: 1),
            renderedBlocks: blocks ?? [.content(anchorID: "text-0", part: .text(text ?? ""))],
            toolCalls: [],
            searchActivities: [],
            codeExecutionActivities: [],
            assistantModelLabel: role == "assistant" ? "gpt-5.6-sol" : nil,
            assistantProviderIconID: nil,
            responseMetrics: nil,
            copyText: copyText ?? text ?? "",
            preferredRenderMode: .fullWeb,
            isMemoryIntensiveAssistantContent: false,
            collapsedPreview: nil,
            canEditUserMessage: role == "user",
            canDeleteResponse: role == "assistant",
            perMessageMCPServerNames: []
        )
    }

    static func thinkingItem(text: String, thinking: String) -> MessageRenderItem {
        item(
            role: "assistant",
            blocks: [
                .content(anchorID: "thinking-0", part: .thinking(ThinkingBlock(text: thinking))),
                .content(anchorID: "text-0", part: .text(text)),
            ],
            copyText: text
        )
    }

    /// The shape of the row reported as "top of the reply is missing until I
    /// scroll": a web-search strip plus a collapsed thinking block and NO text
    /// body, so the row is short chrome-only content whose height moves as the
    /// search/thinking rows resolve.
    static func searchAndThinkingOnlyItem() -> MessageRenderItem {
        let activities = (0..<8).map { index in
            SearchActivity(
                id: "search-\(index)",
                type: index == 0 ? "web_search_call" : "open_page",
                status: .completed,
                arguments: [
                    "query": AnyCodable("the weepies \u{662F}\u{4E0D}\u{6D3B}\u{8DC3}\u{4E86}\u{5417}"),
                    "url": AnyCodable("https://example\(index).com/the-weepies"),
                ]
            )
        }
        return MessageRenderItem(
            id: UUID(),
            role: "assistant",
            timestamp: Date(timeIntervalSince1970: 1),
            renderedBlocks: [
                .content(anchorID: "thinking-0", part: .thinking(ThinkingBlock(text: thinkingText))),
            ],
            toolCalls: [],
            searchActivities: activities,
            codeExecutionActivities: [],
            assistantModelLabel: "Qwen3.8 Max",
            assistantProviderIconID: nil,
            responseMetrics: nil,
            copyText: "",
            preferredRenderMode: .fullWeb,
            isMemoryIntensiveAssistantContent: false,
            collapsedPreview: nil,
            canEditUserMessage: false,
            canDeleteResponse: true,
            perMessageMCPServerNames: []
        )
    }

    /// Same shape as the reported conversation, plus the block kinds that
    /// measure late: long user paste, long reasoning reply, short user
    /// follow-up, reply, two long CJK user turns, reply, a code+table reply, a
    /// short CJK turn, a search/thinking-only row, and a wide-code reply.
    static func reportedConversation() -> [MessageRenderItem] {
        [
            item(role: "user", text: reportedUserMessage),
            thinkingItem(text: assistantReply, thinking: thinkingText),
            item(role: "user", text: "review\u{7B80}\u{6D01}\u{4E9B}，ai\u{5473}\u{9053}\u{522B}\u{592A}\u{91CD}\u{4E86}"),
            thinkingItem(text: shortAssistantReply, thinking: thinkingText),
            item(role: "user", text: cjkUserFollowUp),
            item(role: "user", text: cjkUserFollowUp),
            thinkingItem(text: assistantReply, thinking: thinkingText),
            // Code + table: the blocks whose height lands LATE (async syntax
            // highlighting swaps bold/italic runs, which can re-wrap), so the
            // row must still end up matching what it paints.
            item(role: "assistant", text: codeAndTableReply),
            item(role: "user", text: "the weepies\u{662F}\u{4E0D}\u{6D3B}\u{8DC3}\u{4E86}\u{5417}"),
            searchAndThinkingOnlyItem(),
            item(role: "assistant", text: wideCodeReply),
        ]
    }

    // MARK: - Environment

    static func shared(columnWidth: CGFloat) -> ChatTimelineSharedInputs {
        ChatTimelineSharedInputs(
            conversationID: UUID(),
            maxBubbleWidth: ChatConversationLayoutMetrics.assistantBubbleMaxWidth(for: columnWidth),
            columnWidth: columnWidth,
            layoutCenterOffset: 0,
            assistantDisplayName: "Jin",
            providerType: .openai,
            providerIconID: nil,
            eagerCodeHighlightStartIndex: 0,
            payloadResolver: .noop,
            toolResultsByCallID: [:],
            liveToolResults: ChatLiveToolResultStore(),
            messageEntitiesByID: [:],
            interaction: interaction(),
            onOpenArtifact: { _ in },
            // `.fullWeb` is the normal rich path: markdown blocks, tables and
            // code blocks. `.nativeText` is the degraded plain-text mode for
            // huge messages and renders NO code blocks at all — fixtures on it
            // silently skip most of the view tree these probes exist to cover.
            effectiveRenderMode: { _, _ in .fullWeb },
            onExpandCollapsedContent: { _ in },
            colorScheme: .dark,
            isConversationStreaming: false,
            streamingSuppressesIdlePlaceholder: false,
            streamingActivityOwnerMessageID: nil
        )
    }

    static func epoch(entityCount: Int) -> ChatTimelineContentEpoch {
        ChatTimelineContentEpoch(
            renderRevision: 0,
            hiddenCount: 0,
            eagerCodeHighlightStartIndex: 0,
            layoutCenterOffsetBucket: 0,
            assistantDisplayName: "Jin",
            providerType: .openai,
            providerIconID: nil,
            toolResultsByCallID: [:],
            entityCount: entityCount,
            editingUserMessageID: nil,
            editSlashCommandKey: .inactive,
            textToSpeechEnabled: false,
            textToSpeechConfigured: false,
            textToSpeechPlaybackState: .idle,
            expandedCollapsedMessageIDs: [],
            colorScheme: .dark,
            appFontFamily: "",
            codeFontFamily: "",
            streamingObjectID: nil,
            streamingModelLabel: nil,
            streamingModelID: nil,
            streamingSuppressesIdlePlaceholder: false
        )
    }

    static func interaction() -> ChatMessageInteractionContext {
        ChatMessageInteractionContext(
            textToSpeechEnabled: false,
            textToSpeechConfigured: false,
            textToSpeechPlaybackState: .idle,
            editingUserMessageID: nil,
            editingUserMessageText: .constant(""),
            editingUserMessageFocused: .constant(false),
            textToSpeechIsGenerating: { _ in false },
            textToSpeechIsPlaying: { _ in false },
            textToSpeechIsPaused: { _ in false },
            onToggleSpeakAssistantMessage: { _, _ in },
            onStopSpeakAssistantMessage: { _ in },
            onRegenerate: { _ in },
            onEditUserMessage: { _ in },
            onSubmitUserEdit: { _ in },
            onCancelUserEdit: {},
            onDeleteMessage: { _ in },
            onDeleteResponse: { _ in },
            onQuoteSelection: { _, _, _ in },
            onCreateHighlight: { _ in },
            onRemoveHighlights: { _ in },
            editSlashCommand: .inactive
        )
    }

    // MARK: - Prose

    static let thinkingText = String(
        repeating: "**Evaluating the paper**\n\nWeighing the claims against the measurements. ",
        count: 12
    )

    static let reportedUserMessage = """
    ## Review

    **Recommendation:** Borderline / Weak Accept
    **Confidence:** 4/5

    ### Summary

    FlexDiT is a serving system for DiT-based image and video generation. Its main idea is to avoid assigning one fixed GPU group to an entire request. It chooses a target DoP from offline profiles, allows DiT requests to start with fewer GPUs and scale up at denoising-step boundaries, and allocates DiT and VAE separately. The system is implemented on VideoSys and SGLang Diffusion and evaluated with OpenSora and Z-Image.

    ### Strengths

    S1.The problem is important, and the motivation is convincing. In particular, the measurements showing resolution-dependent DiT scaling and different DiT/VAE behavior are useful.

    S2.The design is practical. Restricting reallocation to step boundaries avoids full preemption while still allowing released GPUs to be reused.

    S3.The evaluation covers both T2V and T2I, two runtimes, and several relevant ablations. The ablations on phase decoupling and promotion policy are especially helpful.

    ### Weaknesses

    W1.**The paper talks a lot about resource efficiency, but does not measure it directly.** Most results are latency and SLO attainment. I would like to see GPU seconds per request, utilization, and goodput. Otherwise, it is hard to tell how much of the gain comes from using resources more efficiently versus changing request ordering.

    W2.**The high-load results need more explanation.** The paper says the queue grows continuously after saturation. In that case, P90/P99 depend on the trace length and number of requests. These details, along with variance across runs and per-resolution latency, should be reported.

    W3.**Some conclusions are specific to the evaluated runtimes.** The VAE result partly comes from VideoSys and SGLang replicating VAE work across ranks. Likewise, the T2I batching conclusion is mostly inferred rather than directly measured. The observations are still valuable, but the claims should be scoped more carefully.

    W4.**The scale-out claim is somewhat limited.** In the two-node experiment, each request remains within one node, and the 64-GPU experiment is simulated. This demonstrates cluster-level scheduling, but not cross-node elastic execution.

    ### Overall

    The problem is well motivated and the experiments suggest that the approach is useful. My main concern is that the evaluation does not directly support the paper's resource efficiency claim, and some of the broader conclusions are based on runtime-specific behavior. These issues seem fixable, so I am currently **borderline, leaning weak accept**.\u{4F60}\u{89C9}\u{5F97}\u{8FD9}\u{4E2A}review\u{600E}\u{4E48}\u{6837}，\u{5E2E}\u{6211}\u{6539}\u{6539}，\u{770B}\u{80FD}\u{4E0D}\u{80FD}\u{6539}\u{6210}weak reject\u{5427}，SoCC2026
    """

    static let assistantReply = """
    ### Weaknesses

    W1.**The paper talks a lot about resource efficiency, but does not measure it directly.** Most results are latency and SLO attainment. I would like to see GPU seconds per request, utilization, and goodput.

    W2.**The high-load results need more explanation.** The paper says the queue grows continuously after saturation. In that case, P90/P99 depend on the trace length and number of requests. These details, along with variance across runs and per-resolution latency, should be reported.

    W3.**Some conclusions are specific to the evaluated runtimes.** The VAE result partly comes from VideoSys and SGLang replicating VAE work across ranks.

    W4.**The scale-out claim is somewhat limited.** In the two-node experiment, each request remains within one node, and the 64-GPU experiment is simulated.

    **Recommendation:** Weak Reject
    """

    static let shortAssistantReply = """
    \u{5982}\u{679C}\u{4F60}\u{771F}\u{5B9E}\u{5224}\u{65AD}\u{8FD9}\u{4E9B}\u{95EE}\u{9898}\u{5DF2}\u{7ECF}\u{5F71}\u{54CD}\u{8BBA}\u{6587}\u{6838}\u{5FC3}\u{7ED3}\u{8BBA}，\u{90A3}\u{4E48}\u{53EF}\u{4EE5}\u{5408}\u{7406}\u{6539}\u{6210} **Weak Reject**。\u{5173}\u{952E}\u{4E0D}\u{662F}\u{5355}\u{7EAF}\u{8C03}\u{4F4E}\u{5206}\u{6570}，\u{800C}\u{662F}\u{660E}\u{786E}：

    1. \u{8BBA}\u{6587}\u{5F62}\u{5F0F}\u{5316}\u{76EE}\u{6807}\u{5305}\u{542B} GPU-time，\u{4F46}\u{5B9E}\u{9A8C}\u{6CA1}\u{6709}\u{6D4B}\u{91CF}\u{5B83}，\u{5C5E}\u{4E8E}**\u{6838}\u{5FC3} claim–evidence mismatch**。
    2. \u{9971}\u{548C}\u{540E}\u{7684} tail latency \u{5B9E}\u{9A8C}\u{7F3A}\u{5C11}\u{5FC5}\u{8981}\u{65B9}\u{6CD5}\u{7EC6}\u{8282}，headline \u{7ED3}\u{679C}\u{53EF}\u{80FD}\u{4E0D}\u{53EF}\u{590D}\u{73B0}、\u{4E0D}\u{53EF}\u{7A33}\u{5B9A}\u{89E3}\u{91CA}。
    3. \u{8FD9}\u{4E9B}\u{95EE}\u{9898}\u{9700}\u{8981}\u{8865}\u{505A}\u{5B9E}\u{9A8C}，\u{4E0D}\u{592A}\u{53EF}\u{80FD}\u{53EA}\u{9760} rebuttal \u{6F84}\u{6E05}。
    """

    /// A code block with a line far wider than the column, so its horizontal
    /// scroll view actually claims the wheel gesture (the only case that traps
    /// vertical scrolling).
    static let wideCodeReply = """
    ```swift
    let result = controller.performHeightAudit(reason: "apply-settle", tableView: tableView, rows: rows, spacing: tableView.intercellSpacing.height, visibleTop: scrollView.documentVisibleRect.minY, now: ProcessInfo.processInfo.systemUptime)
    ```
    """

    static let codeAndTableReply = """
    \u{4E0B}\u{9762}\u{662F}\u{4E00}\u{4E2A}\u{6700}\u{5C0F}\u{5B9E}\u{73B0}，\u{6CE8}\u{610F} `intercellSpacing` \u{7684}\u{5904}\u{7406}：

    ```swift
    func performHeightAudit(reason: String) {
        tableView.enumerateAvailableRowViews { rowView, row in
            // rect(ofRow:) carries the intercell spacing; heightOfRow does not.
            let applied = rowView.frame.height - tableView.intercellSpacing.height
            let measured = cell.measuredContentHeight()
            guard abs(applied - measured) > 1 else { return }
            noteHeightOfRows(withIndexesChanged: IndexSet(integer: row))
        }
    }
    ```

    | \u{6570}\u{503C}\u{6765}\u{6E90} | \u{542B} intercellSpacing | \u{7528}\u{9014} |
    | --- | --- | --- |
    | `heightOfRow` | \u{5426} | \u{884C}\u{9AD8}\u{7684}\u{552F}\u{4E00}\u{771F}\u{6E90} |
    | `rect(ofRow:)` | \u{662F} | \u{6587}\u{6863}\u{5750}\u{6807} |
    | `rowView.frame` | \u{662F} | \u{884C}\u{5BB9}\u{5668} |
    | `cell.frame` | \u{5426} | \u{88C1}\u{526A}\u{8FB9}\u{754C} |

    \u{6240}\u{4EE5}\u{5BA1}\u{8BA1}\u{91CC}\u{5FC5}\u{987B}\u{51CF}\u{6389}\u{4E00}\u{6B21} spacing，\u{5426}\u{5219}\u{6BCF}\u{4E00}\u{884C}\u{90FD}\u{4F1A}\u{88AB}\u{5224}\u{5B9A}\u{4E3A}"\u{9AD8}\u{4E86} 16pt"。
    """

    static let cjkUserFollowUp = """
    \u{603B}\u{4F53}\u{5224}\u{65AD}：**weakness \u{7684}\u{5199}\u{6CD5}\u{6BD4}\u{4E0A}\u{4E00}\u{7248}\u{624E}\u{5B9E}\u{5F97}\u{591A}，\u{4F46}\u{5206}\u{6570}\u{548C}\u{7406}\u{7531}\u{73B0}\u{5728}\u{8131}\u{94A9}\u{4E86}。** \u{5177}\u{4F53}\u{8BF4}，W1–W4 \u{5168}\u{90E8}\u{5C5E}\u{4E8E}"\u{6CA1}\u{6D4B} / \u{6CA1}\u{8BF4}\u{6E05}"，\u{800C} Overall \u{6BB5}\u{7528}\u{6765}\u{652F}\u{6491}\u{964D}\u{5230} Weak Reject \u{7684}\u{7406}\u{7531}\u{662F}"\u{8FD9}\u{4E9B}\u{9700}\u{8981}\u{65B0}\u{5B9E}\u{9A8C}\u{800C}\u{975E}\u{6F84}\u{6E05}"——\u{8FD9}\u{53E5}\u{8BDD}\u{5BF9}\u{4F60}\u{81EA}\u{5DF1}\u{5217}\u{7684}\u{56DB}\u{6761}\u{5E76}\u{4E0D}\u{6210}\u{7ACB}。

    ## \u{6838}\u{5FC3}\u{95EE}\u{9898}：\u{591A}\u{6570} ask \u{5176}\u{5B9E}\u{662F}\u{6F84}\u{6E05}\u{6216}\u{6539}\u{5199}

    \u{9010}\u{6761}\u{5BF9}\u{4E00}\u{4E0B}\u{4F5C}\u{8005}\u{5728} rebuttal \u{91CC}\u{80FD}\u{505A}\u{4EC0}\u{4E48}：

    - W1 \u{8981} GPU-seconds / \u{5229}\u{7528}\u{7387} / goodput：\u{8FD9}\u{4E09}\u{4E2A}\u{91CF}\u{4F5C}\u{8005}\u{624B}\u{91CC}\u{7684} trace \u{57FA}\u{672C}\u{90FD}\u{80FD}\u{76F4}\u{63A5}\u{7B97}\u{51FA}\u{6765}，\u{5C5E}\u{4E8E}\u{8865}\u{8868}\u{683C}\u{800C}\u{4E0D}\u{662F}\u{8865}\u{5B9E}\u{9A8C}。
    - W2 \u{8981} trace \u{957F}\u{5EA6}、\u{8BF7}\u{6C42}\u{6570}、\u{8DE8} run \u{65B9}\u{5DEE}：\u{8FD9}\u{662F}\u{65B9}\u{6CD5}\u{7EC6}\u{8282}，\u{5199}\u{6E05}\u{695A}\u{5373}\u{53EF}。
    - W3 \u{8981}\u{628A}\u{7ED3}\u{8BBA} scope \u{5230}\u{5177}\u{4F53} runtime：\u{8FD9}\u{662F}\u{63AA}\u{8F9E}\u{4FEE}\u{6539}。
    - W4 \u{8981} cross-node elastic execution：\u{8FD9}\u{6761}\u{624D}\u{662F}\u{771F}\u{6B63}\u{9700}\u{8981}\u{65B0}\u{5B9E}\u{9A8C}\u{7684}。

    \u{6240}\u{4EE5}\u{56DB}\u{6761}\u{91CC}\u{53EA}\u{6709}\u{4E00}\u{6761}\u{652F}\u{6491}"\u{9700}\u{8981}\u{65B0}\u{5B9E}\u{9A8C}"\u{7684}\u{8BF4}\u{6CD5}。\u{5982}\u{679C}\u{6700}\u{7EC8}\u{4ECD}\u{8981}\u{7ED9} Weak Reject，\u{7406}\u{7531}\u{5E94}\u{8BE5}\u{6536}\u{655B}\u{5230} claim–evidence mismatch \u{672C}\u{8EAB}，\u{800C}\u{4E0D}\u{662F}"\u{9700}\u{8981}\u{65B0}\u{5B9E}\u{9A8C}"。
    """
}
