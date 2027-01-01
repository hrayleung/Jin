import SwiftData
import XCTest
@testable import Jin

/// The index reads the store's tables itself, so these tests write with SwiftData, the way the app does, and read back
/// through the index. They also fail when a model or property that the index reads is renamed.
final class ConversationSearchIndexTests: XCTestCase {
    private var directory: URL!
    private var container: ModelContainer!
    private var context: ModelContext!
    private var index: ConversationSearchIndex!

    override func setUpWithError() throws {
        try super.setUpWithError()
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let storeURL = directory.appendingPathComponent("test.store")
        container = try PersistenceContainerFactory.makeContainer(storeURL: storeURL)
        context = ModelContext(container)
        index = ConversationSearchIndex(storeURL: storeURL)
    }

    override func tearDownWithError() throws {
        index = nil
        context = nil
        container = nil
        try? FileManager.default.removeItem(at: directory)
        try super.tearDownWithError()
    }

    // MARK: - What is searched

    func testFindsMessagesTitlesModelsAndProviders() async throws {
        context.insert(ProviderConfigEntity(id: "p1", name: "My Gateway", typeRaw: "openai", modelsData: Data("[]".utf8)))
        let byMessage = try addChat("One", says: [(.user, "How do lifetimes work?"), (.assistant, "They are 生命周期 rules.")])
        let byTitle = try addChat("Lifetime questions", says: [(.user, "Hello")])
        let byModel = try addChat("Two", model: "Claude-Opus", says: [(.user, "Hi")])
        let byProvider = try addChat("Three", provider: "p1", says: [(.user, "Hey")])
        try context.save()

        let lifetimes = try await search("LIFETIME")
        XCTAssertEqual(Set(lifetimes.chatIDs), [byMessage, byTitle])
        XCTAssertEqual(lifetimes.snippets[byMessage]?.match, "lifetime")
        XCTAssertEqual(lifetimes.snippets[byMessage]?.before, "How do ")
        XCTAssertNil(lifetimes.snippets[byTitle], "a matching title needs no snippet")

        let chinese = try await search("生命")
        XCTAssertEqual(chinese.chatIDs, [byMessage])
        let model = try await search("opus")
        XCTAssertEqual(model.chatIDs, [byModel])
        let provider = try await search("gateway")
        XCTAssertEqual(provider.chatIDs, [byProvider])
        let nothing = try await search("nowhere")
        XCTAssertEqual(nothing.chatIDs, [])
        XCTAssertTrue(nothing.isComplete)
    }

    func testOnlyUserAndAssistantMessagesAreSearched() async throws {
        _ = try addChat("Chat", says: [(.user, "a"), (.system, "secret prompt"), (.tool, "secret output"), (.assistant, "b")])
        try context.save()
        let results = try await search("secret")
        XCTAssertEqual(results.chatIDs, [])
    }

    func testResultsComeInTheOrderOfTheSidebar() async throws {
        let old = try addChat("Old", says: [(.user, "words")], minutesAgo: 30)
        let starred = try addChat("Starred", says: [(.user, "words")], minutesAgo: 60)
        let new = try addChat("New", says: [(.user, "words")], minutesAgo: 1)
        try chat(starred).isStarred = true
        try context.save()

        let results = try await search("words")
        XCTAssertEqual(results.chatIDs, [starred, new, old])
        let shown = ConversationGrouping.groupedConversations(try context.fetch(FetchDescriptor<ConversationEntity>()))
        XCTAssertEqual(results.chatIDs, shown.flatMap { $0.value.map(\.id) })
    }

    func testChatsWithoutMessagesAreNotFound() async throws {
        _ = try addChat("Empty words", says: [])
        try context.save()
        try await assertFound("words", [])
    }

    func testSnippetComesFromTheFirstMessageThatMatches() async throws {
        let chat = try addChat("Chat", says: [(.user, "nothing"), (.assistant, "needle one"), (.user, "needle two")])
        try context.save()
        let results = try await search("needle")
        XCTAssertEqual(results.snippets[chat]?.after.hasPrefix(" one"), true)
    }

    // MARK: - Keeping up with the store

    func testSeesMessagesAsTheyAreSaved() async throws {
        let id = try addChat("Chat", says: [(.user, "first")])
        try context.save()
        try await assertFound("second", [])

        try append("second", role: .assistant, to: chat(id))
        try await assertFound("second", [], "not saved yet")
        try context.save()
        try await assertFound("second", [id])
        try await assertFound("first", [id])
    }

    /// The old cache looked at the number of messages only and kept finding the old words.
    func testSeesAMessageEditedInPlace() async throws {
        let id = try addChat("Chat", says: [(.user, "old words")])
        try context.save()
        try await assertFound("old words", [id])

        let conversation = try chat(id)
        try ChatMessageEditingSupport.updateUserMessageContent(XCTUnwrap(conversation.messages.first), newText: "new words")
        conversation.refreshMessageCount()
        conversation.updatedAt = Date()
        try context.save()
        try await assertFound("old words", [])
        try await assertFound("new words", [id])
    }

    func testForgetsDeletedMessagesAndChats() async throws {
        let edited = try addChat("Edited", says: [(.user, "question"), (.assistant, "regrettable answer")])
        let deleted = try addChat("Deleted", says: [(.user, "regrettable question")])
        try context.save()
        try await assertFound("regrettable", [edited, deleted])

        let conversation = try chat(edited)
        let answer = try XCTUnwrap(conversation.messages.first { $0.role == MessageRole.assistant.rawValue })
        context.delete(answer)
        conversation.messages.removeAll { $0.id == answer.id }
        conversation.refreshMessageCount()
        ChatMessageEditingSupport.refreshConversationActivityTimestamp(conversation: conversation)
        try context.save()
        try await assertFound("regrettable", [deleted])

        context.delete(try chat(deleted))
        try context.save()
        try await assertFound("regrettable", [])
        try await assertFound("question", [edited])
    }

    func testSeesRenamedChatsAndProviders() async throws {
        let provider = ProviderConfigEntity(id: "p1", name: "Before", typeRaw: "openai", modelsData: Data("[]".utf8))
        context.insert(provider)
        let id = try addChat("Before", provider: "p1", says: [(.user, "Hi")])
        try context.save()
        try await assertFound("before", [id])

        try chat(id).title = "After"
        try context.save()
        try await assertFound("before", [id], "the provider still has the name")
        provider.name = "Later"
        try context.save()
        try await assertFound("before", [])
        try await assertFound("later", [id])
        try await assertFound("after", [id])
    }

    // MARK: - Building the index

    func testBuildsInSlicesWithTheNewestChatsFirst() async throws {
        let ids = try (0..<5).map { try addChat("Chat \($0)", says: [(.user, "common words")], minutesAgo: Double(50 - 10 * $0)) }
        try context.save()

        // With no time for a slice, each one reads a single chat.
        let index = ConversationSearchIndex(storeURL: directory.appendingPathComponent("test.store"), slice: .zero)
        for count in 1...5 {
            let results = try await index.search(for: ConversationSearchQuery("common"))
            XCTAssertEqual(results.chatIDs, Array(ids.reversed().prefix(count)))
            XCTAssertEqual(results.isComplete, count == 5)
        }
    }

    func testReleasingMemoryOnlyCostsTime() async throws {
        let id = try addChat("Chat", says: [(.user, "words")])
        try context.save()
        try await assertFound("words", [id])
        await index.releaseMemory()
        try await assertFound("words", [id])
    }

    @MainActor
    func testWindowsShareAnIndexThatGoesWithTheLastOfThem() {
        let url = directory.appendingPathComponent("test.store")
        weak var remaining: ConversationSearchIndex?
        autoreleasepool {
            var first: ConversationSearchIndex? = .shared(for: url)
            let second: ConversationSearchIndex = .shared(for: url)
            XCTAssertTrue(first === second)
            first = nil
            remaining = second
            XCTAssertNotNil(remaining)
        }
        XCTAssertNil(remaining)
    }

    func testAStoreThatCannotBeReadIsAnError() async throws {
        let missing = ConversationSearchIndex(storeURL: directory.appendingPathComponent("missing.store"))
        do {
            _ = try await missing.search(for: ConversationSearchQuery("words"))
            XCTFail("expected an error")
        } catch {
            XCTAssertFalse(error is CancellationError)
        }
    }

    /// Saves go on while the index reads, and the index never holds one up.
    func testReadingAndSavingAtTheSameTime() async throws {
        for number in 0..<40 {
            _ = try addChat("Chat \(number)", says: [(.user, String(repeating: "words ", count: 2_000))])
        }
        try context.save()

        let index = index!
        let reader = Task.detached {
            for _ in 0..<30 {
                _ = try await index.search(for: ConversationSearchQuery("words"))
                await index.releaseMemory()
            }
        }
        for number in 0..<30 {
            _ = try addChat("Later \(number)", says: [(.user, "late words")])
            try context.save()
        }
        try await reader.value
        let results = try await search("late words")
        XCTAssertEqual(results.chatIDs.count, 30)
    }

    // MARK: - Helpers

    private func search(_ query: String) async throws -> ConversationSearchResults {
        try await index.search(for: ConversationSearchQuery(query))
    }

    private func assertFound(
        _ query: String, _ expected: Set<UUID>, _ message: String = "", line: UInt = #line
    ) async throws {
        let results = try await search(query)
        XCTAssertEqual(Set(results.chatIDs), expected, message, line: line)
    }

    private func chat(_ id: UUID) throws -> ConversationEntity {
        try XCTUnwrap(context.fetch(FetchDescriptor<ConversationEntity>(predicate: #Predicate { $0.id == id })).first)
    }

    private func addChat(
        _ title: String,
        model: String = "gpt-5.2",
        provider: String = "openai",
        says messages: [(role: MessageRole, text: String)],
        minutesAgo: Double = 0
    ) throws -> UUID {
        let conversation = ConversationEntity(
            title: title, providerID: provider, modelID: model, modelConfigData: try JSONEncoder().encode(GenerationControls())
        )
        context.insert(conversation)
        for message in messages {
            try append(message.text, role: message.role, to: conversation, at: Date(timeIntervalSinceNow: -60 * minutesAgo))
        }
        return conversation.id
    }

    private func append(
        _ text: String, role: MessageRole, to conversation: ConversationEntity, at date: Date = Date()
    ) throws {
        let message = try MessageEntity.fromDomain(Message(role: role, content: [.text(text)], timestamp: date))
        message.conversation = conversation
        conversation.messages.append(message)
        conversation.refreshMessageCount()
        conversation.updatedAt = date
    }
}
