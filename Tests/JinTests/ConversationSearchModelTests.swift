import AppKit
import Observation
import SwiftData
import XCTest
@testable import Jin

@MainActor
final class ConversationSearchModelTests: XCTestCase {
    private var directory: URL!
    private var container: ModelContainer!

    override func setUp() async throws {
        try await super.setUp()
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        container = try PersistenceContainerFactory.makeContainer(storeURL: directory.appendingPathComponent("test.store"))
    }

    override func tearDown() async throws {
        container = nil
        try? FileManager.default.removeItem(at: directory)
        try await super.tearDown()
    }

    func testTypingFindsAndClearingForgets() async throws {
        let chat = try addChat("Chat", says: "Ownership and borrowing")
        let model = attachedModel()
        XCTAssertNil(model.results)

        model.text = "  borrowing "
        try await waitUntil("found") { model.results != nil }
        XCTAssertEqual(model.results?.query, "borrowing")
        XCTAssertEqual(model.results?.chatIDs, [chat.id])

        model.text = ""
        XCTAssertNil(model.results, "clearing must not wait for anything")
        model.text = "   "
        XCTAssertNil(model.results)
    }

    /// A search that finishes just as the field is cleared must not bring its results back.
    func testClearingWinsOverASearchThatHasJustFinished() async throws {
        _ = try addChat("Chat", says: "apples")
        let model = attachedModel()
        model.text = "apples"
        await Task.yield()
        // Time for the search to finish, but not to say so.
        blockMainThread(forSeconds: 0.2)
        model.text = ""
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertNil(model.results)
    }

    func testListStaysUntilTheNextResultsAreIn() async throws {
        let first = try addChat("First", says: "apples")
        let second = try addChat("Second", says: "pears")
        let model = attachedModel()
        model.text = "apples"
        try await waitUntil("found") { model.results?.chatIDs == [first.id] }

        model.text = "pears"
        XCTAssertEqual(model.results?.query, "apples")
        try await waitUntil("found") { model.results?.chatIDs == [second.id] }
    }

    func testOnlyTheLastOfManyKeystrokesIsShownAtTheEnd() async throws {
        let chat = try addChat("Chat", says: "supercalifragilistic")
        let model = attachedModel()
        for length in 1...20 { model.text = String("supercalifragilistic".prefix(length)) }
        try await waitUntil("found") { model.results?.query == "supercalifragilistic" }
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(model.results?.query, "supercalifragilistic")
        XCTAssertEqual(model.results?.chatIDs, [chat.id])
    }

    func testResultsOnScreenFollowWhatIsSaved() async throws {
        let first = try addChat("First", says: "apples")
        let model = attachedModel()
        model.text = "apples"
        try await waitUntil("found") { model.results?.chatIDs == [first.id] }

        let second = try addChat("Second", says: "more apples")
        try await waitUntil("noticed the save") { model.results?.chatIDs == [second.id, first.id] }
    }

    /// Drawing the list takes longer than the fastest key repeat, so a waiting key has to go first. Whether or not it
    /// changes the text, the results must show up in the end.
    func testAKeyThatIsWaitingGoesFirst() async throws {
        let chat = try addChat("Chat", says: "apples")
        let model = attachedModel()
        let key = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            characters: "x", charactersIgnoringModifiers: "x", isARepeat: false, keyCode: 7
        ))
        NSApplication.shared.postEvent(key, atStart: false)
        model.text = "apples"
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertNil(model.results)

        XCTAssertNotNil(NSApp.nextEvent(matching: .keyDown, until: nil, inMode: .eventTracking, dequeue: true))
        try await waitUntil("shown after the key") { model.results?.chatIDs == [chat.id] }
    }

    /// The first matches, then all of them. Every redraw in between would hold up the next key, and "no matching chats"
    /// would be a guess.
    func testListChangesAtMostTwiceWhileTheIndexIsBuilt() async throws {
        let oldest = try addChat("Oldest", says: "apples and pears")
        for number in 0..<6 { _ = try addChat("Chat \(number)", says: "pears") }
        // With no time for a slice, each one reads a single chat.
        let index = ConversationSearchIndex(storeURL: directory.appendingPathComponent("test.store"), slice: .zero)
        let model = ConversationSearchModel()
        model.attach(to: container, index: index)

        var history = History(of: model)
        model.text = "apples"
        try await waitUntil("the oldest chat") { model.results?.isComplete == true }
        XCTAssertEqual(history.shown.map(\.chatIDs), [[oldest.id]])

        model.text = ""
        await index.releaseMemory()
        history = History(of: model)
        model.text = "pears"
        try await waitUntil("all chats") { model.results?.isComplete == true }
        XCTAssertEqual(history.shown.map(\.chatIDs.count), [1, 7])
    }

    func testSavesDoNotRedrawTheListWithoutASearch() async throws {
        let model = attachedModel()
        nonisolated(unsafe) var isRedrawn = false
        withObservationTracking { _ = model.results } onChange: { isRedrawn = true }
        _ = try addChat("Chat", says: "words")
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertFalse(isRedrawn)
    }

    func testSearchesNamesWhenTheStoreCannotBeRead() async throws {
        container = try ModelContainer(
            for: ConversationEntity.self, AssistantEntity.self, MessageEntity.self, MessageHighlightEntity.self,
            ProviderConfigEntity.self, MCPServerConfigEntity.self, AttachmentEntity.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let chat = try addChat("Apple pie", says: "words")
        let model = attachedModel()
        model.text = "apple"
        try await waitUntil("found by title") { model.results?.chatIDs == [chat.id] }
    }

    // MARK: - Helpers

    /// Every result that was on screen, in order.
    @MainActor
    private final class History {
        private weak var model: ConversationSearchModel?
        private var replaced: [ConversationSearchResults] = []

        var shown: [ConversationSearchResults] { replaced + [model?.results].compactMap { $0 } }

        init(of model: ConversationSearchModel) {
            self.model = model
            watch()
        }

        private func watch() {
            withObservationTracking { _ = model?.results } onChange: { [weak self] in
                // Comes right before the change.
                MainActor.assumeIsolated {
                    if let results = self?.model?.results { self?.replaced.append(results) }
                    self?.watch()
                }
            }
        }
    }

    private func blockMainThread(forSeconds seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func attachedModel() -> ConversationSearchModel {
        let model = ConversationSearchModel()
        model.attach(to: container)
        return model
    }

    private func addChat(_ title: String, says text: String) throws -> ConversationEntity {
        let context = container.mainContext
        let conversation = ConversationEntity(
            title: title, providerID: "openai", modelID: "gpt-5.2", modelConfigData: try JSONEncoder().encode(GenerationControls())
        )
        context.insert(conversation)
        let message = try MessageEntity.fromDomain(Message(role: .user, content: [.text(text)]))
        message.conversation = conversation
        conversation.messages.append(message)
        conversation.refreshMessageCount()
        try context.save()
        return conversation
    }

    private func waitUntil(_ what: String, line: UInt = #line, _ condition: () -> Bool) async throws {
        let deadline = Date(timeIntervalSinceNow: 10)
        while !condition() {
            guard Date() < deadline else { return XCTFail("timed out waiting: \(what)", line: line) }
            try await Task.sleep(for: .milliseconds(5))
        }
    }
}
