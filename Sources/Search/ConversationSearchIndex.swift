import Foundation

struct ConversationSearchResults: Equatable, Sendable {
    let query: String
    /// In the order of the sidebar: starred chats first, then by last activity.
    let chatIDs: [UUID]
    /// Where a message matches, for chats that don't already match by title.
    let snippets: [UUID: ConversationSearchSnippet]
    /// False while the index is still being built.
    let isComplete: Bool
}

/// The text of every chat, in memory, so that a search never has to read or decode messages.
///
/// Nothing is saved. A search index on disk would be a second copy of the chats that outlives their deletion, and
/// building this one takes a fraction of a second.
actor ConversationSearchIndex {
    private struct Chat {
        let key: Int64
        let version: Int64
        let id: UUID
        let lowercasedTitle: String
        let lowercasedModelID: String
        let lowercasedProviderName: String
    }

    private let storeURL: URL
    private let slice: Duration
    private var store: ConversationSearchStore?
    /// The state of the store that `chats` describes.
    private var listedDataVersion: Int64?
    /// Whether `texts` has caught up with `chats`.
    private var isComplete = false
    private var chats: [Chat] = []
    private var texts: [Int64: (version: Int64, messages: ConversationSearchText)] = [:]
    private var scratch = [UInt8](repeating: 0, count: 64 * 1024)

    /// - Parameter slice: How long catching up with the store may take at a time. Searches get their turn in between.
    init(storeURL: URL, slice: Duration = .milliseconds(80)) {
        self.storeURL = storeURL
        self.slice = slice
    }

    // MARK: - Shared instances

    @MainActor private static let indexes = NSMapTable<NSURL, ConversationSearchIndex>.strongToWeakObjects()

    /// The one index of a store, shared by all windows and gone with the last of them.
    @MainActor static func shared(for storeURL: URL) -> ConversationSearchIndex {
        if let index = indexes.object(forKey: storeURL as NSURL) { return index }
        let index = ConversationSearchIndex(storeURL: storeURL)
        indexes.setObject(index, forKey: storeURL as NSURL)
        return index
    }

    /// Frees the text of every index. The next search reads it back in.
    @MainActor static func releaseMemory() {
        for case let index as ConversationSearchIndex in indexes.objectEnumerator()?.allObjects ?? [] {
            Task { await index.releaseMemory() }
        }
    }

    func releaseMemory() {
        listedDataVersion = nil
        isComplete = false
        chats = []
        texts = [:]
    }

    // MARK: - Indexing

    /// Catches up with the store, in the order of the sidebar. Stops when the time for one slice is up, but never
    /// before reading one chat.
    /// - Returns: Whether everything is indexed. If not, call again.
    func update() throws -> Bool {
        let store = try store ?? ConversationSearchStore(url: storeURL)
        self.store = store
        return try store.withSnapshot {
            let dataVersion = try store.dataVersion()
            if dataVersion != listedDataVersion {
                isComplete = false
                try list(from: store)
                listedDataVersion = dataVersion
            }
            guard !isComplete else { return true }

            let deadline = ContinuousClock.now + slice
            let outdated = chats.filter { texts[$0.key]?.version != $0.version }
            let contents = store.messageContents()
            for (position, chat) in outdated.enumerated() {
                var messages = ConversationSearchText()
                for key in try store.messageKeys(ofChat: chat.key) {
                    try contents.withBlob(ofRow: key) { messages.append(storedContent: $0, scratch: &scratch) }
                }
                messages.trim()
                texts[chat.key] = (chat.version, messages)
                if position < outdated.count - 1, ContinuousClock.now >= deadline { return false }
            }
            isComplete = true
            return true
        }
    }

    private func list(from store: ConversationSearchStore) throws {
        let providerNames = try store.providerNames()
        chats = try store.chats().map { chat in
            Chat(
                key: chat.key,
                version: chat.version,
                id: chat.id,
                lowercasedTitle: chat.title.lowercased(),
                lowercasedModelID: chat.modelID.lowercased(),
                lowercasedProviderName: (providerNames[chat.providerID] ?? chat.providerID).lowercased()
            )
        }
        let listed = Set(chats.map(\.key))
        texts = texts.filter { listed.contains($0.key) }
    }

    // MARK: - Searching

    /// Catches up with the store as far as one slice allows, then searches what is there.
    func search(for query: ConversationSearchQuery) throws -> ConversationSearchResults {
        // Keystrokes can queue up behind a slice of indexing. Only the last one matters.
        try Task.checkCancellation()
        _ = try update()

        enum Match { case name, message(ConversationSearchSnippet) }
        let chats = chats, texts = texts
        var matches = [Match?](repeating: nil, count: chats.count)
        matches.withUnsafeMutableBufferPointer { matches in
            // Safe to share: each chat writes its own slot. Chats differ a lot in size, so threads take them one by one.
            nonisolated(unsafe) let slots = matches
            DispatchQueue.concurrentPerform(iterations: chats.count) { index in
                let chat = chats[index]
                if query.matches(lowercasedName: chat.lowercasedTitle) {
                    slots[index] = .name
                } else if let snippet = texts[chat.key].flatMap({ query.firstMatch(in: $0.messages) }) {
                    slots[index] = .message(snippet)
                } else if query.matches(lowercasedName: chat.lowercasedModelID)
                    || query.matches(lowercasedName: chat.lowercasedProviderName) {
                    slots[index] = .name
                }
            }
        }

        var chatIDs: [UUID] = []
        var snippets: [UUID: ConversationSearchSnippet] = [:]
        for (chat, match) in zip(chats, matches) {
            guard let match else { continue }
            chatIDs.append(chat.id)
            if case .message(let snippet) = match { snippets[chat.id] = snippet }
        }
        return ConversationSearchResults(query: query.text, chatIDs: chatIDs, snippets: snippets, isComplete: isComplete)
    }
}
