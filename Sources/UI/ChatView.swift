import Collections
import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers
import Combine

struct ChatView: View {
    static let initialMessageRenderLimit = 24
    static let messageRenderPageSize = 40
    static let eagerCodeHighlightTailCount = 6
    // Each block costs an NSTextView allocation, so even ~10 messages can
    // balloon to a hundred-ish live text views if we materialise the whole
    // stack up front. Always-lazy is the right default; a small eager
    // threshold avoids scroll-anchor jank for very short conversations.
    static let nonLazyMessageStackThreshold = 4
    static let pinnedBottomRefreshDelays: [TimeInterval] = [0, 0.04, 0.14]
    static let smartLongChatCollapseThreshold = 48
    static let smartLongChatExpandedTailCount = 8
    static let contextUsageRefreshDelay = Duration.milliseconds(180)

    enum PrepareToSendCancellationReason {
        case userCancelled
        case conversationSwitch
    }

    struct PendingManagedAgentInteraction: Identifiable {
        let request: ManagedAgentInteractionRequest

        var id: UUID { request.id }
    }

    var activeManagedAgentInteractionBinding: Binding<PendingManagedAgentInteraction?> {
        Binding(
            get: { pendingManagedAgentInteractions.first },
            set: { newValue in
                guard newValue == nil, !pendingManagedAgentInteractions.isEmpty else { return }
                _ = pendingManagedAgentInteractions.popFirst()
            }
        )
    }

    // MARK: - Environment & Injected Dependencies

    @Environment(\.modelContext) var modelContext
    @Environment(\.accessibilityReduceMotion) var accessibilityReduceMotion
    @EnvironmentObject var streamingStore: ConversationStreamingStore
    @EnvironmentObject var extensionCredentialStore: ChatExtensionCredentialStore
    @EnvironmentObject var responseCompletionNotifier: ResponseCompletionNotifier
    @EnvironmentObject var shortcutsStore: AppShortcutsStore
    @Bindable var conversationEntity: ConversationEntity
    let onRequestDeleteConversation: () -> Void
    @Binding var isAssistantInspectorPresented: Bool
    var onPersistConversationIfNeeded: () -> Void = {}
    var onNewChat: (() -> Void)? = nil
    var titlebarLeadingInset: CGFloat = 0
    var mainWindowIsFullScreen = false

    init(
        conversationEntity: ConversationEntity,
        onRequestDeleteConversation: @escaping () -> Void,
        isAssistantInspectorPresented: Binding<Bool>,
        onPersistConversationIfNeeded: @escaping () -> Void = {},
        onNewChat: (() -> Void)? = nil,
        titlebarLeadingInset: CGFloat = 0,
        mainWindowIsFullScreen: Bool = false
    ) {
        self.conversationEntity = conversationEntity
        self.onRequestDeleteConversation = onRequestDeleteConversation
        _isAssistantInspectorPresented = isAssistantInspectorPresented
        self.onPersistConversationIfNeeded = onPersistConversationIfNeeded
        self.onNewChat = onNewChat
        self.titlebarLeadingInset = titlebarLeadingInset
        self.mainWindowIsFullScreen = mainWindowIsFullScreen
        // Seed from the conversation blob so the first composer frame already
        // has inherited web-search / MCP / reasoning active states. Appear
        // still normalizes; this only closes the empty-default flash.
        let initialControls = Self.initialControls(from: conversationEntity.modelConfigData)
        _composerControlsStore = State(initialValue: ComposerControlsStore(controls: initialControls))
        _googleMapsLocationBiasSnapshot = State(
            initialValue: ChatGenerationControlsPersistenceSupport.googleMapsLocationBias(
                from: initialControls
            )
        )
    }

    static func initialControls(from data: Data) -> GenerationControls {
        (try? JSONDecoder().decode(GenerationControls.self, from: data)) ?? GenerationControls()
    }
    @Query var providers: [ProviderConfigEntity]
    @Query var mcpServers: [MCPServerConfigEntity]

    @AppStorage(AppPreferenceKeys.sendWithCommandEnter) var sendWithCommandEnter = false
    @AppStorage(AppPreferenceKeys.sttAddRecordingAsFile) var sttAddRecordingAsFile = false

    // MARK: - State Properties

    // Composer generation controls live in an @Observable store so thinking /
    // search / MCP writes do not invalidate ChatView's body. Read
    // `composerControlsStore.controls` only from action handlers (or via the
    // `controls` accessor); body-context reads must go through
    // ChatComposerControlsAccess so the dependency stays on the chrome.
    // swiftlint:disable:next private_swiftui_state
    @State var composerControlsStore = ComposerControlsStore()
    // Composer text lives in an @Observable store so per-keystroke writes do
    // not invalidate ChatView's body. Read `composerTextStore.text` only from
    // action handlers (or via the `messageText` accessor); body-context reads
    // must go through ChatComposerBindingHost / ChatComposerTextChangeObserver
    // so the dependency is scoped to those small wrapper views.
    // swiftlint:disable:next private_swiftui_state
    @State var composerTextStore = ComposerTextStore()
    @State var remoteVideoInputURLText = ""
    @State var draftAttachments: [DraftAttachment] = []
    // swiftlint:disable:next private_swiftui_state
    @State var draftQuotes: [DraftQuote] = []
    @State var currentContextUsageEstimate: ChatContextUsageEstimate?
    @State var contextUsageRefreshTask: Task<Void, Never>?
    @State var contextUsageRefreshGeneration: UInt = 0
    // swiftlint:disable:next private_swiftui_state
    @State var draftContextUsageRefreshTask: Task<Void, Never>?
    @State var isFileImporterPresented = false
    @State var isComposerDropTargeted = false
    @State var isFullPageDropTargeted = false
    @State var dropAttachmentImportInFlightCount = 0
    @State var dropForwarderRef = DropForwarderRef()
    @State var isComposerFocused = false
    @State var editingUserMessageID: UUID?
    /// Isolated like `composerTextStore` so typing in the in-bubble editor
    /// does not re-evaluate ChatView / rebuild the timeline every keystroke.
    // swiftlint:disable:next private_swiftui_state
    @State var editingUserMessageTextStore = ComposerTextStore()
    @State var isEditingUserMessageFocused = false
    @State var composerHeight: CGFloat = 0
    @State var composerTextContentHeight: CGFloat = 36
    @State var isModelPickerPresented = false
    @State var messageRenderLimit: Int = Self.initialMessageRenderLimit
    @State var pendingRestoreScrollMessageID: UUID?
    @State var isPinnedToBottom = true
    @State var pinnedBottomRefreshGeneration = 0
    @State var isExpandedComposerPresented = false
    @State var isComposerHidden = false
    // swiftlint:disable:next private_swiftui_state
    @State var expandedCollapsedMessageIDs: Set<UUID> = []

    // Cache expensive derived data so typing/streaming doesn't repeatedly sort/decode the entire history.
    // `@State` (paired with `@Observable` on the controller) gives SwiftUI
    // per-property read tracking, so views observe only the keys they read.
    // swiftlint:disable:next private_swiftui_state
    @State var renderCache = ChatRenderCacheController()
    @State var isArtifactPaneVisible = false
    @State var artifactPaneWidth: CGFloat = 500
    @State var selectedArtifactID: String?
    @State var selectedArtifactVersion: Int?
    @ObservedObject var favoriteModelsStore = FavoriteModelsStore.shared

    @State var presentedActionError: ChatActionErrorPresentation?
    @State var showingThinkingBudgetSheet = false
    @State var thinkingBudgetDraft = ""
    @State var maxTokensDraft = ""
    // swiftlint:disable:next private_swiftui_state
    @State var anthropicThinkingDisplayDraft: AnthropicThinkingDisplay = .summarized
    @State var showingCodeExecutionSheet = false
    @State var codeExecutionDraft = CodeExecutionControls()
    @State var codeExecutionDraftError: String?
    @State var codeExecutionOpenAIUseExistingContainer = false
    @State var codeExecutionOpenAIFileIDsDraft = ""
    @State var showingClaudeManagedAgentSessionSettingsSheet = false
    @State var claudeManagedAgentIDDraft = ""
    @State var claudeManagedEnvironmentIDDraft = ""
    @State var claudeManagedAgentDisplayNameDraft = ""
    @State var claudeManagedEnvironmentDisplayNameDraft = ""
    @State var claudeManagedAgentSettingsDraftError: String?
    @State var claudeManagedAvailableAgents: [ClaudeManagedAgentDescriptor] = []
    @State var claudeManagedAvailableEnvironments: [ClaudeManagedEnvironmentDescriptor] = []
    @State var isRefreshingClaudeManagedSessionResources = false
    @State var claudeManagedProviderDefaultAgentID = ""
    @State var claudeManagedProviderDefaultEnvironmentID = ""
    @State var claudeManagedProviderDefaultAgentDisplayName = ""
    @State var claudeManagedProviderDefaultEnvironmentDisplayName = ""
    @State var pendingManagedAgentInteractions: Deque<PendingManagedAgentInteraction> = []

    enum SlashCommandTarget { case composer, editMessage }
    @State var isSlashMCPPopoverVisible = false
    @State var slashMCPFilterText = ""
    @State var slashMCPHighlightedIndex = 0
    @State var slashCommandTarget: SlashCommandTarget = .composer
    @State var perMessageMCPServerIDs: Set<String> = []

    @State var showingContextCacheSheet = false
    @State var showingAnthropicWebSearchSheet = false
    @State var anthropicWebSearchDomainMode: AnthropicDomainFilterMode = .none
    @State var anthropicWebSearchAllowedDomainsDraft = ""
    @State var anthropicWebSearchBlockedDomainsDraft = ""
    @State var anthropicWebSearchLocationDraft = WebSearchUserLocation()
    @State var anthropicWebSearchDraftError: String?
    @State var contextCacheDraft = ContextCacheControls(mode: .implicit)
    @State var contextCacheTTLPreset = ContextCacheTTLPreset.providerDefault
    @State var contextCacheCustomTTLDraft = ""
    @State var contextCacheMinTokensDraft = ""
    @State var contextCacheDraftError: String?
    @State var contextCacheAdvancedExpanded = false

    @State var showingGoogleMapsSheet = false
    @State var googleMapsDraft = GoogleMapsControls()
    @State var googleMapsLatitudeDraft = ""
    @State var googleMapsLongitudeDraft = ""
    @State var googleMapsLanguageCodeDraft = ""
    @State var googleMapsDraftError: String?

    @State var showingImageGenerationSheet = false
    @State var showingOMPPassMediaOptionsSheet = false
    // Accessed from ChatView extensions in separate files.
    // swiftlint:disable private_swiftui_state
    @State var showingOpenAIImageAnimationSheet = false
    @State var openAIImageCustomSizeTargetFormat: OpenAIImageOutputFormat?
    @State var showingOpenAIImageCustomSizeSheet = false
    @State var openAIImageCustomSizeTargetModelID = ""
    // swiftlint:enable private_swiftui_state
    @State var imageGenerationDraft = ImageGenerationControls()
    @State var imageGenerationSeedDraft = ""
    @State var imageGenerationCompressionQualityDraft = ""
    @State var imageGenerationDraftError: String?
    @State var isPreparingToSend = false
    @State var prepareToSendStatus: String?
    @State var prepareToSendTask: Task<Void, Never>?
    @State var prepareToSendCancellationReason: PrepareToSendCancellationReason?
    // swiftlint:disable:next private_swiftui_state
    @State var pendingPersistenceSaveTask: Task<Void, Never>?
    // swiftlint:disable:next private_swiftui_state
    @State var pendingGenerationControlsPersistTask: Task<Void, Never>?
    // Cached so ChatView.body can set the maps environment without reading
    // `controls` (which would invalidate the timeline on every thinking click).
    @State var googleMapsLocationBiasSnapshot: GoogleMapsLocationBias?
    // swiftlint:disable:next private_swiftui_state
    @State var defersObservedMessageCacheRebuild = false
    @EnvironmentObject var ttsPlaybackManager: TextToSpeechPlaybackManager
    @StateObject var speechToTextManager = SpeechToTextManager()

    let conversationTitleGenerator = ConversationTitleGenerator()

    // MARK: - Bridging Computed Properties

    var isStreaming: Bool {
        streamingStore.isStreaming(conversationID: conversationEntity.id)
    }

    var isBusy: Bool {
        isStreaming || isPreparingToSend
    }

    var isImportingDropAttachments: Bool {
        dropAttachmentImportInFlightCount > 0
    }

    var streamingMessage: StreamingMessageState? {
        streamingStore.streamingState(conversationID: conversationEntity.id)
    }

    var streamingModelLabel: String? {
        streamingStore.streamingModelLabel(conversationID: conversationEntity.id)
    }

    var streamingModelID: String? {
        streamingStore.streamingModelID(conversationID: conversationEntity.id)
    }

    /// Provider ID of the chat's model, or "" if not set.
    var activeProviderID: String {
        conversationEntity.providerID
    }

    /// Model ID of the chat's model, or "" if not set.
    var activeModelID: String {
        conversationEntity.modelID
    }

    /// Encoded `GenerationControls` of the chat's model.
    var activeModelConfigData: Data {
        conversationEntity.modelConfigData
    }

    var currentProvider: ProviderConfigEntity? {
        providers.first(where: { $0.id == activeProviderID })
    }

    var currentProviderIconID: String? {
        currentProvider?.resolvedProviderIconID
    }

    var availableModels: [ModelInfo] {
        currentProvider?.enabledModels ?? []
    }

    func providerIconID(for providerID: String) -> String? {
        providers.first(where: { $0.id == providerID })?.resolvedProviderIconID
    }

    var currentModelName: String {
        if providerType == .claudeManagedAgents {
            return resolvedClaudeManagedAgentDisplayName(
                for: activeProviderID,
                modelID: activeModelID,
                controls: controls
            )
        }
        let providerEntity = currentProvider
        return resolvedModelInfo(
            for: activeModelID,
            providerEntity: providerEntity,
            providerType: providerType
        )?.name ?? activeModelID
    }

    func modelName(id modelID: String, providerID: String) -> String {
        if providerType(forProviderID: providerID) == .claudeManagedAgents {
            return resolvedClaudeManagedAgentDisplayName(
                for: providerID,
                modelID: modelID,
                controls: controls
            )
        }
        let providerEntity = providers.first(where: { $0.id == providerID })
        let pType = providerEntity.flatMap { ProviderType(rawValue: $0.typeRaw) }
        return resolvedModelInfo(
            for: modelID,
            providerEntity: providerEntity,
            providerType: pType
        )?.name ?? modelID
    }

    func isFullySupportedModel(modelID: String) -> Bool {
        guard let providerType else { return false }
        return JinModelSupport.isFullySupported(providerType: providerType, modelID: modelID)
    }

    var googleMapsLocationBiasValue: GoogleMapsLocationBias? {
        googleMapsLocationBiasSnapshot
    }

    // MARK: - Body

    var body: some View {
        chatPresentations(chatLifecycle(chatRootContent))
    }

    var chatRootContent: some View {
        VStack(spacing: 0) {
            // detailHeaderBar removed — model picker + star/sliders/trash
            // moved into the window titlebar via .toolbar below so the
            // previously empty "Jin" titlebar row isn't wasted.
            conversationStage
        }
        .environment(\.dropForwarderRef, dropForwarderRef)
        .onDrop(of: [.fileURL, .url, .text, .image, .data, .item], isTargeted: $isFullPageDropTargeted) { providers in
            handleDrop(providers)
        }
        .overlay {
            fullPageDropOverlay
        }
        .toolbar {
            chatToolbarItems
        }
        // After `.toolbar { }`. A later toolbar pass is where Tahoe
        // re-injects `.sidebarToggle` once the sidebar column is gone.
        .toolbar(removing: .sidebarToggle)
    }

    @ToolbarContentBuilder
    var chatToolbarItems: some ToolbarContent {
        // One trailing group keeps model selection and chat actions anchored
        // to the right edge, including when the sidebar is hidden.
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                isModelPickerPresented = true
            } label: {
                HStack(spacing: 6) {
                    ProviderIconView(iconID: currentProviderIconID, size: 14)
                        .frame(width: 16, height: 16)
                    Text(currentModelName)
                        .font(.callout)
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: 240)
            }
            .jinLabeledToolbarButton()
            .help(shortcutsStore.helpText("Choose model", for: .openModelPicker))
            .accessibilityLabel("Choose model: \(currentModelName)")
            .shortcutHint(.openModelPicker, placement: .overlayBottom)
            .popover(isPresented: $isModelPickerPresented, arrowEdge: .bottom) {
                modelPickerPopoverContent(includeManagedAgentSelection: true) { providerID, modelID in
                    setProviderAndModel(providerID: providerID, modelID: modelID)
                    isModelPickerPresented = false
                }
            }
            let isStarred = conversationEntity.isStarred == true
            Button {
                conversationEntity.isStarred = !isStarred
                try? modelContext.save()
            } label: {
                Image(systemName: isStarred ? "star.fill" : "star")
                    .foregroundStyle(isStarred ? Color.orange : Color.primary)
            }
            .jinSystemToolbarButton()
            .help(shortcutsStore.helpText(isStarred ? "Unstar chat" : "Star chat", for: .toggleStarChat))
            .shortcutHint(.toggleStarChat, placement: .overlayBottom)

            Button {
                isAssistantInspectorPresented = true
            } label: {
                Image(systemName: "slider.horizontal.3")
            }
            .jinSystemToolbarButton()
            .help(shortcutsStore.helpText("Assistant Settings", for: .openAssistantSettings))
            .shortcutHint(.openAssistantSettings, placement: .overlayBottom)

            Button(role: .destructive, action: onRequestDeleteConversation) {
                Image(systemName: "trash")
            }
            .jinSystemToolbarButton()
            .help(shortcutsStore.helpText("Delete chat", for: .deleteChat))
            .shortcutHint(.deleteChat, placement: .overlayBottom)
        }
    }
}
