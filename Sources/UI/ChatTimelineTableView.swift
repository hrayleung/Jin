import AppKit
import SwiftUI

// MARK: - Shared per-row inputs

/// Value bundle of everything a single message/streaming/load-earlier cell
/// needs to rebuild its SwiftUI content. Passed wholesale from the
/// representable into the controller on every `apply`, so the controller never
/// reaches back into SwiftUI state.
struct ChatTimelineSharedInputs {
    let conversationID: UUID
    let maxBubbleWidth: CGFloat
    let columnWidth: CGFloat
    let layoutCenterOffset: CGFloat
    let assistantDisplayName: String
    let providerType: ProviderType?
    let providerIconID: String?
    let eagerCodeHighlightStartIndex: Int
    let payloadResolver: RenderedMessagePayloadResolver
    let toolResultsByCallID: [String: ToolResult]
    let liveToolResults: ChatLiveToolResultStore
    let messageEntitiesByID: [UUID: MessageEntity]
    let interaction: ChatMessageInteractionContext
    let onOpenArtifact: (RenderedArtifactVersion) -> Void
    let effectiveRenderMode: (Int, MessageRenderItem) -> MessageRenderMode
    let onExpandCollapsedContent: (UUID) -> Void
    let colorScheme: ColorScheme
    let isConversationStreaming: Bool
    let streamingSuppressesIdlePlaceholder: Bool
    /// The persisted assistant row that temporarily owns the turn's single
    /// activity orb while its empty streaming row is suppressed.
    let streamingActivityOwnerMessageID: UUID?
}

// MARK: - Row model

/// One row in the recycling timeline. Exactly mirrors the flat child list the
/// pre-rewrite SwiftUI timeline built inside its `LazyVStack`
/// (load-earlier header → messages → streaming → bottom spacer), except the
/// bottom spacer is replaced by the scroll view's bottom content inset.
enum ChatTimelineRow {
    case loadEarlier(hiddenCount: Int, pageSize: Int)
    case message(MessageRenderItem, index: Int)
    case streaming(StreamingMessageState)

    /// Stable identity used both for `ForEach`-style diffing and the height
    /// cache. The streaming row keeps a constant identity for its whole life
    /// so it is reused (and resized in place) as text streams in.
    var identity: String {
        switch self {
        case .loadEarlier:
            return "loadEarlier"
        case .message(let item, _):
            return "msg-\(item.id.uuidString)"
        case .streaming:
            return "streaming"
        }
    }
}

// MARK: - SwiftUI content for a message row

/// Single source of truth for building a `MessageRow` from the shared inputs.
/// The same construction the pre-rewrite SwiftUI timeline used, lifted here so
/// both the (legacy) SwiftUI path and the recycling table render identically.
struct ChatTimelineMessageContent: View {
    let item: MessageRenderItem
    let index: Int
    let shared: ChatTimelineSharedInputs
    @ObservedObject private var liveToolResults: ChatLiveToolResultStore

    init(item: MessageRenderItem, index: Int, shared: ChatTimelineSharedInputs) {
        self.item = item
        self.index = index
        self.shared = shared
        _liveToolResults = ObservedObject(wrappedValue: shared.liveToolResults)
    }

    var body: some View {
        let interaction = shared.interaction
        let messageEntitiesByID = shared.messageEntitiesByID
        let isConversationStreaming = liveToolResults.isConversationStreaming
        let resolvedToolResults = ChatTimelineStreamingPresentationSupport.resolvedToolResults(
            persisted: shared.toolResultsByCallID,
            live: liveToolResults.resultsByCallID
        )
        let ownsStreamingActivity = liveToolResults.streamingActivityOwnerMessageID == item.id
            && ChatTimelineStreamingPresentationSupport.isLiveToolTimeline(
                isConversationStreaming: isConversationStreaming,
                visibleToolCalls: item.visibleToolCalls,
                toolResultsByCallID: resolvedToolResults
            )
        MessageRow(
            item: item,
            maxBubbleWidth: shared.maxBubbleWidth,
            assistantDisplayName: shared.assistantDisplayName,
            providerType: shared.providerType,
            providerIconID: shared.providerIconID,
            deferCodeHighlightUpgrade: index < shared.eagerCodeHighlightStartIndex,
            payloadResolver: shared.payloadResolver,
            toolResultsByCallID: resolvedToolResults,
            isConversationStreaming: isConversationStreaming,
            showsStreamingActivity: ownsStreamingActivity,
            textToSpeechEnabled: interaction.textToSpeechEnabled,
            textToSpeechConfigured: interaction.textToSpeechConfigured,
            textToSpeechIsGenerating: interaction.textToSpeechIsGenerating(item.id),
            textToSpeechIsPlaying: interaction.textToSpeechIsPlaying(item.id),
            textToSpeechIsPaused: interaction.textToSpeechIsPaused(item.id),
            onToggleSpeakAssistantMessage: { messageID, text in
                guard let entity = messageEntitiesByID[messageID] else { return }
                interaction.onToggleSpeakAssistantMessage(entity, text)
            },
            onStopSpeakAssistantMessage: { messageID in
                guard let entity = messageEntitiesByID[messageID] else { return }
                interaction.onStopSpeakAssistantMessage(entity)
            },
            onRegenerate: { messageID in
                guard let entity = messageEntitiesByID[messageID] else { return }
                interaction.onRegenerate(entity)
            },
            onEditUserMessage: { messageID in
                guard let entity = messageEntitiesByID[messageID] else { return }
                interaction.onEditUserMessage(entity)
            },
            onDeleteMessage: { messageID in
                guard let entity = messageEntitiesByID[messageID] else { return }
                interaction.onDeleteMessage(entity)
            },
            onDeleteResponse: { messageID in
                guard let entity = messageEntitiesByID[messageID] else { return }
                interaction.onDeleteResponse(entity)
            },
            onQuoteSelection: interaction.onQuoteSelection,
            onCreateHighlight: interaction.onCreateHighlight,
            onRemoveHighlights: interaction.onRemoveHighlights,
            editingUserMessageID: interaction.editingUserMessageID,
            editingUserMessageText: interaction.editingUserMessageText,
            editingUserMessageFocused: interaction.editingUserMessageFocused,
            onSubmitUserEdit: { messageID in
                guard let entity = messageEntitiesByID[messageID] else { return }
                interaction.onSubmitUserEdit(entity)
            },
            onCancelUserEdit: interaction.onCancelUserEdit,
            editSlashCommand: interaction.editSlashCommand,
            onOpenArtifact: shared.onOpenArtifact,
            renderMode: shared.effectiveRenderMode(index, item),
            onExpandCollapsedContent: shared.onExpandCollapsedContent
        )
        .equatable()
        .environment(\.chatMessageSource, ChatMessageSource(conversationID: shared.conversationID, messageID: item.id))
    }
}

/// Wraps any per-row SwiftUI content in the same centered, fixed-column layout
/// the old `ScrollView` applied to the whole stack, plus re-injects the one
/// environment value (`colorScheme`) the message subtree reads from outside its
/// own scope (`CodeBlockView` uses it to pick the syntax theme). A freshly
/// created `NSHostingView` does not inherit the parent SwiftUI environment, so
/// this re-injection is required.
@ViewBuilder
func chatTimelineCenteredContent<Content: View>(
    _ content: Content,
    shared: ChatTimelineSharedInputs,
    onContentHeight: @escaping (CGFloat) -> Void
) -> some View {
    content
        .frame(width: shared.columnWidth, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .center)
        .offset(x: shared.layoutCenterOffset)
        // In-tree height observer, attached BELOW the slot-filling frame so
        // it reads the content's NATURAL laid-out height, not the host's
        // slot. This is the authoritative row-height channel: AppKit-side
        // reads (`fittingSize` == `intrinsicContentSize` under
        // [.intrinsicContentSize]) are SwiftUI's IDEAL-size answer and go
        // stale across in-tree growth the hosting boundary never surfaces
        // (async favicon/source enrichment, disclosure mounts, highlight
        // upgrades) — rows sat clipped mid-content with nothing left to
        // re-measure them. Layout observation has neither problem.
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { onContentHeight(proxy.size.height) }
                    .onChange(of: proxy.size.height) { _, newHeight in
                        onContentHeight(newHeight)
                    }
            }
        )
        // TOP-align the root inside whatever slot the host provides. The
        // host's frame follows `intrinsicContentSize` (its ideal size) while
        // the row height follows the width-wrapped measurement — when the two
        // disagree, an unaligned root CENTERS the content in the mismatched
        // slot: a too-short host clipped glyphs at BOTH edges (the header's
        // top half and the footer icons' bottom few points — the
        // long-standing "clipped icons / half last line" bug), a too-tall
        // one floated the bubble mid-row with phantom gaps above and below.
        // Pinned to the top, any residual mismatch is bottom whitespace
        // only, which the post-settle height audit then corrects.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, shared.colorScheme)
}

// MARK: - Content epoch (apply gating)

/// Inputs that change what a cell displays for an UNCHANGED row-identity
/// list. When consecutive applies carry equal epochs (and the column width is
/// stable), the visible cells are already current and the same-IDs reconcile
/// can skip the wholesale rootView re-push + noteHeightOfRows(all rows) —
/// pin flips and composer-height applies land there with nothing
/// content-relevant changed.
///
/// Layout-only inputs (composerHeight, viewportHeight, pin state) are
/// deliberately absent: they must NOT defeat the gate, and width changes are
/// covered by the reconcile's separate `widthChanged` disjunct. Inputs whose
/// content-relevant changes also change row identities (isStreaming,
/// messageRenderLimit, message counts) are absent for the same reason — the
/// hidden-head case is covered by `hiddenCount` + `renderRevision`. Per-token
/// streaming text flows through the cell's own `@ObservedObject` and never
/// needs a re-push.
struct ChatTimelineContentEpoch: Equatable {
    let renderRevision: Int
    let hiddenCount: Int
    let eagerCodeHighlightStartIndex: Int
    let layoutCenterOffsetBucket: Int
    let assistantDisplayName: String
    let providerType: ProviderType?
    let providerIconID: String?
    let toolResultsByCallID: [String: ToolResult]
    let entityCount: Int
    let editingUserMessageID: UUID?
    let editSlashCommandKey: ChatEditSlashCommandEquatableKey
    let textToSpeechEnabled: Bool
    let textToSpeechConfigured: Bool
    let textToSpeechPlaybackState: TextToSpeechPlaybackManager.State
    let expandedCollapsedMessageIDs: Set<UUID>
    /// Re-injected environment — a freshly hosted cell doesn't inherit it.
    let colorScheme: ColorScheme
    /// Hosted subtrees self-update via AppStorage, but the gate must not
    /// suppress the re-push/re-measure a font swap needs.
    let appFontFamily: String
    let codeFontFamily: String
    /// The constant "streaming" identity can carry a NEW state object across
    /// consecutive turns.
    let streamingObjectID: ObjectIdentifier?
    let streamingModelLabel: String?
    let streamingModelID: String?
    /// When the last persisted assistant still owns in-flight MCP tools, the
    /// empty live row must collapse instead of showing a second Running card.
    let streamingSuppressesIdlePlaceholder: Bool
}

// MARK: - Scroll handle (SwiftUI ⇆ controller bridge)

/// Lets the SwiftUI overlay (the "scroll to bottom" chevron) drive the
/// AppKit controller without the controller leaking into the view tree.
@MainActor
final class ChatTimelineScrollHandle: ObservableObject {
    weak var controller: ChatTimelineTableController?

    func scrollToBottom(animated: Bool) {
        controller?.scrollToBottom(animated: animated, force: true)
    }
}

// MARK: - Representable

/// AppKit recycling replacement for the SwiftUI `ScrollView` + `LazyVStack`
/// timeline. A view-based `NSTableView` keeps only the rows whose frames
/// intersect the viewport resident, so the number of live `JinMessageTextView`
/// bridges — the proven linear driver of scroll-frame time — is bounded by the
/// viewport instead of by conversation/message length.
struct ChatTimelineTableRepresentable: NSViewControllerRepresentable {
    let conversationID: UUID
    let rows: [ChatTimelineRow]
    let shared: ChatTimelineSharedInputs
    let contentEpoch: ChatTimelineContentEpoch
    let streamingMessage: StreamingMessageState?
    let streamingModelLabel: String?
    let streamingModelID: String?
    let topInset: CGFloat
    let bottomInset: CGFloat
    let bottomTolerance: CGFloat
    let nextRenderLimit: Int
    let canLoadEarlier: Bool
    let scrollHandle: ChatTimelineScrollHandle
    /// `nil` when the minimap preference is off, which also switches off the
    /// controller's per-scroll position reporting.
    let minimapModel: ChatConversationMinimapModel?
    @Binding var isPinnedToBottom: Bool
    @Binding var messageRenderLimit: Int
    let onLoadEarlier: () -> Void

    func makeNSViewController(context: Context) -> ChatTimelineTableController {
        let controller = ChatTimelineTableController()
        scrollHandle.controller = controller
        bindMinimap(to: controller)
        return controller
    }

    func updateNSViewController(_ controller: ChatTimelineTableController, context: Context) {
        scrollHandle.controller = controller
        bindMinimap(to: controller)
        controller.setStreamingModelInfo(label: streamingModelLabel, id: streamingModelID)
        controller.apply(
            ChatTimelineTableController.Model(
                conversationID: conversationID,
                rows: rows,
                shared: shared,
                contentEpoch: contentEpoch,
                streamingMessage: streamingMessage,
                topInset: topInset,
                bottomInset: bottomInset,
                bottomTolerance: bottomTolerance,
                nextRenderLimit: nextRenderLimit,
                canLoadEarlier: canLoadEarlier,
                setPinned: { isPinnedToBottom = $0 },
                setRenderLimit: { messageRenderLimit = $0 },
                onLoadEarlier: onLoadEarlier
            )
        )
    }

    private func bindMinimap(to controller: ChatTimelineTableController) {
        minimapModel?.controller = controller
        controller.minimapModel = minimapModel
    }
}

// MARK: - Reusable hosting cell

/// A recycled cell that hosts one SwiftUI subtree. On reuse the controller
/// swaps `rootView`; the off-screen cells AppKit releases take their resident
/// `NSTextView`s with them — the whole point of the rewrite.
final class ChatTimelineHostingCell: NSTableCellView {
    static let identifier = NSUserInterfaceItemIdentifier("ChatTimelineHostingCell")

    /// `NSTableCellView` is NOT flipped by default, which makes raw subview
    /// coordinates bottom-anchored: the hosted content is pinned to our top
    /// via Auto Layout, so every height change moves its raw origin, and any
    /// resize that isn't followed by a constraint pass leaves it at the old
    /// one. Measured on a live cell resized the way the table re-tiles rows
    /// (frame only, no forced layout): the host ended up 260pt ABOVE the
    /// cell's top after a shrink — masked away, so the reply lost its header
    /// and first lines until a scroll forced layout — and 300pt below it
    /// after a growth. Flipped, "pinned to the top" is origin.y == 0 at every
    /// height, so the content cannot drift out of the clip box at all.
    override var isFlipped: Bool { true }

    let host: NSHostingView<AnyView>

    /// Row identity this cell is currently showing, so a measured-height report
    /// can be matched back to the right row even after recycling.
    var currentIdentity: String?
    /// Called whenever the hosted content's natural height changes (initial
    /// layout, async markdown parse completing, favicons/highlighting loading,
    /// streaming tokens). The controller caches it and re-notes that ONE row.
    /// Reports are **coalesced to at most one per run-loop turn** so a SwiftUI
    /// disclosure height animation cannot thrash `noteHeightOfRows` multiple
    /// times inside a single frame (primary source of expand/collapse jitter).
    var onMeasuredHeight: ((String, CGFloat) -> Void)?
    private var lastReportedHeight: CGFloat = -1
    /// Latest height waiting to flush on the next main-queue turn.
    private var pendingMeasuredHeight: CGFloat?
    private var heightFlushScheduled = false
    private var flushGeneration: UInt64 = 0
    /// Set on every rootView swap; cleared once `layout()` has forced the
    /// SwiftUI commit. `host.rootView =` only SCHEDULES the view-graph
    /// rebuild, and AppKit layout is top-down (our `layout()` runs before
    /// the host's own), so without the forced flush a recycled cell's first
    /// measurement is the PREVIOUS row's committed content height reported
    /// under the NEW identity — which poisoned the height cache, triggered
    /// ±1000px scroll-anchor fights, and wrote bad heights through to the
    /// warm-start store.
    private var hostHasPendingRootSwap = false
    /// Streaming's first `layoutSubtreeIfNeeded` is deferred off the Enter
    /// turn so user-row measure and the Generating host do not share a frame.
    private var streamingHostCommitScheduled = false

    /// True for the first height report after a rootView swap — published
    /// synchronously so `noteHeightOfRows` lands the same turn as first paint
    /// (yielded flushes left a tall estimated row with a 0-height host).
    private var flushFirstMeasureImmediately = false

    override init(frame frameRect: NSRect) {
        host = NSHostingView(rootView: AnyView(EmptyView()))
        super.init(frame: frameRect)
        // Clip subviews that briefly exceed the row during disclosure
        // animation so content cannot paint into the row below. The CELL is
        // the only clip boundary: masking the HOST as well (a #419 addition)
        // clipped content at the host's intrinsic-sized frame, which can sit
        // a few points short of the width-wrapped content — that, plus the
        // root centering in the mismatched slot, WAS the "clipped footer
        // icons / half last line" bug. The top-aligned root (see
        // `chatTimelineCenteredContent`) keeps overflow strictly downward,
        // where this cell-level mask still stops it bleeding into the next
        // row — the original macOS 27 draw-past-the-cell problem stays fixed.
        clipsToBounds = true
        // Match the chat stage surface so a not-yet-committed host never
        // flashes AppKit default white / controlBackground through clear
        // scroll layers (the "blank flash" beat on send).
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.masksToBounds = true
        host.wantsLayer = true
        host.layer?.backgroundColor = NSColor.clear.cgColor
        // Leading/trailing fix width = column width; top-align the host so
        // when the table row is mid-animation (shorter or taller than the
        // SwiftUI intrinsic size for a frame) we curtain from the top instead
        // of vertically stretching the hosting view (bottom pin caused that
        // stretch/compress fight — a major jitter source).
        host.sizingOptions = [.intrinsicContentSize]
        host.translatesAutoresizingMaskIntoConstraints = false
        host.setContentHuggingPriority(.defaultHigh, for: .vertical)
        host.setContentCompressionResistancePriority(.required, for: .vertical)
        addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: leadingAnchor),
            host.trailingAnchor.constraint(equalTo: trailingAnchor),
            host.topAnchor.constraint(equalTo: topAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        if let rowFrameObservation {
            NotificationCenter.default.removeObserver(rowFrameObservation)
        }
    }

    // MARK: Keeping the clip boundary honest

    /// Observation of the enclosing `NSTableRowView`'s frame.
    ///
    /// AppKit sizes a cell view when it PLACES it in a row and does not
    /// re-frame it when that row's height later changes: after a height
    /// correction the row view is the new height while its cell keeps the old
    /// one (measured: row 330pt / host 314pt / cell stuck at its 221pt
    /// estimate, `rowView.needsLayout == false`, and forcing the row to lay
    /// out changes nothing). Since this view is the clip boundary, a stale
    /// short frame cuts the message mid-line and leaves the remainder of the
    /// row painted blank — exactly the reported "bubble cut off with a
    /// viewport-sized gap under it". Autoresizing alone doesn't save us: the
    /// mask is right (`.height`) but the table's re-tile never runs it.
    private var rowFrameObservation: NSObjectProtocol?

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        if let rowFrameObservation {
            NotificationCenter.default.removeObserver(rowFrameObservation)
            self.rowFrameObservation = nil
        }
        guard let rowView = superview as? NSTableRowView else { return }
        rowView.postsFrameChangedNotifications = true
        // `queue: nil` = delivered synchronously on the posting (main) thread,
        // so the corrected clip box is in place before the row draws.
        rowFrameObservation = NotificationCenter.default.addObserver(
            forName: NSView.frameDidChangeNotification,
            object: rowView,
            queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.syncFrameToRowView() }
        }
        syncFrameToRowView()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        syncFrameToRowView()
    }

    func syncFrameToRowViewIfNeeded() {
        syncFrameToRowView()
    }

    /// Resizes to fill the row view, preserving the vertical margins AppKit
    /// placed us with (half the table's intercell spacing on each side). A
    /// no-op in the overwhelmingly common case, so the per-scroll frame
    /// notifications cost one comparison.
    private func syncFrameToRowView() {
        // Only inside a real row: elsewhere (tests, any future reparenting)
        // the enclosing view is not a row wrapper and must not drive our size.
        guard let rowView = superview as? NSTableRowView else { return }
        // A row view is `heightOfRow + intercellSpacing.height` tall and AppKit
        // places the cell inside it with half that spacing above and below, so
        // the cell's height IS `heightOfRow`. Take the spacing from the table
        // itself; `frame.origin.y` is only a fallback for the beat before
        // AppKit has placed us.
        let spacing = (rowView.superview as? NSTableView)?.intercellSpacing.height ?? (frame.origin.y * 2)
        let target = max(0, rowView.bounds.height - max(0, spacing))
        guard target > 0, abs(frame.height - target) > 0.5 else { return }
        JinLayoutCostCounters.cellFrameSyncs += 1
        setFrameSize(NSSize(width: frame.width, height: target))
    }

    override func layout() {
        // Belt and braces: every path that measures this cell first lays it
        // out, so a stale clip box can never survive a measurement either.
        syncFrameToRowView()
        performHeightReportingLayout()
    }

    /// Latest content height reported from INSIDE the hosted SwiftUI tree
    /// (GeometryReader preference on the row content — see
    /// `chatTimelineCenteredContent`). This is the layout system's own
    /// number and keeps flowing when the AppKit-side reads go stale:
    /// NSHostingView keeps a stale `fittingSize` across internal
    /// state-driven growth (async favicon/source enrichment, disclosure
    /// mounts — the streaming path already force-flushes around the same
    /// defect), which left rows clipped mid-content with the audit blind.
    /// Reset on every root swap so a recycled cell can't serve the
    /// previous row's height.
    private var lastSwiftUIReportedHeight: CGFloat = 0

    /// Banks a height observed by the hosted SwiftUI tree and publishes it
    /// through the coalesced flush. NEVER the synchronous first-measure
    /// path: this can fire from inside a SwiftUI update (GeometryReader
    /// onAppear/onChange during `layoutSubtreeIfNeeded`), where a
    /// synchronous `noteHeightOfRows` would re-enter AppKit layout.
    func reportSwiftUIContentHeight(_ height: CGFloat) {
        let rounded = ceil(height)
        guard rounded > 0, rounded != lastSwiftUIReportedHeight else { return }
        lastSwiftUIReportedHeight = rounded
        guard let identity = currentIdentity else { return }
        guard rounded != lastReportedHeight else { return }
        pendingMeasuredHeight = rounded
        scheduleCoalescedHeightFlush(for: identity)
    }

    /// The height the row must be to show everything this cell paints.
    /// Prefers the in-tree SwiftUI report (fresh even when the hosting
    /// boundary goes stale); falls back to the width-wrapped `fittingSize`
    /// until the first report lands. Deliberately NOT
    /// `intrinsicContentSize` and NOT a max — intrinsic is the host's IDEAL
    /// size and diverges wildly on CJK/markdown content (giant blank-gap
    /// regression), and a max() would freeze any stale-HIGH fitting value.
    /// Call only after the pending root swap has been flushed (both callers
    /// do) — the reads are engine-cached, so this adds no layout passes.
    func measuredContentHeight() -> CGFloat {
        if lastSwiftUIReportedHeight > 0 { return lastSwiftUIReportedHeight }
        return ceil(host.fittingSize.height)
    }

    /// Forgets the last reported height so the next `layout()` measurement
    /// publishes even when it equals the previous value. The controller calls
    /// this when it clears its height cache (width/conversation change): the
    /// equality guard in `layout()` would otherwise swallow the re-report —
    /// a cell realized in the overdraw band then re-measures the same number,
    /// never publishes, and its row falls back to the estimator forever.
    /// Clearing `pendingMeasuredHeight` also stops a pre-clear measurement
    /// from flushing under the new cache key.
    /// Clearing `lastSwiftUIReportedHeight` matters just as much: the caller
    /// resets because the WIDTH changed, and that number was measured at the
    /// old wrap width. A resident cell that survives the apply without a
    /// `configure()` would otherwise republish the previous width's height
    /// straight into `heightCache` and the warm store under the new key.
    func resetHeightReportingBaseline() {
        lastReportedHeight = -1
        pendingMeasuredHeight = nil
        heightFlushScheduled = false
        flushGeneration &+= 1
        lastSwiftUIReportedHeight = 0
        // Match configure(): the first post-reset measurement may publish
        // synchronously, so a width change doesn't leave the row on its
        // estimate for an extra runloop turn.
        flushFirstMeasureImmediately = true
        needsLayout = true
    }

    func recordPublishedHeightBaseline(_ height: CGFloat) {
        guard height > 0 else { return }
        lastReportedHeight = height
        pendingMeasuredHeight = nil
        heightFlushScheduled = false
        flushFirstMeasureImmediately = false
        flushGeneration &+= 1
    }

    func configure(
        identity: String,
        content: AnyView,
        commitHostImmediately: Bool = true,
        publishMeasuredHeightSynchronously: Bool = true
    ) {
        JinLayoutCostCounters.cellConfigures += 1
        currentIdentity = identity
        lastReportedHeight = -1
        pendingMeasuredHeight = nil
        heightFlushScheduled = false
        flushGeneration &+= 1
        // Streaming Generating is a tight estimate. Sync first-measure
        // `noteHeightOfRows` on Enter was a full-table re-layout on the
        // same turn as the user-row host commit — the send hitch.
        flushFirstMeasureImmediately = commitHostImmediately && identity != "streaming"
        lastSwiftUIReportedHeight = 0
        host.rootView = content
        hostHasPendingRootSwap = true
        host.invalidateIntrinsicContentSize()
        // Windowed cells: commit the root swap NOW so the first display pass
        // already has SwiftUI content (not EmptyView / stale predecessor).
        // Windowless dequeues still defer to layout().
        // Streaming skips the forced subtree layout so Enter does not pay
        // two NSHostingView first measures on one turn.
        if window != nil {
            host.needsLayout = true
            if commitHostImmediately {
                host.layoutSubtreeIfNeeded()
                hostHasPendingRootSwap = false
                let measured = measuredContentHeight()
                if measured > 0 {
                    pendingMeasuredHeight = measured
                    if publishMeasuredHeightSynchronously {
                        scheduleHeightFlush(for: identity)
                    } else {
                        flushFirstMeasureImmediately = false
                        scheduleCoalescedHeightFlush(for: identity)
                    }
                }
            }
        }
        needsLayout = true
    }

    private func performHeightReportingLayout() {
        super.layout()
        // `fittingSize` is the content's natural (width-wrapped) height and is
        // independent of our imposed frame, so this reports the TRUE height even
        // while the cell is still sized to a stale estimate. `layout()` re-runs
        // whenever the host invalidates its intrinsic size (async content
        // resolving / streaming), so this catches those without polling.
        guard let identity = currentIdentity else { return }
        if hostHasPendingRootSwap {
            hostHasPendingRootSwap = false
            host.needsLayout = true
            if currentIdentity == "streaming" {
                // Enter path: the Generating host just swapped. A sync
                // `layoutSubtreeIfNeeded` here is the remaining send hitch —
                // first SwiftUI measure of a new NSHostingView on the same
                // turn as the user bubble. Commit on the next run-loop pass.
                scheduleDeferredStreamingHostCommit()
                return
            }
            // NSHostingView commits a pending rootView swap during ITS OWN
            // layout(), which (top-down) runs AFTER ours in this pass — flush
            // it now so `fittingSize` reflects the new content, not the
            // recycled predecessor's. Done here rather than only in
            // `configure()` because a dequeued cell may still be windowless.
            host.layoutSubtreeIfNeeded()
        }
        let measured = measuredContentHeight()
        guard measured > 0 else { return }
        // Coalesce: many SwiftUI animation frames can invalidate layout more
        // than once before the run loop drains. Keep the latest value and
        // publish a single report per turn.
        if measured == lastReportedHeight, pendingMeasuredHeight == nil { return }
        pendingMeasuredHeight = measured
        // Never invoke `onMeasuredHeight` (`noteHeightOfRows`) synchronously
        // from inside `NSView.layout()`: when `tableView.layout()` is running,
        // a nested `noteHeightOfRows` updates `rect(ofRow:)` while leaving
        // already-tiled `NSTableRowView`s at stale Y origins with
        // `needsLayout == false`.
        flushFirstMeasureImmediately = false
        scheduleCoalescedHeightFlush(for: identity)
    }

    private func scheduleHeightFlush(for identity: String) {
        // First measure after a root swap: publish synchronously so the
        // table does not keep a tall estimate with an unpainted short host.
        if flushFirstMeasureImmediately {
            flushFirstMeasureImmediately = false
            heightFlushScheduled = false
            guard let measured = pendingMeasuredHeight else { return }
            pendingMeasuredHeight = nil
            guard measured != lastReportedHeight else { return }
            lastReportedHeight = measured
            onMeasuredHeight?(identity, measured)
            return
        }
        scheduleCoalescedHeightFlush(for: identity)
    }

    /// Later invalidations (streaming, disclosure, in-tree reports):
    /// coalesce to one publish per runloop turn.
    private func scheduleDeferredStreamingHostCommit() {
        guard !streamingHostCommitScheduled else { return }
        streamingHostCommitScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.streamingHostCommitScheduled = false
            guard self.currentIdentity == "streaming" else { return }
            self.host.needsLayout = true
            self.needsLayout = true
        }
    }

    private func scheduleCoalescedHeightFlush(for identity: String) {
        guard !heightFlushScheduled else { return }
        heightFlushScheduled = true
        let generation = flushGeneration
        Task { @MainActor [weak self] in
            await Task.yield()
            guard let self,
                  self.flushGeneration == generation,
                  self.currentIdentity == identity else { return }
            self.heightFlushScheduled = false
            guard let measured = self.pendingMeasuredHeight else { return }
            self.pendingMeasuredHeight = nil
            guard measured != self.lastReportedHeight else { return }
            self.lastReportedHeight = measured
            self.onMeasuredHeight?(identity, measured)
        }
    }
}

// MARK: - Scroll view (wheel-event hook)

/// `NSScrollView` exposing raw `scrollWheel` events. The live-scroll
/// notifications cover drag gestures and scroller-knob tracking but NOT the
/// momentum phase or single wheel ticks — and the controller's unpin
/// decision must distinguish "the user scrolled" from "layout moved the
/// bounds" (the latter previously mis-unpinned follow-to-bottom during
/// conversation open, leaving it parked above the bottom).
final class ChatTimelineScrollView: NSScrollView {
    var onUserScrollWheel: ((NSEvent) -> Void)?

    override func scrollWheel(with event: NSEvent) {
        onUserScrollWheel?(event)
        super.scrollWheel(with: event)
    }
}

private final class ChatTimelineNSTableView: NSTableView {
    override func layout() {
        super.layout()
        syncResidentRowFramesToTableRects()
    }

    func syncResidentRowFramesToTableRects() {
        let count = numberOfRows
        guard count > 0 else { return }
        var needsCellSync: [ChatTimelineHostingCell] = []
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            context.allowsImplicitAnimation = false
            for subview in subviews {
                guard let rowView = subview as? NSTableRowView, !rowView.isHidden else { continue }
                let row = self.row(for: rowView)
                guard row >= 0, row < count else { continue }
                let expected = self.rect(ofRow: row)
                if abs(rowView.frame.minY - expected.minY) > 0.5
                    || abs(rowView.frame.height - expected.height) > 0.5 {
                    rowView.frame = expected
                    if let cell = rowView.view(atColumn: 0) as? ChatTimelineHostingCell {
                        needsCellSync.append(cell)
                    }
                }
            }
        }
        for cell in needsCellSync {
            cell.syncFrameToRowViewIfNeeded()
        }
    }
}

// MARK: - Controller

@MainActor
final class ChatTimelineTableController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {

    struct Model {
        let conversationID: UUID
        let rows: [ChatTimelineRow]
        let shared: ChatTimelineSharedInputs
        let contentEpoch: ChatTimelineContentEpoch
        let streamingMessage: StreamingMessageState?
        let topInset: CGFloat
        let bottomInset: CGFloat
        let bottomTolerance: CGFloat
        let nextRenderLimit: Int
        let canLoadEarlier: Bool
        let setPinned: (Bool) -> Void
        let setRenderLimit: (Int) -> Void
        let onLoadEarlier: () -> Void
    }

    private let scrollView = ChatTimelineScrollView()
    private let tableView = ChatTimelineNSTableView()

    private var rows: [ChatTimelineRow] = []
    private var model: Model?

    /// Real measured heights, keyed by "rowIdentity|ceil(columnWidth)". Filled
    /// by realized on-screen cells reporting their `fittingSize`; off-screen
    /// rows fall back to `estimatedHeight` so they are NEVER realized to measure.
    private var heightCache: [String: CGFloat] = [:]
    /// Memoized content-aware estimates (same key scheme). The estimator is a
    /// single O(text) pass — fine once, not fine on every `heightOfRow` call.
    private var estimateCache: [String: CGFloat] = [:]
    /// Last time each identity received a height commit — used to detect
    /// disclosure animation streams (many updates in a short window) so we
    /// skip scroll-anchor compensation that would fight the row motion.
    private var lastHeightCommitUptime: [String: TimeInterval] = [:]
    /// Identities whose measurement landed while the row was absent from
    /// `rows` and whose one-shot retry also missed (multi-step reconcile).
    /// The height cache already holds the right value for these — the next
    /// `apply` drains them with a re-note so the correct height can't sit
    /// unqueried forever.
    private var orphanMeasuredIdentities: Set<String> = []
    /// Debounced post-settle height audit (see `performHeightAudit`).
    private var heightAuditTask: Task<Void, Never>?
    /// Identities of assistant turns that currently render NOTHING.
    /// Reasoning-only turns are VISIBLE while their thinking/stage UI shows,
    /// then collapse to `rendersRow == false` once the answer lands — their
    /// cells legitimately measure ZERO, which every report path discards as
    /// a transient (`measured > 0` guards), so a height cached while visible
    /// would otherwise pin the now-empty row at hundreds of points forever:
    /// the "giant blank gap between a user message and the reply" bug.
    /// Precomputed once per content-relevant apply (`Presentation` is too
    /// expensive for `heightOfRow`, which AppKit calls per row per pass).
    private var nonRenderingIdentities: Set<String> = []
    /// While true, `documentFrameDidChange` must not re-pin — otherwise
    /// `noteHeightOfRows` during a disclosure stream fights the animation
    /// via scroll-to-bottom every frame. Cleared when the trailing pin runs.
    private var isDeferringBottomPin = false
    private var trailingBottomPinTask: Task<Void, Never>?
    /// Coalesces many `maintainBottomIfNeeded` calls that land in one runloop
    /// turn (user insert + streaming insert + height flush + composer inset)
    /// into a single pin. Without this, each call snaps the viewport and the
    /// history appears to "jump / push up" on send.
    private var coalescedBottomPinScheduled = false
    /// Stream flushes used to call `layoutSubtreeIfNeeded()` synchronously.
    /// That blocked the activity-orb display link on the same turn as
    /// markdown/tool updates, so the orb froze every token and tool step.
    /// Coalesce to one AppKit layout pass after the current turn drains.
    private var streamingLayoutFlushScheduled = false

    /// Row identities that should play the soft entrance animation. Populated
    /// on insert (appendTail / batchDiff insertions) and cleared after the
    /// appear window so a later rootView reconfigure does not re-play.
    private var appearAnimatingIdentities: Set<String> = []
    private var appearClearTask: Task<Void, Never>?

    private var currentColumnWidth: CGFloat = 0
    private var lastConversationID: UUID?
    /// Epoch of the last applied model, for the same-IDs reconcile gate.
    /// `nil` (fresh controller / new conversation) always counts as changed.
    private var lastAppliedContentEpoch: ChatTimelineContentEpoch?
    /// Last applied activity-orb owner. Identity mutations skip survivors, so
    /// a finish that only removes the streaming row must still reconfigure
    /// this persisted assistant or Connecting stays up until chat switch.
    private var lastStreamingActivityOwnerMessageID: UUID?

    // Scroll-ahead markdown prewarm (see ChatTimelineScrollPrewarmPlanner).
    // Debounce and warm tasks are held separately: cancelling the debounce
    // before it fires prevents a wave; the warm task is detached and needs
    // its own cancellation on conversation switch.
    private var scrollPrewarmDebounceTask: Task<Void, Never>?
    private var scrollPrewarmTask: Task<Void, Never>?
    private var lastScrollPrewarmTopRow = Int.min

    /// Weak on BOTH sides — the model already holds a weak `controller`, and a
    /// strong reference here would close the cycle. `nil` also means "the rail
    /// is switched off", which `reportMinimapPosition` uses to short-circuit.
    weak var minimapModel: ChatConversationMinimapModel?
    /// Last message id handed to the minimap, so the per-scroll report can bail
    /// before touching the model (which would otherwise publish nothing, but
    /// still cost a hop) — `boundsDidChange` runs at streaming frequency.
    private var lastReportedMinimapMessageID: UUID?

    // Pin / scroll-intent state. These mirror the old SwiftUI machinery:
    // `shouldMaintainBottom` is the latch that keeps follow-to-bottom alive
    // until the user scrolls away; `isProgrammaticScrolling` suppresses the
    // unpin that our own bottom-scrolls would otherwise trigger. Unpin is
    // GESTURE-GATED: only wheel events / live-scroll tracking count as user
    // intent — bounds changes caused by layout (rows re-measuring during
    // open) can no longer disengage follow-to-bottom.
    private var shouldMaintainBottom = true
    private var isProgrammaticScrolling = false
    private var isPinned = true
    private var isUserLiveScrolling = false
    private var lastUserScrollEventAt: TimeInterval = 0

    private var recentUserScrollGesture: Bool {
        isUserLiveScrolling
            || ProcessInfo.processInfo.systemUptime - lastUserScrollEventAt < 0.15
    }

    // MARK: View lifecycle

    override func loadView() {
        tableView.dataSource = self
        tableView.delegate = self
        tableView.headerView = nil
        tableView.backgroundColor = .clear
        tableView.style = .plain
        // CRITICAL for recycling: use the `heightOfRow` DELEGATE path, NOT
        // `usesAutomaticRowHeights`. With automatic (Auto-Layout self-sizing)
        // heights the table must REALIZE every row's cell — NSHostingView + all
        // that message's NSTextViews — just to learn its height, so every cell
        // stays resident and scroll cost is linear in conversation length (the
        // exact regression we're fixing). `heightOfRow` returns a NUMBER and
        // never realizes off-screen cells, so only the viewport's cells live.
        // Correct heights still come from the LIVE cell: each realized cell
        // reports its real `fittingSize` height (after async content loads) via
        // `onMeasuredHeight`, which caches it and re-notes that one row.
        tableView.usesAutomaticRowHeights = false
        tableView.selectionHighlightStyle = .none
        tableView.allowsColumnReordering = false
        tableView.allowsColumnResizing = false
        tableView.allowsColumnSelection = false
        tableView.allowsEmptySelection = true
        tableView.allowsMultipleSelection = false
        tableView.gridStyleMask = []
        // 16pt vertical gap between rows == the old LazyVStack `spacing: 16`.
        tableView.intercellSpacing = NSSize(width: 0, height: 16)
        tableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("message"))
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        scrollView.backgroundColor = .clear
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.scrollerStyle = preferredScrollerStyle()
        scrollView.contentView.postsBoundsChangedNotifications = true
        // The document (table) grows as rows self-size taller (async content
        // resolving, tokens streaming in). Observe that to keep the viewport
        // pinned to the bottom while following a stream.
        tableView.postsFrameChangedNotifications = true

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(boundsDidChange),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(documentFrameDidChange),
            name: NSView.frameDidChangeNotification,
            object: tableView
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(userWillStartLiveScroll),
            name: NSScrollView.willStartLiveScrollNotification,
            object: scrollView
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(userDidEndLiveScroll),
            name: NSScrollView.didEndLiveScrollNotification,
            object: scrollView
        )

        scrollView.onUserScrollWheel = { [weak self] event in
            self?.handleUserScrollWheel(event)
        }

        view = scrollView
    }

    /// The "user scroll wins instantly" guarantee: the very first upward
    /// wheel tick disables follow-to-bottom BEFORE the next streaming
    /// flush's `documentFrameDidChange` could fight the gesture.
    private func handleUserScrollWheel(_ event: NSEvent) {
        lastUserScrollEventAt = ProcessInfo.processInfo.systemUptime
        // `scrollingDeltaY` is already natural-scrolling-adjusted: positive
        // means the content should move down, i.e. the user is scrolling UP
        // toward older messages.
        if event.scrollingDeltaY > 0 {
            shouldMaintainBottom = false
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func preferredScrollerStyle() -> NSScroller.Style {
        let useOverlay = UserDefaults.standard.object(forKey: AppPreferenceKeys.useOverlayScrollbars) as? Bool ?? true
        return useOverlay ? .overlay : NSScroller.preferredScrollerStyle
    }

    // MARK: Apply model

    func apply(_ newModel: Model) {
        // Runs on both exits (the conversation-changed branch returns early).
        defer { scheduleMinimapSync() }

        let previousRows = rows
        let previousEditingUserMessageID = lastAppliedContentEpoch?.editingUserMessageID
        let previousStreamingActivityOwnerMessageID = lastStreamingActivityOwnerMessageID
        let widthChanged = abs(currentColumnWidth - newModel.shared.columnWidth) > 0.5
        let conversationChanged = lastConversationID != newModel.conversationID
        let epochChanged = lastAppliedContentEpoch != newModel.contentEpoch
        let rowIDsChanged = previousRows.map(\.identity) != newModel.rows.map(\.identity)
        let insetsChanged = abs(scrollView.contentInsets.top - newModel.topInset) > 0.5
            || abs(scrollView.contentInsets.bottom - newModel.bottomInset) > 0.5

        model = newModel
        newModel.shared.liveToolResults.applyTimelinePresentation(
            isConversationStreaming: newModel.shared.isConversationStreaming,
            activityOwnerMessageID: newModel.shared.streamingActivityOwnerMessageID,
            suppressIdleStreamingPlaceholder: newModel.shared.streamingSuppressesIdlePlaceholder
        )
        // Visibility (rendersRow) inputs all live in the content epoch;
        // rebuild the set whenever they can have changed — BEFORE any table
        // mutation so `heightOfRow` never classifies against a stale set.
        // This is also the moment a reasoning-only turn flips visible →
        // empty, which purges its stale cached height.
        if epochChanged || conversationChanged || rowIDsChanged {
            rebuildNonRenderingIdentities(for: newModel.rows, shared: newModel.shared)
        }
        // Keep `rows` as previousRows until reconcile mutates the table when
        // identities change — advertising the new count while the table still
        // holds old row views is a classic blank-frame source mid-apply.
        if !rowIDsChanged {
            rows = newModel.rows
        }
        // The streaming row keeps one constant identity, so its height-cache
        // entry outlives the row itself and the NEXT stream would open at the
        // PREVIOUS stream's final height for a beat. Drop it when the row
        // leaves the list — BEFORE `currentColumnWidth` updates, since the
        // entry lives under the width it was measured at.
        let hadStreaming = previousRows.contains { if case .streaming = $0 { return true } else { return false } }
        let hasStreaming = newModel.rows.contains { if case .streaming = $0 { return true } else { return false } }
        if hadStreaming, !hasStreaming {
            heightCache[heightKey("streaming")] = nil
        }
        // After persist the live bubble is cleared so it does not clone the
        // Running card. Drop the pre-persist height or the empty row stays
        // as tall as the old assistant bubble.
        if hasStreaming,
           newModel.shared.streamingSuppressesIdlePlaceholder,
           !(newModel.streamingMessage?.hasVisiblePresentation ?? false) {
            heightCache[heightKey("streaming")] = nil
            estimateCache[heightKey("streaming")] = nil
        }

        currentColumnWidth = newModel.shared.columnWidth
        lastAppliedContentEpoch = newModel.contentEpoch
        lastStreamingActivityOwnerMessageID = newModel.shared.streamingActivityOwnerMessageID

        scrollView.scrollerStyle = preferredScrollerStyle()

        // Heights are width-dependent (keyed by ceil(columnWidth)); drop the
        // caches on a width change so rows re-measure at the new wrap width.
        if widthChanged {
            heightCache.removeAll(keepingCapacity: true)
            lastHeightCommitUptime.removeAll(keepingCapacity: true)
            cancelTrailingBottomPin()
            estimateCache.removeAll(keepingCapacity: true)
            resetResidentHeightReportingBaselines()
        }

        if conversationChanged {
            rows = newModel.rows
            lastConversationID = newModel.conversationID
            shouldMaintainBottom = true
            heightCache.removeAll(keepingCapacity: true)
            lastHeightCommitUptime.removeAll(keepingCapacity: true)
            cancelTrailingBottomPin()
            resetResidentHeightReportingBaselines()
            orphanMeasuredIdentities.removeAll(keepingCapacity: true)
            appearAnimatingIdentities.removeAll(keepingCapacity: true)
            appearClearTask?.cancel()
            appearClearTask = nil
            estimateCache.removeAll(keepingCapacity: true)
            cancelScrollPrewarm()
            applyContentInsets(top: newModel.topInset, bottom: newModel.bottomInset)
            seedHeightsFromStore()
            reloadDataPreservingPin()
            // Deterministic open-at-bottom: pin once now; every later height
            // correction re-pins via `documentFrameDidChange` for as long as
            // `shouldMaintainBottom` holds — which, with gesture-gated unpin,
            // is "until the user actually scrolls". The previous fixed
            // 0/0.12/0.5s settle timers missed content that measured late
            // (a big code block at the tail) and left the view parked short
            // of the bottom.
            tableView.layoutSubtreeIfNeeded()
            view.layoutSubtreeIfNeeded()
            scrollToBottom(animated: false, force: true)
            // Longer settle window on open: async markdown parses of the
            // whole visible tail are still landing.
            scheduleHeightAudit(reason: "conversation-open", delayNanoseconds: 700_000_000)
            return
        }

        // Composer height changes bottomInset on the same turn as a send
        // insert. Applying insets BEFORE row mutation resizes the clip and
        // briefly shows surface through empty geometry. Defer insets until
        // after reconcile when row identities also change.
        if insetsChanged, !rowIDsChanged {
            applyContentInsets(top: newModel.topInset, bottom: newModel.bottomInset)
        }

        if rowIDsChanged {
            let previousPlan = ChatTimelineReconcilePlanner.plan(
                oldIDs: previousRows.map(\.identity),
                newIDs: newModel.rows.map(\.identity)
            )
            // Pass newModel.rows explicitly; `self.rows` is still previous.
            reconcile(
                old: previousRows,
                new: newModel.rows,
                widthChanged: widthChanged,
                epochChanged: epochChanged
            )
            rows = newModel.rows
            if insetsChanged {
                applyContentInsets(top: newModel.topInset, bottom: newModel.bottomInset)
                // Match maintainBottomIfNeeded: never yank the viewport while
                // the user is mid-gesture (scrollToBottom has no live-scroll guard).
                if shouldMaintainBottom, !isUserLiveScrolling {
                    tableView.layoutSubtreeIfNeeded()
                    view.layoutSubtreeIfNeeded()
                    scrollToBottom(animated: false, force: false)
                }
            }
            if widthChanged, previousPlan != .fullReload, !rows.isEmpty {
                reloadVisibleContent(noteChangedHeights: false)
                withoutTableAnimation {
                    tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integersIn: 0..<rows.count))
                }
            }
            // Identity mutations do not reconfigure surviving cells.
            // An edit+truncate would otherwise leave the user bubble on the
            // now-empty editor until a later epoch reload.
            reloadSurvivingRowsIfNeeded(
                old: previousRows,
                new: newModel.rows,
                previousEditingUserMessageID: previousEditingUserMessageID,
                newEditingUserMessageID: newModel.contentEpoch.editingUserMessageID,
                previousStreamingActivityOwnerMessageID: previousStreamingActivityOwnerMessageID,
                newStreamingActivityOwnerMessageID: newModel.shared.streamingActivityOwnerMessageID
            )
        } else {
            reconcile(old: previousRows, new: rows, widthChanged: widthChanged, epochChanged: epochChanged)
        }

        drainOrphanMeasuredHeights()

        // Self-healing backstop: audit resident rows once this burst of
        // applies settles. Armed only for applies that could have changed
        // content geometry — pure pin-flip/composer applies (no row, width,
        // or epoch change) skip it, and scroll paths never arm it.
        if rowIDsChanged || widthChanged || epochChanged {
            scheduleHeightAudit(reason: widthChanged ? "width-change" : "apply-settle")
        }
    }

    private func withoutTableAnimation(_ body: () -> Void) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            context.allowsImplicitAnimation = false
            body()
        }
        tableView.syncResidentRowFramesToTableRects()
    }

    /// Settles measurements whose row was absent from `rows` when they landed
    /// AND whose one-shot retry also missed. The height cache is already
    /// correct for these — the table just never re-queried `heightOfRow`.
    /// Identities present again get a re-note; the rest either left for good
    /// or will re-measure through `viewFor` → `configure` when they realize,
    /// so the whole set clears either way.
    private func drainOrphanMeasuredHeights() {
        guard !orphanMeasuredIdentities.isEmpty else { return }
        var indexes = IndexSet()
        for identity in orphanMeasuredIdentities {
            if let index = rows.firstIndex(where: { $0.identity == identity }) {
                indexes.insert(index)
            }
        }
        orphanMeasuredIdentities.removeAll(keepingCapacity: true)
        guard !indexes.isEmpty else { return }
        withoutTableAnimation {
            tableView.noteHeightOfRows(withIndexesChanged: indexes)
        }
        if shouldMaintainBottom { maintainBottomIfNeeded() }
    }

    // MARK: Post-settle height audit (self-healing backstop)

    /// Arms (or re-arms) the audit. Debounced so a burst of applies (a
    /// streaming settle is several in quick succession) runs ONE audit after
    /// things quiet down; deferred once if the user is mid-gesture. Never
    /// armed from scroll paths — steady-state scrolling costs nothing.
    private func scheduleHeightAudit(reason: String, delayNanoseconds: UInt64 = 450_000_000) {
        heightAuditTask?.cancel()
        heightAuditTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: delayNanoseconds)
            guard let self, !Task.isCancelled else { return }
            self.heightAuditTask = nil
            if self.isUserLiveScrolling {
                // Preserve the caller's window when deferring mid-gesture.
                self.scheduleHeightAudit(reason: reason, delayNanoseconds: delayNanoseconds)
                return
            }
            self.performHeightAudit(reason: reason)
        }
    }

    /// Compares, for every resident non-streaming row, the height the table
    /// APPLIED (the cell's frame — the boundary the masks clip at) against
    /// the height the cell's content actually needs. Any defect that leaves
    /// the applied height short — a measurement raced by async content, a
    /// report swallowed by the equality guard, a stale memo — used to be a
    /// permanent bottom-clip because nothing re-examined settled rows. Two
    /// phases: collect every sample against live geometry first, then act,
    /// so one row's correction can't skew another's reading. Corrections are
    /// logged as `height_audit`; a healthy steady state logs nothing.
    private func performHeightAudit(reason: String) {
        struct Sample {
            let identity: String
            let index: Int
            let applied: CGFloat
            let measured: CGFloat
            let cached: CGFloat?
            let action: ChatTimelineHeightAuditPlanner.Action
        }
        var samples: [Sample] = []
        JinLayoutCostCounters.heightAudits += 1
        tableView.enumerateAvailableRowViews { rowView, row in
            JinLayoutCostCounters.auditRowsSampled += 1
            guard row >= 0, row < self.rows.count,
                  let cell = rowView.view(atColumn: 0) as? ChatTimelineHostingCell else { return }
            let rowModel = self.rows[row]
            // The streaming row grows every flush and owns its own reporting.
            if case .streaming = rowModel { return }
            // A cell mid-recycle can briefly show another identity; auditing
            // it would attribute the wrong measurement to this row.
            guard cell.currentIdentity == rowModel.identity else { return }
            // The height AppKit applied from `heightOfRow`. The row view's
            // frame carries that height PLUS `intercellSpacing.height`
            // (pinned by `testRowRectIncludesIntercellSpacingButHeightOfRow…`),
            // so it has to come back out — comparing the raw frame against a
            // content measurement made every settled row look exactly one
            // spacing too tall, which is why production logs showed
            // `applied == measured + 16` on every single audit sample: a
            // permanent stream of no-op "corrections", each dragging the
            // viewport by 16pt per above-fold row.
            let applied = rowView.frame.height - self.tableView.intercellSpacing.height
            // Non-rendering turns legitimately measure ZERO, which the
            // planner's `measured > 0` guard treats as transient — special-
            // case them here so a phantom-tall empty row still re-notes down
            // to its pinned ~zero height.
            if self.nonRenderingIdentities.contains(rowModel.identity) {
                if applied > 1.5 {
                    samples.append(Sample(
                        identity: rowModel.identity,
                        index: row,
                        applied: applied,
                        measured: 1,
                        cached: self.heightCache[self.heightKey(rowModel.identity)],
                        action: .renoteOnly
                    ))
                }
                return
            }
            cell.syncFrameToRowViewIfNeeded()
            cell.layoutSubtreeIfNeeded()
            let measured = cell.measuredContentHeight()
            let cached = self.heightCache[self.heightKey(rowModel.identity)]
            let rowRect = self.tableView.rect(ofRow: row)
            let frameDesync = abs(rowView.frame.minY - rowRect.minY) > 1.5
                || abs(rowView.frame.height - rowRect.height) > 1.5
            let action = ChatTimelineHeightAuditPlanner.action(
                appliedRowHeight: applied,
                measuredHeight: measured,
                cachedHeight: cached
            )
            let resolvedAction: ChatTimelineHeightAuditPlanner.Action =
                action != .none ? action : (frameDesync ? .renoteOnly : .none)
            guard resolvedAction != .none else { return }
            samples.append(Sample(
                identity: rowModel.identity,
                index: row,
                applied: applied,
                measured: measured,
                cached: cached,
                action: resolvedAction
            ))
        }
        guard !samples.isEmpty else { return }

        // Apply ALL corrections as one batch: one cache/store write pass, one
        // zero-duration note, one scroll compensation from the summed
        // above-viewport delta — N per-sample compensations lurched the
        // viewport once per corrected row.
        var correctedIndexes = IndexSet()
        var aboveViewportDelta: CGFloat = 0
        let visibleTop = scrollView.documentVisibleRect.minY
        let now = ProcessInfo.processInfo.systemUptime
        for sample in samples {
            logHeightAudit(
                identity: sample.identity,
                applied: sample.applied,
                measured: sample.measured,
                cached: sample.cached,
                action: sample.action,
                reason: reason
            )
            if sample.measured > 0 {
                heightCache[heightKey(sample.identity)] = sample.measured
                lastHeightCommitUptime[sample.identity] = now
                if sample.measured > 1.5 {
                    // Layout-derived value — safe to write through so a stale
                    // warm-start seed doesn't re-poison the next open.
                    storeMeasuredHeight(identity: sample.identity, height: sample.measured)
                }
                if tableView.rect(ofRow: sample.index).minY < visibleTop - 0.5 {
                    aboveViewportDelta += sample.measured - sample.applied
                }
            }
            correctedIndexes.insert(sample.index)
        }
        withoutTableAnimation {
            tableView.noteHeightOfRows(withIndexesChanged: correctedIndexes)
        }
        if shouldMaintainBottom {
            maintainBottomIfNeeded()
        } else if abs(aboveViewportDelta) > 0.5 {
            let clip = scrollView.contentView
            let topLimit = -scrollView.contentInsets.top
            let maxOriginY = tableView.frame.height - clip.bounds.height + scrollView.contentInsets.bottom
            let targetY = min(max(clip.bounds.origin.y + aboveViewportDelta, topLimit), max(topLimit, maxOriginY))
            isProgrammaticScrolling = true
            clip.setBoundsOrigin(NSPoint(x: clip.bounds.origin.x, y: targetY))
            scrollView.reflectScrolledClipView(clip)
            DispatchQueue.main.async { [weak self] in self?.isProgrammaticScrolling = false }
        }
    }

    private func logHeightAudit(
        identity: String,
        applied: CGFloat,
        measured: CGFloat,
        cached: CGFloat?,
        action: ChatTimelineHeightAuditPlanner.Action,
        reason: String
    ) {
        ChatDiagnosticLogger.log(
            runId: "scroll-perf",
            hypothesisId: "height-audit",
            message: "height_audit",
            data: [
                "identity": identity,
                "applied": String(format: "%.1f", applied),
                "measured": String(format: "%.1f", measured),
                "cached": cached.map { String(format: "%.1f", $0) } ?? "nil",
                "action": action == .renoteOnly ? "renote" : "report",
                "reason": reason,
                "width": String(format: "%.0f", currentColumnWidth),
            ]
        )
    }

    private func applyContentInsets(top: CGFloat, bottom: CGFloat) {
        scrollView.contentInsets = NSEdgeInsets(top: top, left: 0, bottom: bottom, right: 0)
        // AppKit insets the overlay scroller track by `contentInsets`, so
        // with the composer-sized bottom inset the knob could never reach
        // the bottom of the window even at max scroll. Negative
        // `scrollerInsets` cancel that and restore a full-height track.
        scrollView.scrollerInsets = NSEdgeInsets(top: -top, left: 0, bottom: -bottom, right: 0)
    }

    /// `reloadData` + re-note all row heights. On macOS 13.0 the automatic
    /// row-height cache goes stale after `reloadData`; re-noting forces a clean
    /// re-query. (christiantietze.de)
    private func reloadDataPreservingPin() {
        tableView.reloadData()
        // Log AFTER cells have had a chance to realize (reloadData realizes
        // lazily), so the count reflects resident bridges, not zero.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.logResidentTextViewCount("loaded")
        }
        guard !rows.isEmpty else { return }
        withoutTableAnimation {
            tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integersIn: 0..<rows.count))
        }
    }

    /// Diff old→new rows and apply the minimal table mutation, preserving
    /// scroll position (and follow-to-bottom) wherever possible.
    private func reconcile(old: [ChatTimelineRow], new: [ChatTimelineRow], widthChanged: Bool, epochChanged: Bool) {
        let oldIDs = old.map(\.identity)
        let newIDs = new.map(\.identity)
        let plan = ChatTimelineReconcilePlanner.plan(oldIDs: oldIDs, newIDs: newIDs)
        logReconcilePlan(plan, oldCount: oldIDs.count, newCount: newIDs.count)

        switch plan {
        case .identical:
            // Same rows: a width change (cells re-wrap at the new column width)
            // and/or an in-place content edit. Re-push content into the visible
            // cells (rebuilds with the current shared.columnWidth + new content).
            //
            // Pin flips and composer-height applies land here with nothing
            // content-relevant changed; re-pushing every visible rootView
            // (each swap forces a synchronous layoutSubtreeIfNeeded in the
            // next cell.layout()) plus noteHeightOfRows(all) was the
            // scroll-time invalidation storm.
            guard widthChanged || epochChanged else {
                maintainBottomIfNeeded()
                return
            }
            reloadVisibleContent(noteChangedHeights: !widthChanged)
            // Width changes re-wrap every row — must re-note all heights.
            // Epoch-only changes (TTS, tools, streaming model label, expand
            // set) used to also noteHeightOfRows(0..<count), which re-laid out
            // every historical row and snapped the pin mid-stream ("history
            // jumps / fonts reflow"). Cells that actually resize self-report
            // via the coalesced height flush instead.
            if widthChanged, !new.isEmpty {
                withoutTableAnimation {
                    tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integersIn: 0..<new.count))
                }
            }
            maintainBottomIfNeeded()

        case .reloadInPlace(let changed):
            // Same count but some rows differ in place (commonly the streaming
            // row being replaced by the finished message at the same tail index).
            // No soft-enter here: the finished assistant message must appear
            // fully opaque immediately (appear animation is streaming-only).
            rows = new
            withoutTableAnimation {
                tableView.reloadData(forRowIndexes: changed, columnIndexes: IndexSet(integer: 0))
                tableView.noteHeightOfRows(withIndexesChanged: changed)
            }
            maintainBottomIfNeeded()

        case .appendTail(let inserted):
            // Pure append at the tail (new messages / streaming row appears).
            // Soft entrance lives inside the hosted SwiftUI cell — AppKit row
            // slide animations fight measured heights and read as jitter.
            markAppearAnimating(identities: new[inserted].map(\.identity))
            // Pre-seed height cache with estimates so the first layout doesn't
            // go estimate→measure with a large delta for each new row.
            // `self.rows` may still be the previous list until apply finishes
            // assigning; estimate against `new`.
            for index in inserted {
                guard index >= 0, index < new.count else { continue }
                let row = new[index]
                let key = heightKey(row.identity)
                if heightCache[key] == nil {
                    heightCache[key] = estimatedHeight(for: row)
                }
            }
            // Install new row list immediately before table mutation so
            // dataSource/heightOfRow match insertRows.
            rows = new
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0
                context.allowsImplicitAnimation = false
                tableView.beginUpdates()
                tableView.insertRows(at: IndexSet(integersIn: inserted), withAnimation: [])
                tableView.endUpdates()
            }
            // Remeasure only user/message rows. A full-table
            // `layoutSubtreeIfNeeded` here (plus another inside pin) was the
            // Enter hitch: the Generating orb painted, then the main thread
            // laid out every resident host before the display link could tick.
            // Streaming uses the pre-seeded estimate; deferred remesure
            // corrects fittingSize on the next turn.
            let remesureIndexes = IndexSet(inserted.filter { index in
                guard index >= 0, index < new.count else { return false }
                if case .streaming = new[index] { return false }
                return true
            })
            if !remesureIndexes.isEmpty {
                remeasureRows(at: remesureIndexes)
            }
            if shouldMaintainBottom, !isUserLiveScrolling {
                scrollToBottom(animated: false, force: false, skipForcedLayout: true)
                scheduleTrailingBottomPin(delayNanoseconds: 160_000_000)
            }
            // Late text layout (long plain-text pastes) can revise intrinsic
            // height after the first pin — catch it on the next turn.
            let insertedIdentities = inserted.compactMap { index -> String? in
                guard index >= 0, index < new.count else { return nil }
                return new[index].identity
            }
            scheduleDeferredRemeasure(identities: insertedIdentities)

        case .prependHead(let inserted):
            // Pure prepend. Preserve the viewport with the canonical
            // capture-then-adjust: record document height + scroll offset BEFORE
            // the insert, then shift the offset by the inserted-height delta
            // AFTER layout resolves. Robust even while the just-inserted rows'
            // heights are still being measured (unlike anchoring on a specific
            // row's rect).
            let clip = scrollView.contentView
            let oldDocHeight = tableView.frame.height
            let savedOriginY = clip.bounds.origin.y
            rows = new
            withoutTableAnimation {
                tableView.beginUpdates()
                tableView.insertRows(at: IndexSet(integersIn: inserted), withAnimation: [])
                tableView.endUpdates()
            }
            tableView.layoutSubtreeIfNeeded()
            view.layoutSubtreeIfNeeded()
            let delta = tableView.frame.height - oldDocHeight
            isProgrammaticScrolling = true
            clip.setBoundsOrigin(NSPoint(x: clip.bounds.origin.x, y: savedOriginY + delta))
            scrollView.reflectScrolledClipView(clip)
            DispatchQueue.main.async { [weak self] in self?.isProgrammaticScrolling = false }

        case .batchDiff(let removals, let insertions):
            applyBatchDiff(old: old, new: new, removals: removals, insertions: insertions)

        case .fullReload:
            // Wholesale identity churn: a reload is cheaper than a huge batch.
            rows = new
            reloadDataPreservingPin()
            maintainBottomIfNeeded()
        }
    }

    /// The common slide: sending in a window-capped conversation drops head
    /// identities and appends the tail (load-earlier pages with a surviving
    /// "load earlier" row land here too). reloadData here tore down every
    /// realized cell — their NSTextViews lingering in the reuse pool — and
    /// remounted the viewport synchronously: the main-thread stall and blank
    /// beat on every send in a long conversation.
    private func applyBatchDiff(
        old: [ChatTimelineRow],
        new: [ChatTimelineRow],
        removals: IndexSet,
        insertions: IndexSet
    ) {
        let clip = scrollView.contentView
        let savedOriginY = clip.bounds.origin.y
        let anchor = shouldMaintainBottom
            ? nil
            : reconcileAnchor(old: old, new: new, visibleTop: scrollView.documentVisibleRect.minY)
        let anchorMinYBefore = anchor.map { tableView.rect(ofRow: $0.oldIndex).minY }

        // Soft-enter only the rows that actually appeared (not the removals).
        if !insertions.isEmpty {
            let insertedIDs = insertions.compactMap { index -> String? in
                guard index >= 0, index < new.count else { return nil }
                return new[index].identity
            }
            markAppearAnimating(identities: insertedIDs)
        }

        // Pre-seed BEFORE beginUpdates (mirror appendTail). Seeding after
        // endUpdates left the batch mid-mutation querying uncached heights
        // and painted tall empty clear bands on long-chat window slides.
        for index in insertions {
            guard index >= 0, index < new.count else { continue }
            let row = new[index]
            let key = heightKey(row.identity)
            if heightCache[key] == nil {
                heightCache[key] = estimatedHeight(for: row)
            }
        }

        // Install new list before mutation so dataSource matches the batch.
        rows = new
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            context.allowsImplicitAnimation = false
            tableView.beginUpdates()
            // Removals are OLD indexes; after `rows = new` AppKit still uses
            // the IndexSet we computed from the old list (batch contract).
            tableView.removeRows(at: removals, withAnimation: [])
            tableView.insertRows(at: insertions, withAnimation: [])
            tableView.endUpdates()
        }

        refreshLoadEarlierLabelIfNeeded(old: old, new: new)

        // Same long-paste remeasure as appendTail — batchDiff is the long-chat
        // send path (window slide + tail insert) and used to keep tall seeds.
        if !insertions.isEmpty {
            let remesureIndexes = IndexSet(insertions.filter { index in
                guard index >= 0, index < new.count else { return false }
                if case .streaming = new[index] { return false }
                return true
            })
            if !remesureIndexes.isEmpty {
                remeasureRows(at: remesureIndexes)
            }
            let insertedIdentities = insertions.compactMap { index -> String? in
                guard index >= 0, index < new.count else { return nil }
                return new[index].identity
            }
            scheduleDeferredRemeasure(identities: insertedIdentities)
        }

        if shouldMaintainBottom, !isUserLiveScrolling {
            scrollToBottom(animated: false, force: false)
            if !insertions.isEmpty {
                scheduleTrailingBottomPin(delayNanoseconds: 160_000_000)
            }
            return
        }
        guard let anchor, let anchorMinYBefore else { return }
        // Keep the anchor row pixel-stationary: it moved by `delta` in
        // document coordinates, so the origin moves by the same amount from
        // its pre-update value (robust even if AppKit adjusted the clip
        // during endUpdates).
        tableView.layoutSubtreeIfNeeded()
        view.layoutSubtreeIfNeeded()
        let delta = tableView.rect(ofRow: anchor.newIndex).minY - anchorMinYBefore
        guard abs(delta) > 0.5 else { return }
        let topLimit = -scrollView.contentInsets.top
        let maxOriginY = tableView.frame.height - clip.bounds.height + scrollView.contentInsets.bottom
        let targetY = min(max(savedOriginY + delta, topLimit), max(topLimit, maxOriginY))
        isProgrammaticScrolling = true
        clip.setBoundsOrigin(NSPoint(x: clip.bounds.origin.x, y: targetY))
        scrollView.reflectScrolledClipView(clip)
        DispatchQueue.main.async { [weak self] in self?.isProgrammaticScrolling = false }
    }

    /// The row whose screen position the user should keep through a batch
    /// mutation: the first surviving MESSAGE row that intersects or sits below
    /// the viewport top. Skips the load-earlier row deliberately — anchoring
    /// on it would pin the header and push the user's reading position down
    /// when a page of older messages lands between the two.
    private func reconcileAnchor(
        old: [ChatTimelineRow],
        new: [ChatTimelineRow],
        visibleTop: CGFloat
    ) -> (oldIndex: Int, newIndex: Int)? {
        var oldIndexByID: [String: Int] = [:]
        oldIndexByID.reserveCapacity(old.count)
        for (index, row) in old.enumerated() {
            oldIndexByID[row.identity] = index
        }
        var fallback: (oldIndex: Int, newIndex: Int)?
        for (newIndex, row) in new.enumerated() {
            guard case .message = row, let oldIndex = oldIndexByID[row.identity] else { continue }
            if fallback == nil { fallback = (oldIndex, newIndex) }
            if tableView.rect(ofRow: oldIndex).maxY > visibleTop - 0.5 {
                return (oldIndex, newIndex)
            }
        }
        return fallback
    }

    /// The load-earlier row keeps a constant identity through a slide, but its
    /// "N earlier messages" label carries `hiddenCount`. Almost always
    /// off-screen when this fires (the user is at the bottom sending), so the
    /// reload realizes nothing.
    private func refreshLoadEarlierLabelIfNeeded(old: [ChatTimelineRow], new: [ChatTimelineRow]) {
        guard case .loadEarlier(let oldHidden, _)? = old.first,
              case .loadEarlier(let newHidden, _)? = new.first,
              oldHidden != newHidden else { return }
        withoutTableAnimation {
            tableView.reloadData(forRowIndexes: IndexSet(integer: 0), columnIndexes: IndexSet(integer: 0))
            tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integer: 0))
        }
    }

    /// On-device proof of the reconcile behavior: sends in a long conversation
    /// must log `batchDiff` with a handful of mutations, never `fullReload`.
    /// `.identical` applies (pin flips, composer growth) are deliberately not
    /// logged — they fire often and mutate nothing.
    private func logReconcilePlan(_ plan: ChatTimelineReconcilePlanner.Plan, oldCount: Int, newCount: Int) {
        let name: String
        var mutations = 0
        switch plan {
        case .identical:
            return
        case .reloadInPlace(let changed):
            name = "reloadInPlace"
            mutations = changed.count
        case .appendTail(let inserted):
            name = "appendTail"
            mutations = inserted.count
        case .prependHead(let inserted):
            name = "prependHead"
            mutations = inserted.count
        case .batchDiff(let removals, let insertions):
            name = "batchDiff"
            mutations = removals.count + insertions.count
        case .fullReload:
            name = "fullReload"
        }
        ChatDiagnosticLogger.log(
            runId: "scroll-perf",
            hypothesisId: "reconcile",
            message: "reconcile_plan",
            data: [
                "plan": name,
                "mutations": String(mutations),
                "oldCount": String(oldCount),
                "newCount": String(newCount),
            ]
        )
    }

    private func availableCells() -> [(row: Int, cell: ChatTimelineHostingCell)] {
        var result: [(Int, ChatTimelineHostingCell)] = []
        tableView.enumerateAvailableRowViews { rowView, row in
            guard let cell = rowView.view(atColumn: 0) as? ChatTimelineHostingCell else { return }
            result.append((row, cell))
        }
        return result
    }

    private func configureResidentCells(
        _ targets: [(row: Int, cell: ChatTimelineHostingCell)],
        resetBaselines: Bool,
        noteChangedHeights: Bool
    ) {
        var changedIndexes = IndexSet()
        for (row, cell) in targets {
            guard row >= 0, row < rows.count else { continue }
            let rowModel = rows[row]
            let identity = rowModel.identity
            if resetBaselines {
                cell.resetHeightReportingBaseline()
            }
            cell.configure(
                identity: identity,
                content: content(for: rowModel),
                publishMeasuredHeightSynchronously: false
            )
            let measured = cell.measuredContentHeight()
            guard measured > 0, !nonRenderingIdentities.contains(identity) else { continue }
            let key = heightKey(identity)
            let previous = heightCache[key]
            if abs((previous ?? -1) - measured) > 0.5 {
                heightCache[key] = measured
                storeMeasuredHeight(identity: identity, height: measured)
                changedIndexes.insert(row)
            }
            cell.recordPublishedHeightBaseline(measured)
        }
        if noteChangedHeights, !changedIndexes.isEmpty {
            withoutTableAnimation {
                tableView.noteHeightOfRows(withIndexesChanged: changedIndexes)
            }
        }
    }

    /// Reconfigures resident cells whose identity survived a row-list
    /// mutation but whose content, editing state, or live activity chrome
    /// did not. `batchDiff` only inserts/removes — without this, an edited
    /// user bubble stays on the dismissed editor, and a finished tool turn
    /// keeps Connecting until the user switches chats.
    private func reloadSurvivingRowsIfNeeded(
        old: [ChatTimelineRow],
        new: [ChatTimelineRow],
        previousEditingUserMessageID: UUID?,
        newEditingUserMessageID: UUID?,
        previousStreamingActivityOwnerMessageID: UUID?,
        newStreamingActivityOwnerMessageID: UUID?
    ) {
        let identities = ChatTimelineSurvivingRowReloadSupport.identitiesNeedingReload(
            old: old,
            new: new,
            previousEditingUserMessageID: previousEditingUserMessageID,
            newEditingUserMessageID: newEditingUserMessageID,
            previousStreamingActivityOwnerMessageID: previousStreamingActivityOwnerMessageID,
            newStreamingActivityOwnerMessageID: newStreamingActivityOwnerMessageID
        )
        guard !identities.isEmpty else { return }

        invalidateHeightCache(for: identities)
        let targets = availableCells().filter { row, _ in
            row >= 0 && row < rows.count && identities.contains(rows[row].identity)
        }
        configureResidentCells(targets, resetBaselines: true, noteChangedHeights: true)
    }

    private func invalidateHeightCache(for identities: Set<String>) {
        for identity in identities {
            let key = heightKey(identity)
            heightCache[key] = nil
            estimateCache[key] = nil
        }
    }

    /// Re-pushes SwiftUI content into every RESIDENT cell (after a content
    /// edit or a streaming→finished swap at the same index). Resident, not
    /// just `visibleRect`: AppKit keeps an overdraw band of realized cells
    /// around the viewport, and a cell there receives no `viewFor` when it
    /// scrolls back in — a visibleRect-only reload left those cells showing
    /// pre-epoch content (and pre-epoch heights) forever.
    private func reloadVisibleContent(noteChangedHeights: Bool = true) {
        let targets = availableCells()
        configureResidentCells(targets, resetBaselines: false, noteChangedHeights: noteChangedHeights)
    }

    /// Resets every resident cell's height-report baseline alongside a
    /// height-cache wipe, so `layout()`'s equality guard cannot swallow the
    /// first report against the fresh cache (see
    /// `ChatTimelineHostingCell.resetHeightReportingBaseline`).
    private func resetResidentHeightReportingBaselines() {
        for (_, cell) in availableCells() {
            cell.resetHeightReportingBaseline()
        }
    }

    // MARK: NSTableViewDataSource

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    // MARK: NSTableViewDelegate

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row >= 0, row < rows.count else { return nil }
        let cell = (tableView.makeView(withIdentifier: ChatTimelineHostingCell.identifier, owner: self) as? ChatTimelineHostingCell)
            ?? {
                let created = ChatTimelineHostingCell()
                created.identifier = ChatTimelineHostingCell.identifier
                return created
            }()
        cell.onMeasuredHeight = { [weak self] identity, height in
            self?.cellDidMeasureHeight(identity: identity, height: height)
        }
        let identity = rows[row].identity
        cell.configure(
            identity: identity,
            content: content(for: rows[row]),
            commitHostImmediately: identity != "streaming",
            publishMeasuredHeightSynchronously: false
        )
        return cell
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        guard row >= 0, row < rows.count else { return 1 }
        let identity = rows[row].identity
        // BEFORE the cache: a turn that currently renders nothing pins to
        // ~zero even when a height was cached while it was still visible
        // (its cell now measures 0, which the report paths discard as
        // transient — the cache would never self-correct). Pure lookups
        // only in this delegate: the set is precomputed per apply, and the
        // stale-cache purge happens there too.
        if nonRenderingIdentities.contains(identity) { return 1 }
        if let cached = heightCache[heightKey(identity)] { return cached }
        return estimatedHeight(for: rows[row])
    }

    /// Rebuilds the "renders nothing" identity set — one `Presentation` per
    /// assistant row per content-relevant apply, never in `heightOfRow`.
    /// Also drops the newly invisible rows' cached heights so the delegate
    /// stays read-only.
    private func rebuildNonRenderingIdentities(for rows: [ChatTimelineRow], shared: ChatTimelineSharedInputs) {
        nonRenderingIdentities.removeAll(keepingCapacity: true)
        for row in rows {
            guard case .message(let item, _) = row, item.isAssistant else { continue }
            let renders = MessageRowPresentationSupport.Presentation(
                item: item,
                maxBubbleWidth: shared.maxBubbleWidth,
                providerType: shared.providerType,
                // Index only affects highlight eagerness, not visibility.
                renderMode: shared.effectiveRenderMode(0, item),
                editingUserMessageID: nil
            ).rendersRow
            if !renders {
                let identity = row.identity
                nonRenderingIdentities.insert(identity)
                heightCache[heightKey(identity)] = nil
            }
        }
    }

    // The table is display-only; no row should be selectable.
    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool { false }

    // MARK: Height cache (recycling-preserving)

    private func heightKey(_ identity: String) -> String {
        "\(identity)|\(Int(ceil(max(1, currentColumnWidth))))"
    }

    /// Cheap height for a row we haven't realized yet — a number, so the table
    /// can size the scroller WITHOUT instantiating the cell. The real height
    /// replaces it (via `cellDidMeasureHeight`) when the row scrolls into view.
    /// Content-aware (CJK width, code fences, headings, tables) and memoized:
    /// `heightOfRow` is called repeatedly during scroll for every unmeasured
    /// row, and the previous version re-counted `copyText` (O(n)) per call.
    private func estimatedHeight(for row: ChatTimelineRow) -> CGFloat {
        switch row {
        case .loadEarlier:
            return 56
        case .streaming:
            if model?.shared.streamingSuppressesIdlePlaceholder == true,
               !(model?.streamingMessage?.hasVisiblePresentation ?? false) {
                return 1
            }
            // Header (~22) + bubble padding + JinStreamingPlaceholder (28) +
            // vertical row padding. Overshoot paints empty clear under the
            // host and reads as a white band until first measure.
            return 96
        case .message(let item, _):
            // Assistant turns with nothing user-visible (filtered thinking /
            // empty content) collapse to zero — do not estimate from copyText
            // or the table reserves a blank white band for EmptyView.
            if nonRenderingIdentities.contains(row.identity) {
                return 1
            }
            let key = heightKey(row.identity)
            if let memoized = estimateCache[key] { return memoized }
            let hasThinking = item.renderedBlocks.contains { block in
                if case .content(_, let part) = block, case .thinking = part { return true }
                return false
            }
            let estimate = ChatTimelineHeightEstimator.estimate(
                text: item.copyText,
                columnWidth: currentColumnWidth,
                isUser: item.isUser,
                hasSearchActivities: !item.searchActivities.isEmpty,
                hasThinking: hasThinking,
                toolChromeRowCount: item.toolCalls.count + item.codeExecutionActivities.count,
                mediaHeight: GeneratedMediaMetrics.height(of: item, columnWidth: currentColumnWidth)
            )
            estimateCache[key] = estimate
            return estimate
        }
    }

    /// A realized cell reported its true natural height (async content has
    /// loaded by now). Cache it, re-note just that one row — and when the
    /// corrected row's top sits ABOVE the viewport, shift the scroll origin
    /// by the same delta so the on-screen content stays pixel-stationary
    /// (the row "grows upward"). Without this, every estimate correction
    /// while scrolling up through history visibly jumped the content.
    ///
    /// Disclosure expand/collapse streams many height samples. Those must
    /// update the row (so content below tracks) but must **not** run scroll-
    /// anchor compensation every tick — compensation + row motion is the
    /// classic "jitter" the disclosure animation was fighting.
    private func cellDidMeasureHeight(identity: String, height: CGFloat) {
        let key = heightKey(identity)
        let previous = heightCache[key]
        guard abs((previous ?? -1) - height) > 0.5 else { return }
        heightCache[key] = height
        guard let index = rows.firstIndex(where: { $0.identity == identity }) else {
            // The measurement landed while the row was absent from `rows`
            // (mid-reconcile churn, e.g. the streaming→persisted swap). The
            // cache now holds the right value but nothing would re-query
            // `heightOfRow` until the next reload — in an idle chat that's
            // never, leaving the row clipped at its stale height. Re-note it
            // once the current mutation settles; if the identity is STILL
            // absent then (multi-step reconcile), it stays parked in
            // `orphanMeasuredIdentities` for the next apply's drain.
            orphanMeasuredIdentities.insert(identity)
            DispatchQueue.main.async { [weak self] in
                guard let self,
                      let retryIndex = self.rows.firstIndex(where: { $0.identity == identity }) else { return }
                self.orphanMeasuredIdentities.remove(identity)
                self.withoutTableAnimation {
                    self.tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integer: retryIndex))
                }
                if self.shouldMaintainBottom { self.maintainBottomIfNeeded() }
            }
            return
        }

        if previous == nil {
            logEstimateError(identity: identity, key: key, measured: height)
        }
        storeMeasuredHeight(identity: identity, height: height)

        // Snapshot the CURRENT laid-out geometry — what the table actually
        // shows — before the height change lands. Deltas measured against
        // live geometry compose correctly with load-earlier's
        // capture-then-adjust and with multiple measurements per runloop.
        let clip = scrollView.contentView
        let visibleTop = scrollView.documentVisibleRect.minY
        let oldRowRect = tableView.rect(ofRow: index)
        // `rect(ofRow:)` includes the intercell spacing; `height` is bare
        // content. Subtract it or every anchor compensation is one spacing
        // off — a 16pt downward creep per corrected row while scrolling
        // through history.
        let delta = height - (oldRowRect.height - tableView.intercellSpacing.height)
        let rowTopIsAboveViewport = oldRowRect.minY < visibleTop - 0.5

        let now = ProcessInfo.processInfo.systemUptime
        let lastCommit = lastHeightCommitUptime[identity] ?? 0
        // Updates closer than ~2 frames are almost always a continuous
        // disclosure height animation — not a one-shot estimate correction.
        let isDisclosureStream = (now - lastCommit) < 0.034
        // Streaming token flushes land every ~80–120 ms (above the 2-frame
        // window). Treat last-row streaming growth as a continuous stream so
        // we don't pin-on-every-token (that was the "dialog jumps while
        // generating" feel).
        let isStreamingTailGrowth = shouldMaintainBottom
            && identity == "streaming"
            && index == rows.count - 1
        let isRapidHeightStream = isDisclosureStream || isStreamingTailGrowth
        lastHeightCommitUptime[identity] = now

        // Arm deferred pin *before* noteHeightOfRows so the document-frame
        // observer cannot re-pin mid-stream (that path was still fighting
        // the animation after we skipped maintainBottomIfNeeded here).
        let deferBottomPin = shouldMaintainBottom && isRapidHeightStream
        if deferBottomPin {
            // Streaming growth uses a shorter quiet window so follow-bottom
            // still tracks; disclosure keeps the longer collapse-matched delay.
            scheduleTrailingBottomPin(
                delayNanoseconds: isStreamingTailGrowth ? 90_000_000 : 240_000_000
            )
        }

        // Apply the new height immediately (duration 0). Smoothness comes from
        // coalesced once-per-turn reports + matching SwiftUI easeInOut, not
        // from AppKit interpolating against a thrashing target.
        withoutTableAnimation {
            tableView.noteHeightOfRows(withIndexesChanged: IndexSet(integer: index))
        }

        if shouldMaintainBottom {
            // Pinned: the bottom anchor wins; never also compensate.
            // Coalesced so multiple height flushes in one turn share one pin.
            if !deferBottomPin {
                maintainBottomIfNeeded()
            }
            return
        }

        // Isolated jumps (async image, first measure): keep anchor stable.
        // Rapid streams: the row itself is animating; compensation per tick
        // double-moves content below and is the main remaining jitter source.
        // Last row: nothing below it can move, so compensation is pure error
        // (the streaming tail growing at its bottom was yanking an unpinned
        // viewport down by the growth amount every flush).
        guard ChatTimelineScrollCoordinator.shouldCompensateScrollAnchor(
            rowIndex: index,
            rowCount: rows.count,
            rowTopIsAboveViewport: rowTopIsAboveViewport,
            isRapidHeightStream: isRapidHeightStream,
            heightDelta: delta
        ) else { return }

        var targetY = clip.bounds.origin.y + delta
        let topLimit = -scrollView.contentInsets.top
        let maxOriginY = tableView.frame.height - clip.bounds.height + scrollView.contentInsets.bottom
        // Clamp inside the legal range so compensation never pops the view
        // into the rubber-band region mid-momentum.
        targetY = min(max(targetY, topLimit), max(topLimit, maxOriginY))
        isProgrammaticScrolling = true
        clip.setBoundsOrigin(NSPoint(x: clip.bounds.origin.x, y: targetY))
        scrollView.reflectScrolledClipView(clip)
        Task { @MainActor [weak self] in
            self?.isProgrammaticScrolling = false
        }
        logAnchorCompensation(row: index, delta: delta)
    }

    /// Coalesces bottom-pin corrections that arrive during a rapid height
    /// stream (or a multi-row send insert) into a single pin after things quiet.
    private func scheduleTrailingBottomPin(delayNanoseconds: UInt64 = 240_000_000) {
        isDeferringBottomPin = true
        trailingBottomPinTask?.cancel()
        trailingBottomPinTask = Task { @MainActor [weak self] in
            // Default is slightly longer than a disclosure collapse window so
            // we pin once after the last height sample, not between frames.
            // Send inserts use a shorter delay (~140ms) — just past first measure.
            try? await Task.sleep(nanoseconds: delayNanoseconds)
            guard let self, !Task.isCancelled else { return }
            self.trailingBottomPinTask = nil
            self.isDeferringBottomPin = false
            guard self.shouldMaintainBottom else { return }
            self.maintainBottomIfNeeded()
        }
    }

    private func cancelTrailingBottomPin() {
        trailingBottomPinTask?.cancel()
        trailingBottomPinTask = nil
        isDeferringBottomPin = false
    }

    /// Marks newly inserted row identities for the soft entrance animation.
    private func markAppearAnimating(identities: [String]) {
        guard !identities.isEmpty else { return }
        appearAnimatingIdentities.formUnion(identities)
        appearClearTask?.cancel()
        appearClearTask = Task { @MainActor [weak self] in
            // Slightly past `JinMotion.messageAppearDuration` so a late
            // onAppear still sees the flag, then clear to avoid re-play.
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard let self, !Task.isCancelled else { return }
            self.appearAnimatingIdentities.removeAll(keepingCapacity: true)
            self.appearClearTask = nil
        }
    }

    private func shouldAppearAnimate(identity: String) -> Bool {
        appearAnimatingIdentities.contains(identity)
    }

    /// First-measurement estimate-error telemetry, for tuning
    /// `ChatTimelineHeightEstimator`'s constants against real content.
    private func logEstimateError(identity: String, key: String, measured: CGFloat) {
        guard let estimated = estimateCache[key] else { return }
        ChatDiagnosticLogger.log(
            runId: "scroll-perf",
            hypothesisId: "estimator",
            message: "estimate_error",
            data: [
                "identity": identity,
                "estimated": String(format: "%.0f", estimated),
                "measured": String(format: "%.0f", measured),
                "err": String(format: "%.2f", measured > 0 ? abs(estimated - measured) / measured : 0),
                "width": String(format: "%.0f", currentColumnWidth),
            ]
        )
    }

    private func logAnchorCompensation(row: Int, delta: CGFloat) {
        ChatDiagnosticLogger.log(
            runId: "scroll-perf",
            hypothesisId: "anchor-comp",
            message: "anchor_comp",
            data: [
                "row": String(row),
                "delta": String(format: "%.1f", delta),
            ]
        )
    }

    /// Write-through to the cross-conversation warm-start store.
    private func storeMeasuredHeight(identity: String, height: CGFloat) {
        guard let conversationID = lastConversationID,
              let row = rows.first(where: { $0.identity == identity }),
              case .message(let item, _) = row else { return }
        ChatTimelineRowHeightStore.shared.store(
            height,
            for: ChatTimelineRowHeightStore.Key(
                conversationID: conversationID,
                rowIdentity: identity,
                widthBucket: Int(ceil(max(1, currentColumnWidth))),
                contentSignature: ChatTimelineRowHeightStore.contentSignature(for: item.copyText),
                environmentToken: ChatTimelineRowHeightStore.environmentToken()
            )
        )
    }

    // MARK: Content building

    private func content(for row: ChatTimelineRow) -> AnyView {
        guard let model else { return AnyView(EmptyView()) }
        let shared = model.shared
        let animateAppear = shouldAppearAnimate(identity: row.identity)
        let identity = row.identity
        let onContentHeight: (CGFloat) -> Void = { [weak self] height in
            self?.hostedContentDidReportHeight(identity: identity, height: height)
        }
        switch row {
        case .loadEarlier(let hiddenCount, let pageSize):
            return AnyView(chatTimelineCenteredContent(
                LoadEarlierMessagesRow(
                    hiddenCount: hiddenCount,
                    pageSize: pageSize,
                    onLoad: { [weak self] in self?.handleLoadEarlierTapped() }
                ),
                shared: shared,
                onContentHeight: onContentHeight
            ))

        case .message(let item, let index):
            // User/assistant rows paint fully opaque immediately. Soft appear
            // was hiding just-sent user bubbles (opacity 0) and felt like lag.
            return AnyView(chatTimelineCenteredContent(
                ChatTimelineMessageContent(item: item, index: index, shared: shared),
                shared: shared,
                onContentHeight: onContentHeight
            ))

        case .streaming(let state):
            return AnyView(chatTimelineCenteredContent(
                StreamingMessageView(
                    state: state,
                    maxBubbleWidth: shared.maxBubbleWidth,
                    assistantDisplayName: shared.assistantDisplayName,
                    modelLabel: streamingModelLabel,
                    modelID: streamingModelID,
                    providerType: shared.providerType,
                    providerIconID: shared.providerIconID,
                    onContentUpdate: { [weak self] in
                        // NSHostingView sometimes keeps a stale fittingSize
                        // across ObservedObject flushes (especially the first
                        // token after Generating). Force a layout pass so the
                        // row height tracks content instead of leaving a blank
                        // band or clipping the first tokens.
                        self?.invalidateStreamingRowLayout()
                    },
                    suppressIdlePlaceholder: shared.streamingSuppressesIdlePlaceholder,
                    liveToolResults: shared.liveToolResults
                )
                // Streaming placeholder only — never user bubbles.
                .jinMessageAppear(enabled: animateAppear),
                shared: shared,
                onContentHeight: onContentHeight
            ))
        }
    }

    /// In-tree GeometryReader height reports, routed to the resident cell's
    /// coalesced flush. `identity` is captured at content-build time, so a
    /// late report from a recycled tree can't land on the wrong row.
    private func hostedContentDidReportHeight(identity: String, height: CGFloat) {
        guard let index = rows.firstIndex(where: { $0.identity == identity }),
              let cell = tableView.view(atColumn: 0, row: index, makeIfNecessary: false)
                as? ChatTimelineHostingCell,
              cell.currentIdentity == identity else { return }
        cell.reportSwiftUIContentHeight(height)
    }

    // The streaming model label/id live on the StreamingMessageView call site
    // in the old code; we thread them through `shared`-adjacent state captured
    // at apply time.
    private var streamingModelLabel: String?
    private var streamingModelID: String?

    private func handleLoadEarlierTapped() {
        guard let model, model.canLoadEarlier else { return }
        model.onLoadEarlier()
        model.setRenderLimit(model.nextRenderLimit)
    }

    func setStreamingModelInfo(label: String?, id: String?) {
        streamingModelLabel = label
        streamingModelID = id
    }

    /// Marks the realized streaming cell dirty after a content flush.
    /// Safe no-op when the streaming row is off-screen (not realized).
    ///
    /// Must not layout synchronously: `appendDeltas` / tool upserts already
    /// rebuild the hosted SwiftUI tree on this turn. A nested
    /// `layoutSubtreeIfNeeded()` here compounds the same main-thread flush and
    /// causes visible text/scroll hitches. The activity orb is compositor
    /// driven, but the rest of the hosted row still benefits from coalescing.
    private func invalidateStreamingRowLayout() {
        guard !streamingLayoutFlushScheduled else { return }
        streamingLayoutFlushScheduled = true
        DispatchQueue.main.async { [weak self] in
            self?.flushStreamingRowLayout()
        }
    }

    private func flushStreamingRowLayout() {
        streamingLayoutFlushScheduled = false
        guard let index = rows.firstIndex(where: {
            if case .streaming = $0 { return true }
            return false
        }) else { return }
        guard let cell = tableView.view(atColumn: 0, row: index, makeIfNecessary: false)
                as? ChatTimelineHostingCell else { return }
        cell.host.invalidateIntrinsicContentSize()
        cell.host.needsLayout = true
        cell.needsLayout = true
    }

    /// Remeasure only already-realized or currently-visible rows so pre-seeded
    /// estimates are replaced by true fittingSize before the user can see a
    /// tall clear band. Never `makeIfNecessary: true` for off-screen indexes —
    /// that would realize a whole insert page and break virtualization.
    private func remeasureRows(at indexes: IndexSet) {
        guard !indexes.isEmpty else { return }
        let visible = tableView.rows(in: tableView.visibleRect)
        let visibleRange: Range<Int>? = visible.length > 0
            ? visible.location..<(visible.location + visible.length)
            : nil
        for index in indexes.sorted() {
            guard index >= 0, index < rows.count else { continue }
            let identity = rows[index].identity
            let isVisible = visibleRange?.contains(index) == true
            // Prefer an already-resident cell; only force-realize when the row
            // is in the current viewport (AppKit may still defer view creation
            // past endUpdates for on-screen inserts).
            let cell: ChatTimelineHostingCell?
            if let existing = tableView.view(atColumn: 0, row: index, makeIfNecessary: false)
                    as? ChatTimelineHostingCell {
                cell = existing
            } else if isVisible {
                cell = tableView.view(atColumn: 0, row: index, makeIfNecessary: true)
                    as? ChatTimelineHostingCell
            } else {
                continue
            }
            guard let cell else { continue }
            cell.host.invalidateIntrinsicContentSize()
            cell.host.needsLayout = true
            cell.needsLayout = true
            cell.layoutSubtreeIfNeeded()
            let measured = cell.measuredContentHeight()
            guard measured > 0 else { continue }
            cell.recordPublishedHeightBaseline(measured)
            cellDidMeasureHeight(identity: identity, height: measured)
        }
    }

    /// Long plain-text pastes can revise intrinsic height one turn after the
    /// first host layout. Remeasure once more so a stale tall seed cannot
    /// stick as a clear canyon under the bubble.
    private func scheduleDeferredRemeasure(identities: [String]) {
        guard !identities.isEmpty else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            var indexes = IndexSet()
            for identity in identities {
                if let index = self.rows.firstIndex(where: { $0.identity == identity }) {
                    indexes.insert(index)
                }
            }
            guard !indexes.isEmpty else { return }
            self.view.layoutSubtreeIfNeeded()
            self.remeasureRows(at: indexes)
            if self.shouldMaintainBottom, !self.isUserLiveScrolling {
                self.maintainBottomIfNeeded()
            }
        }
    }

    @objc private func documentFrameDidChange() {
        // The table grew/shrank because rows self-sized (async content resolving,
        // streaming tokens). Keep the viewport pinned to the bottom if we're
        // following, but never fight an active user scroll — and never re-pin
        // while a disclosure height stream has deferred pinning armed.
        //
        // Route through `maintainBottomIfNeeded` so many document-frame events
        // in one runloop turn share the coalesced pin (direct scrollToBottom
        // here used to issue N bottom scrolls per height burst).
        guard shouldMaintainBottom,
              !isProgrammaticScrolling,
              !isUserLiveScrolling,
              !isDeferringBottomPin else { return }
        maintainBottomIfNeeded()
    }

    // MARK: Pin / follow-to-bottom

    private func distanceFromBottom() -> CGFloat {
        let visible = scrollView.documentVisibleRect
        let docHeight = tableView.frame.height
        return docHeight - visible.maxY
    }

    private func recomputePinned() {
        guard let model else { return }
        let pinned = distanceFromBottom() <= max(0, model.bottomTolerance)
        if pinned != isPinned {
            isPinned = pinned
            model.setPinned(pinned)
        }
    }

    @objc private func boundsDidChange() {
        tableView.syncResidentRowFramesToTableRects()
        reportMinimapPosition()
        let distance = distanceFromBottom()
        let tolerance = model.map { max(0, $0.bottomTolerance) } ?? 40
        let pinned = distance <= tolerance
        if pinned != isPinned {
            isPinned = pinned
            model?.setPinned(pinned)
        }
        // Only a USER gesture may change the follow latch. Bounds changes
        // caused by layout (rows re-measuring on open, insets changing) used
        // to be misattributed to the user and disengaged follow-to-bottom.
        guard !isProgrammaticScrolling, recentUserScrollGesture else { return }
        if distance > tolerance {
            shouldMaintainBottom = false
        } else {
            // The user scrolled back to the bottom (including via momentum,
            // which produces no live-scroll notifications) → resume follow.
            shouldMaintainBottom = true
        }
        // Behind the same gesture gate: streaming re-layouts and programmatic
        // scrolls (conversation open, chevron) have no recent wheel event and
        // must not trigger prewarm waves.
        scheduleScrollPrewarm()
    }

    // MARK: - Scroll-ahead markdown prewarm

    /// One wave per top-row change, debounced to ride out momentum. The wave
    /// itself is cheap to repeat — `NativeMarkdownCache.prewarm` skips
    /// already-cached keys without dispatching.
    private func scheduleScrollPrewarm() {
        let visible = tableView.rows(in: tableView.visibleRect)
        guard visible.length > 0 else { return }
        guard visible.location != lastScrollPrewarmTopRow else { return }
        lastScrollPrewarmTopRow = visible.location
        scrollPrewarmDebounceTask?.cancel()
        scrollPrewarmDebounceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard let self, !Task.isCancelled else { return }
            self.scrollPrewarmDebounceTask = nil
            self.performScrollPrewarm()
        }
    }

    private func performScrollPrewarm() {
        guard let model else { return }
        let visible = tableView.rows(in: tableView.visibleRect)
        guard visible.length > 0 else { return }
        let candidates = ChatTimelineScrollPrewarmPlanner.candidateRows(
            rowCount: rows.count,
            visibleRange: visible.location..<(visible.location + visible.length)
        )

        var items: [NativeMarkdownCache.PrewarmItem] = []
        for row in candidates {
            guard row < rows.count, case .message(let item, let index) = rows[row] else { continue }
            items.append(contentsOf: ChatTimelineScrollPrewarmPlanner.prewarmItems(
                for: item,
                renderMode: model.shared.effectiveRenderMode(index, item)
            ))
            if items.count >= ChatTimelineScrollPrewarmPlanner.maxItemsPerWave { break }
        }
        guard !items.isEmpty else { return }

        // The controller sits outside SwiftUI's AppStorage flow; reading the
        // preference directly matches the scroller-style precedent above.
        let defaults = UserDefaults.standard
        let appFontFamily = defaults.string(forKey: AppPreferenceKeys.appFontFamily)
            ?? JinTypography.systemFontPreferenceValue
        let codeFontFamily = defaults.string(forKey: AppPreferenceKeys.codeFontFamily)
            ?? JinTypography.systemFontPreferenceValue
        scrollPrewarmTask?.cancel()
        scrollPrewarmTask = NativeMarkdownCache.prewarm(
            items: Array(items.prefix(ChatTimelineScrollPrewarmPlanner.maxItemsPerWave)),
            appFontFamily: appFontFamily,
            codeFontFamily: codeFontFamily
        )
    }

    private func cancelScrollPrewarm() {
        scrollPrewarmDebounceTask?.cancel()
        scrollPrewarmDebounceTask = nil
        scrollPrewarmTask?.cancel()
        scrollPrewarmTask = nil
        lastScrollPrewarmTopRow = Int.min
    }

    @objc private func userWillStartLiveScroll() {
        isUserLiveScrolling = true
        if distanceFromBottom() > (model.map { max(0, $0.bottomTolerance) } ?? 40) {
            shouldMaintainBottom = false
        }
    }

    @objc private func userDidEndLiveScroll() {
        isUserLiveScrolling = false
        lastUserScrollEventAt = ProcessInfo.processInfo.systemUptime
        recomputePinned()
        if isPinned { shouldMaintainBottom = true }
        logResidentTextViewCount("scroll-end")
    }

    /// Logs the live JinMessageTextView count (the proven scroll-cost driver) so
    /// we can confirm recycling bounds it without needing the GUI. Gated by the
    /// "Enable Chat Diagnostics" pref; writes to the chat-diagnostics ndjson.
    private func logResidentTextViewCount(_ phase: String) {
        ChatDiagnosticLogger.log(
            runId: "scroll-perf",
            hypothesisId: "recycling",
            message: "resident_textviews",
            data: [
                "phase": phase,
                "liveTextViews": String(JinTextViewCensus.current),
                "rowCount": String(rows.count),
                "visibleRows": String(tableView.rows(in: tableView.visibleRect).length),
            ]
        )
    }

    private func maintainBottomIfNeeded() {
        guard shouldMaintainBottom, !isUserLiveScrolling else { return }
        // Collapse N pin requests in the same runloop turn (send: user row +
        // streaming row + height flushes + bottomInset) into ONE pin after
        // layout has settled. Immediate multi-pin was the "history pushes up
        // then snaps" send choreography.
        guard !coalescedBottomPinScheduled else { return }
        coalescedBottomPinScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.coalescedBottomPinScheduled = false
            guard self.shouldMaintainBottom, !self.isUserLiveScrolling else { return }
            self.scrollToBottom(animated: false, force: false)
        }
    }

    func scrollToBottom(animated: Bool, force: Bool, skipForcedLayout: Bool = false) {
        if force {
            // Chevron / conversation-open beats an unlanded minimap jump.
            minimapModel?.cancelPendingJump()
        } else if minimapModel?.hasPendingJump == true {
            // The user asked to go somewhere specific and the rows carrying it
            // are still arriving. Widening the render window is a wholesale row
            // change, so the pinned re-anchor would fire first and flash the
            // viewport to the newest message before the jump lands.
            return
        }
        guard force || shouldMaintainBottom else { return }
        guard !rows.isEmpty else { return }
        if !skipForcedLayout {
            tableView.layoutSubtreeIfNeeded()
            view.layoutSubtreeIfNeeded()
        }

        let clip = scrollView.contentView
        let docHeight = tableView.frame.height
        let visibleHeight = clip.bounds.height
        let maxOriginY = docHeight - visibleHeight + scrollView.contentInsets.bottom
        let targetY = max(-scrollView.contentInsets.top, maxOriginY)

        if force { shouldMaintainBottom = true }

        if animated {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.2
                clip.animator().setBoundsOrigin(NSPoint(x: clip.bounds.origin.x, y: targetY))
            }, completionHandler: { [weak self] in
                // The completion handler runs on the main thread; hop back onto
                // the main actor explicitly to satisfy strict concurrency.
                MainActor.assumeIsolated { self?.finishProgrammaticScroll() }
            })
            scrollView.reflectScrolledClipView(clip)
            tableView.syncResidentRowFramesToTableRects()
        } else {
            clip.setBoundsOrigin(NSPoint(x: clip.bounds.origin.x, y: targetY))
            scrollView.reflectScrolledClipView(clip)
            tableView.syncResidentRowFramesToTableRects()
            // Let the just-set bounds settle before re-enabling unpin detection.
            DispatchQueue.main.async { [weak self] in self?.finishProgrammaticScroll() }
        }
    }

    private func finishProgrammaticScroll() {
        isProgrammaticScrolling = false
        isPinned = true
        model?.setPinned(true)
    }

    // MARK: - Minimap (conversation navigation rail)

    private func rowIndex(forMessageID id: UUID) -> Int? {
        let identity = "msg-\(id.uuidString)"
        return rows.firstIndex { $0.identity == identity }
    }

    /// Whether `messageID` is inside the current render window. The rail uses
    /// this to decide between scrolling now and widening the window first.
    func canScroll(to messageID: UUID) -> Bool {
        rowIndex(forMessageID: messageID) != nil
    }

    /// Scrolls a specific message to the top of the viewport.
    ///
    /// Rows above the viewport are sized from `ChatTimelineHeightEstimator`
    /// estimates, so the landing point starts approximate — but every row that
    /// realizes reports its true height through `cellDidMeasureHeight`, whose
    /// anchor compensation shifts the origin by the same delta. The content the
    /// user is looking at therefore stays pixel-stationary while the estimates
    /// above resolve.
    func scrollTo(messageID: UUID, animated: Bool) {
        guard let index = rowIndex(forMessageID: messageID) else { return }
        tableView.layoutSubtreeIfNeeded()
        view.layoutSubtreeIfNeeded()

        let clip = scrollView.contentView
        let rowRect = tableView.rect(ofRow: index)
        let topLimit = -scrollView.contentInsets.top
        let maxOriginY = tableView.frame.height - clip.bounds.height + scrollView.contentInsets.bottom
        let targetY = min(max(rowRect.minY + topLimit, topLimit), max(topLimit, maxOriginY))

        // Jumping into history is an explicit "stop following the stream".
        shouldMaintainBottom = false
        isProgrammaticScrolling = true

        if animated {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.2
                clip.animator().setBoundsOrigin(NSPoint(x: clip.bounds.origin.x, y: targetY))
            }, completionHandler: { [weak self] in
                MainActor.assumeIsolated { self?.finishMinimapJump() }
            })
            scrollView.reflectScrolledClipView(clip)
            tableView.syncResidentRowFramesToTableRects()
        } else {
            clip.setBoundsOrigin(NSPoint(x: clip.bounds.origin.x, y: targetY))
            scrollView.reflectScrolledClipView(clip)
            tableView.syncResidentRowFramesToTableRects()
            DispatchQueue.main.async { [weak self] in self?.finishMinimapJump() }
        }
    }

    /// Deliberately NOT `finishProgrammaticScroll()`: that one force-sets
    /// `isPinned = true`, which would hide the scroll-to-bottom chevron while
    /// the user is parked in the middle of the conversation. Recompute instead.
    private func finishMinimapJump() {
        isProgrammaticScrolling = false
        recomputePinned()
        reportMinimapPosition()
    }

    /// Post-`apply` catch-up: completes a jump that was waiting for its row to
    /// enter the widened render window, and re-reports the active turn now that
    /// the row set changed. Async so neither ever mutates published state
    /// inside SwiftUI's update pass; skipped entirely when no rail is mounted.
    private func scheduleMinimapSync() {
        guard minimapModel != nil else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.minimapModel?.timelineDidApplyRows()
            self.reportMinimapPosition()
        }
    }

    /// Tells the rail which turn the viewport is showing. Called from
    /// `boundsDidChange`, i.e. on every scroll frame AND on every streaming
    /// re-layout, so it must stay cheap: it bails when no rail is mounted and
    /// dedupes before touching the published property.
    private func reportMinimapPosition() {
        guard minimapModel != nil else { return }
        let visible = scrollView.documentVisibleRect
        let range = tableView.rows(in: visible)
        var topMessageID: UUID?
        if range.length > 0 {
            for row in range.location..<(range.location + range.length) where row >= 0 && row < rows.count {
                if case .message(let item, _) = rows[row] {
                    topMessageID = item.id
                    break
                }
            }
        }
        guard lastReportedMinimapMessageID != topMessageID else { return }
        lastReportedMinimapMessageID = topMessageID
        // Hop off the current call stack before publishing. `apply(_:)` can
        // reach here synchronously (row mutation → `scrollToBottom` →
        // `setBoundsOrigin` → `boundsDidChange`) while SwiftUI is still inside
        // `updateNSViewController`, and publishing there trips
        // "Publishing changes from within view updates". The dedupe above runs
        // first, so this hop happens only when the active turn really changed —
        // not on every scroll frame.
        DispatchQueue.main.async { [weak self] in
            self?.minimapModel?.reportTopVisibleMessageID(topMessageID)
        }
    }

    // MARK: Warm-start heights

    /// Pre-seed the local height cache from the cross-conversation store so a
    /// revisited conversation opens with real geometry instead of estimates.
    /// Misses are harmless (estimate path); stale entries can't match — the
    /// key carries width bucket, content signature, and font token.
    private func seedHeightsFromStore() {
        guard let conversationID = lastConversationID else { return }
        let widthBucket = Int(ceil(max(1, currentColumnWidth)))
        let environmentToken = ChatTimelineRowHeightStore.environmentToken()
        for row in rows {
            guard case .message(let item, _) = row else { continue }
            // A currently-invisible turn must stay at ~zero; its stored
            // height (measured while its thinking/stage UI was visible)
            // would resurrect the phantom-gap row.
            guard !nonRenderingIdentities.contains(row.identity) else { continue }
            let key = ChatTimelineRowHeightStore.Key(
                conversationID: conversationID,
                rowIdentity: row.identity,
                widthBucket: widthBucket,
                contentSignature: ChatTimelineRowHeightStore.contentSignature(for: item.copyText),
                environmentToken: environmentToken
            )
            if let stored = ChatTimelineRowHeightStore.shared.lookup(key) {
                heightCache[heightKey(row.identity)] = stored
            }
        }
    }

}
