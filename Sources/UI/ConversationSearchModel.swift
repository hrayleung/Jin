import AppKit
import Combine
import CoreData
import Observation
import SwiftData

/// The chat search of one window: what is typed, and what it finds.
///
/// Kept out of `ContentView`'s own state for the reason `ComposerTextStore` is: a keystroke must not re-create the open
/// chat. Only the search field reads `text`, and only the chat list reads `results`.
@Observable
@MainActor
final class ConversationSearchModel {
    var text = "" {
        didSet {
            if text != oldValue { search() }
        }
    }

    /// What the last finished search found, or nil when nothing is searched for. It stays while the next one runs, so
    /// the list changes once per search and never blinks. Every save searches again, but results that come out equal
    /// don't count as a change and redraw nothing.
    private(set) var results: ConversationSearchResults?

    @ObservationIgnored private var container: ModelContainer?
    @ObservationIgnored private var index: ConversationSearchIndex?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var saves: AnyCancellable?

    /// - Parameter index: The one that all windows share, unless a test brings its own.
    func attach(to container: ModelContainer, index: ConversationSearchIndex? = nil) {
        guard self.container !== container else { return }
        self.container = container
        self.index = index ?? container.configurations.first.map { ConversationSearchIndex.shared(for: $0.url) }
        // Both, in case a macOS version posts only one. A save that is announced twice costs a search that finds
        // nothing new.
        saves = NotificationCenter.default.publisher(for: ModelContext.didSave)
            .merge(with: NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                MainActor.assumeIsolated { self?.search() }
            }
    }

    /// Builds the index ahead of the first keystroke.
    func prepare() {
        guard let index else { return }
        Task(priority: .utility) {
            // A store that can't be read is the next search's to report.
            while (try? await index.update()) == false {}
        }
    }

    private func search() {
        task?.cancel()
        let query = ContentViewConversationListSupport.normalizedSearchQuery(text)
        guard !query.isEmpty else {
            task = nil
            results = nil
            return
        }
        task = Task { await run(ConversationSearchQuery(query)) }
    }

    private func run(_ query: ConversationSearchQuery) async {
        guard let index else {
            results = nameMatches(for: query)
            return
        }
        do {
            var hasShownResults = false
            while true {
                let found = try await index.search(for: query)
                // A key pressed in the meantime goes first. Drawing the list would hold it up, and with it every key
                // after it while one is held down. If it changes the text, this search is over.
                while isKeyWaiting { try await Task.sleep(for: .milliseconds(1)) }
                try Task.checkCancellation()
                if found.isComplete {
                    results = found
                    return
                }
                // While the index is being built, show the first matches and then only the full list: redrawing it for
                // every slice would keep the app busy. And "no matching chats" has to wait until that is certain.
                if !hasShownResults, !found.chatIDs.isEmpty {
                    results = found
                    hasShownResults = true
                }
            }
        } catch is CancellationError {
            return
        } catch {
            NSLog("Jin search warning: searching names only. %@", error.localizedDescription)
            results = nameMatches(for: query)
        }
    }

    /// Whether a key was pressed that the app hasn't got to yet.
    private var isKeyWaiting: Bool {
        NSApp?.nextEvent(matching: .keyDown, until: nil, inMode: .eventTracking, dequeue: false) != nil
    }

    /// All that can be searched when the store file can't be read: what the sidebar already has in memory.
    private func nameMatches(for query: ConversationSearchQuery) -> ConversationSearchResults {
        let context = container?.mainContext
        let chats = (try? context?.fetch(FetchDescriptor<ConversationEntity>())) ?? []
        let providers = (try? context?.fetch(FetchDescriptor<ProviderConfigEntity>())) ?? []
        let providerNames = Dictionary(providers.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let matching = chats.filter { chat in
            [chat.title, chat.modelID, providerNames[chat.providerID] ?? chat.providerID]
                .contains { query.matches(lowercasedName: $0.lowercased()) }
        }
        return ConversationSearchResults(
            query: query.text,
            chatIDs: ConversationActivitySupport.sortedByActivityDescending(matching).map(\.id),
            snippets: [:],
            isComplete: true
        )
    }
}
