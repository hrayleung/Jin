import SwiftUI
import SwiftData

/// Owns the conversations List in the sidebar with its own `@Query` so
/// streaming-driven `updatedAt` writes invalidate just this subview, not
/// `ContentView` (which renders the detail pane). All filter/group work is
/// scoped here so it doesn't run when only unrelated parent state changes.
/// Searching happens elsewhere: `ConversationSearchModel` hands over finished
/// results, so this view reads neither the search text nor any message.
///
/// The batch selection lives here for the same reason: ⌘-clicking a second
/// row must not re-evaluate `ChatView`. Only the actions that mutate the
/// store (delete / star) are handed up to `ContentView`.
struct ChatsSidebarSectionView: View {
    @Query(sort: \ConversationEntity.updatedAt, order: .reverse)
    private var conversations: [ConversationEntity]
    @Query private var providers: [ProviderConfigEntity]
    /// Chats the user explicitly multi-selected. Empty means "no explicit
    /// selection", and the list then highlights whatever chat is open — the
    /// behaviour the sidebar had before batch actions existed.
    @State private var explicitSelection: Set<UUID> = []
    /// Anchor row for ⇧-click range selection while in selection mode.
    @State private var rangeAnchorID: UUID?
    /// How many chats have a row so far. Scrolling to the last one adds more.
    @State private var rowLimit = Self.rowsPerPage

    /// A `List` takes longer to change the more rows it has, seen or not: with 5,000 chats, 0.3 seconds per keystroke
    /// in the search field.
    private static let rowsPerPage = 200

    let search: ConversationSearchModel
    let selectedAssistantID: String?
    let regeneratingConversationID: UUID?
    @Binding var selection: ConversationEntity?
    @Binding var isSelectionModeActive: Bool
    let onSelectConversation: (ConversationEntity) -> Void
    let onToggleStar: (ConversationEntity) -> Void
    let onRename: (ConversationEntity) -> Void
    let onRegenerateTitle: (ConversationEntity) -> Void
    let onDelete: (ConversationEntity) -> Void
    let onDeleteAtOffsets: (IndexSet, [ConversationEntity]) -> Void
    let onDeleteConversations: ([ConversationEntity]) -> Void
    let onSetStarred: ([ConversationEntity], Bool) -> Void

    var body: some View {
        // Computed once per pass and threaded down. Reading them from inside
        // the row loop would multiply an O(conversations) scan by the number
        // of rows — SwiftUI never memoizes a View's computed properties.
        let listing = listing
        let batch = batchState(listing: listing)
        let providersByID = Dictionary(providers.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        VStack(spacing: 0) {
            List(selection: listSelectionBinding(listing: listing)) {
                chatsSection(
                    listing: listing,
                    batch: batch,
                    providersByID: providersByID,
                    searchResults: search.results
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .listStyle(.sidebar)
            .contentMargins(.vertical, 0, for: .scrollContent)
            .overlayScrollerStyle()
            .scrollContentBackground(.hidden)
            .onDeleteCommand { requestBatchDelete(batch: batch) }

            if isSelectionModeActive || batch.count > 1 {
                ChatsSidebarSelectionActionBar(
                    selectedCount: batch.count,
                    allVisibleSelected: batch.allVisibleSelected,
                    hasVisibleConversations: !listing.groups.isEmpty,
                    shouldStarSelection: batch.shouldStar,
                    onToggleSelectAll: { toggleSelectAll(listing: listing) },
                    onToggleStar: { applyBatchStar(batch: batch) },
                    onDelete: { requestBatchDelete(batch: batch) },
                    onDone: endSelection
                )
            }
        }
        // Published from here, not `ContentView`: keeping the selected set in
        // this subview is what stops a ⌘-click from re-evaluating `ChatView`.
        .focusedSceneValue(\.chatSelectionActions, ChatSelectionFocusedActions(
            selectedCount: batch.count,
            hasExplicitSelection: !explicitSelection.isEmpty,
            hasVisibleChats: !listing.groups.isEmpty,
            allVisibleSelected: batch.allVisibleSelected,
            selectAllChats: { toggleSelectAll(listing: listing) },
            deleteSelectedChats: { requestBatchDelete(batch: batch) }
        ))
        .onChange(of: isSelectionModeActive) { _, isActive in
            guard !isActive else { return }
            clearExplicitSelection()
        }
        .onChange(of: selection?.id) { _, _ in
            // Navigating elsewhere (new chat, mini player, ⌘-clicking a
            // notification) abandons a multi-selection the user built for
            // some other chat. Selection mode is explicit, so leave it alone.
            guard !isSelectionModeActive else { return }
            clearExplicitSelection()
        }
        .onChange(of: conversations.count) { _, _ in
            pruneExplicitSelection()
        }
        .onChange(of: search.results?.query) { _, _ in
            rowLimit = Self.rowsPerPage
        }
    }

    // MARK: - Filtering / grouping

    /// The chats the list is about. It can be about more of them than it has rows for.
    private struct Listing {
        typealias Group = (key: String, value: [ConversationEntity])

        /// The chats that have a row.
        var groups: [Group]
        var hasMore: Bool
        /// All of them, in the order of their rows. Selecting all means these.
        var orderedIDs: () -> [UUID]
    }

    private var listing: Listing {
        if let results = search.results {
            // However many chats match, only those that get a row need a look here.
            let shown = Set(results.chatIDs.prefix(rowLimit))
            return Listing(
                groups: ConversationGrouping.groupedConversations(conversations.filter { shown.contains($0.id) }),
                hasMore: results.chatIDs.count > rowLimit,
                orderedIDs: { results.chatIDs }
            )
        }

        let groups = ConversationGrouping.groupedConversations(filteredConversations)
        var room = rowLimit
        var shown: [Listing.Group] = []
        for group in groups where room > 0 {
            shown.append((group.key, Array(group.value.prefix(room))))
            room -= group.value.count
        }
        return Listing(
            groups: shown,
            hasMore: room < 0,
            orderedIDs: { groups.flatMap { $0.value.map(\.id) } }
        )
    }

    private var filteredConversations: [ConversationEntity] {
        conversations.filter { conversation in
            // `resolvedMessageCount` reads the denormalized scalar; testing
            // `messages.isEmpty` here faulted every conversation's message
            // rows on every body evaluation (and this recomputes throughout
            // streaming, because `updatedAt` — the @Query sort key — changes).
            guard conversation.resolvedMessageCount > 0 else { return false }
            guard let selectedAssistantID else { return true }
            return conversation.assistant?.id == selectedAssistantID
        }
    }

    // MARK: - Provider / model resolution (scoped to this view's own providers query)

    private func subtitle(for conversation: ConversationEntity, provider: ProviderConfigEntity?) -> String {
        let providerName = provider?.name ?? conversation.providerID
        return "\(providerName) \u{2022} \(modelName(for: conversation, provider: provider))"
    }

    private func modelName(for conversation: ConversationEntity, provider: ProviderConfigEntity?) -> String {
        let modelID = conversation.modelID
        guard let provider else { return modelID }

        if ProviderType(rawValue: provider.typeRaw) == .claudeManagedAgents {
            let storedControls = try? JSONDecoder().decode(GenerationControls.self, from: conversation.modelConfigData)
            return ClaudeManagedAgentResolutionSupport.resolvedConversationDisplayName(
                threadModelID: modelID,
                storedControls: storedControls,
                applyProviderDefaults: { controls in
                    provider.applyClaudeManagedDefaults(into: &controls)
                }
            )
        }

        return ProviderModelAliasResolver.resolvedModel(
            for: modelID,
            providerType: ProviderType(rawValue: provider.typeRaw),
            availableModels: provider.allModels
        )?.name ?? modelID
    }

    // MARK: - Selection bridge

    /// `nil` while selection mode is on: without a selection binding the List
    /// stops consuming clicks, so each row's own tap gesture can toggle its
    /// checkbox instead of moving a single-row highlight.
    private func listSelectionBinding(listing: Listing) -> Binding<Set<UUID>>? {
        guard !isSelectionModeActive else { return nil }
        return Binding(
            get: {
                ChatsSidebarSelectionSupport.highlightedIDs(
                    explicitSelection: explicitSelection,
                    openConversationID: selection?.id,
                    openConversationIsListed: isOpenConversationListed
                )
            },
            set: { applyListSelection($0, listing: listing) }
        )
    }

    private var isOpenConversationListed: Bool {
        guard let selection else { return false }
        return conversations.contains(where: { $0.id == selection.id })
    }

    private func applyListSelection(_ newValue: Set<UUID>, listing: Listing) {
        var newValue = newValue
        // ⌘A is a command of the table, which takes the rows it has. The chats without a row are meant as well.
        if listing.hasMore, listing.groups.allSatisfy({ $0.value.allSatisfy { newValue.contains($0.id) } }) {
            newValue.formUnion(listing.orderedIDs())
        }

        explicitSelection = newValue
        if newValue.count == 1 { rangeAnchorID = newValue.first }

        switch ChatsSidebarSelectionSupport.openAction(
            newSelection: newValue,
            openConversationID: selection?.id,
            openConversationIsListed: isOpenConversationListed
        ) {
        case .open(let id):
            guard let conversation = conversations.first(where: { $0.id == id }) else { return }
            onSelectConversation(conversation)
        case .clear:
            selection = nil
        case .keep:
            break
        }
    }

    // MARK: - Batch selection

    private struct BatchSelectionState {
        var ids: Set<UUID>
        /// Selected chats that still exist. Stale IDs (deleted rows) are
        /// dropped, so the action bar can never offer to delete a ghost.
        var count: Int
        var shouldStar: Bool
        var allVisibleSelected: Bool
    }

    /// What a batch action applies to. With no explicit selection that's the
    /// open chat, so ⌫ and the context menu keep working on a single row.
    private var actionableIDs: Set<UUID> {
        guard explicitSelection.isEmpty else { return explicitSelection }
        guard !isSelectionModeActive, let selection else { return [] }
        return [selection.id]
    }

    private func batchState(listing: Listing) -> BatchSelectionState {
        let ids = actionableIDs
        guard !ids.isEmpty else {
            return BatchSelectionState(ids: [], count: 0, shouldStar: true, allVisibleSelected: false)
        }

        var starredFlags: [Bool] = []
        starredFlags.reserveCapacity(ids.count)
        for conversation in conversations where ids.contains(conversation.id) {
            starredFlags.append(conversation.isStarred == true)
        }

        return BatchSelectionState(
            ids: ids,
            count: starredFlags.count,
            shouldStar: ChatsSidebarSelectionSupport.shouldStarSelection(starredFlags: starredFlags),
            allVisibleSelected: ChatsSidebarSelectionSupport.allVisibleSelected(ids, visibleIDs: listing.orderedIDs())
        )
    }

    private func batchTargets(_ batch: BatchSelectionState) -> [ConversationEntity] {
        ChatsSidebarSelectionSupport.orderedSelection(from: conversations, matching: batch.ids, id: \.id)
    }

    private func requestBatchDelete(batch: BatchSelectionState) {
        let targets = batchTargets(batch)
        guard !targets.isEmpty else { return }
        onDeleteConversations(targets)
    }

    private func applyBatchStar(batch: BatchSelectionState) {
        let targets = batchTargets(batch)
        guard !targets.isEmpty else { return }
        onSetStarred(targets, batch.shouldStar)
    }

    private func toggleSelectAll(listing: Listing) {
        explicitSelection = ChatsSidebarSelectionSupport.selectAllToggled(
            explicitSelection,
            visibleIDs: listing.orderedIDs()
        )
        rangeAnchorID = nil
    }

    private func toggleSelection(of conversation: ConversationEntity, extendingRange: Bool) {
        let id = conversation.id

        if extendingRange,
           let range = ChatsSidebarSelectionSupport.rangeSelection(
               from: rangeAnchorID,
               to: id,
               in: listing.orderedIDs()
           ) {
            explicitSelection.formUnion(range)
            rangeAnchorID = id
            return
        }

        explicitSelection = ChatsSidebarSelectionSupport.toggled(explicitSelection, id: id)
        rangeAnchorID = explicitSelection.contains(id) ? id : nil
    }

    private func beginSelection(with conversation: ConversationEntity) {
        explicitSelection = [conversation.id]
        rangeAnchorID = conversation.id
        isSelectionModeActive = true
    }

    private func endSelection() {
        clearExplicitSelection()
        if isSelectionModeActive { isSelectionModeActive = false }
    }

    private func clearExplicitSelection() {
        guard !explicitSelection.isEmpty || rangeAnchorID != nil else { return }
        explicitSelection = []
        rangeAnchorID = nil
    }

    private func pruneExplicitSelection() {
        guard !explicitSelection.isEmpty else { return }
        let live = Set(conversations.map(\.id))
        let pruned = explicitSelection.intersection(live)
        guard pruned != explicitSelection else { return }
        explicitSelection = pruned
        if let rangeAnchorID, !pruned.contains(rangeAnchorID) { self.rangeAnchorID = nil }
    }

    private func selectionActions(for conversation: ConversationEntity, batch: BatchSelectionState) -> SidebarConversationSelectionActions {
        SidebarConversationSelectionActions(
            toggle: { extendingRange in
                toggleSelection(of: conversation, extendingRange: extendingRange)
            },
            beginSelection: { beginSelection(with: conversation) },
            batchStar: { applyBatchStar(batch: batch) },
            batchDelete: { requestBatchDelete(batch: batch) },
            // Deselect only — leaving selection mode is the action bar's ✕.
            clearSelection: clearExplicitSelection
        )
    }

    // MARK: - Rows

    private func periodHeader(_ period: String) -> some View {
        Text(period)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, JinSpacing.medium)
            .padding(.bottom, JinSpacing.xSmall + 1)
            .accessibilityAddTraits(.isHeader)
            .listRowInsets(EdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .selectionDisabled()
    }

    @ViewBuilder
    private func chatsSection(
        listing: Listing,
        batch: BatchSelectionState,
        providersByID: [String: ProviderConfigEntity],
        searchResults: ConversationSearchResults?
    ) -> some View {
        if !listing.groups.isEmpty {
            ForEach(listing.groups, id: \.key) { period, convs in
                // A `Section` header is an AppKit group row. It paints an
                // opaque control background, which on the system sidebar
                // material reads as a white bar ("Today") that the rows
                // below — clear, so the material shows through — do not.
                periodHeader(period)
                ForEach(convs) { conversation in
                    let provider = providersByID[conversation.providerID]
                    SidebarConversationItem(
                        conversation: conversation,
                        subtitle: subtitle(for: conversation, provider: provider),
                        providerIconID: provider?.resolvedProviderIconID,
                        searchSnippet: searchResults?.snippets[conversation.id],
                        isRegeneratingTitle: regeneratingConversationID == conversation.id,
                        selection: SidebarConversationSelectionState(
                            isSelectionModeActive: isSelectionModeActive,
                            isSelected: batch.ids.contains(conversation.id),
                            batchCount: batch.count,
                            shouldStarBatch: batch.shouldStar
                        ),
                        selectionActions: selectionActions(for: conversation, batch: batch),
                        onToggleStar: { onToggleStar(conversation) },
                        onRename: { onRename(conversation) },
                        onRegenerateTitle: { onRegenerateTitle(conversation) },
                        onDelete: { onDelete(conversation) }
                    )
                    .listRowInsets(EdgeInsets(top: 4, leading: 14, bottom: 4, trailing: 14))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }
                .onDelete { indexSet in
                    onDeleteAtOffsets(indexSet, convs)
                }
            }
            if listing.hasMore {
                Color.clear
                    .frame(height: 1)
                    .id(rowLimit)
                    .onAppear { rowLimit += Self.rowsPerPage }
                    .accessibilityHidden(true)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .selectionDisabled()
            }
        } else if searchResults != nil {
            sidebarEmptyState(
                title: "No matching chats",
                detail: "Try another name or phrase."
            )
        } else {
            sidebarEmptyState(
                title: "No conversations yet",
                detail: "Your chats will appear here."
            )
        }
    }

    private func sidebarEmptyState(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.callout.weight(.medium))
                .foregroundStyle(.secondary)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 16)
        .listRowInsets(EdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .selectionDisabled()
    }
}
