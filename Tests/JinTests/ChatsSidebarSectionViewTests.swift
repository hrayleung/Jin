import AppKit
import SwiftData
import SwiftUI
import XCTest
@testable import Jin

/// The sidebar's chat list in a window that is never shown.
@MainActor
final class ChatsSidebarSectionViewTests: XCTestCase {
    private var directory: URL!
    private var container: ModelContainer!
    private var search: ConversationSearchModel!
    private var actions: Actions!
    private var window: NSWindow!
    private var defaults: UserDefaults!
    private let defaultsName = "ChatsSidebarSectionViewTests-\(UUID().uuidString)"

    override func setUp() async throws {
        try await super.setUp()
        defaults = try XCTUnwrap(UserDefaults(suiteName: defaultsName))
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        container = try PersistenceContainerFactory.makeContainer(storeURL: directory.appendingPathComponent("test.store"))
        search = ConversationSearchModel()
        search.attach(to: container)
        actions = Actions()
    }

    override func tearDown() async throws {
        // In case the list outlives its window: without a query it doesn't search again whenever a later test saves.
        search.text = ""
        window?.contentView = nil
        window = nil
        search = nil
        // The list lets go of the store a little later, and on macOS 15 not always. Files of an open store have to stay.
        weak var openContainer: ModelContainer?
        openContainer = container
        container = nil
        let deadline = Date(timeIntervalSinceNow: 1)
        while openContainer != nil, Date() < deadline { try await Task.sleep(for: .milliseconds(5)) }
        if openContainer == nil { try? FileManager.default.removeItem(at: directory) }
        defaults.removePersistentDomain(forName: defaultsName)
        try await super.tearDown()
    }

    func testListsWhatTheSearchFinds() async throws {
        for number in 0..<12 { try addChat("Chat \(number)", says: number < 3 ? "apples" : "pears") }
        showSidebar()

        // One row per chat, and one for "Today".
        try await waitUntil("all chats") { self.rowCount == 13 }
        search.text = "apples"
        try await waitUntil("three chats") { self.rowCount == 4 }
        search.text = "nothing like it"
        try await waitUntil("the empty state") { self.rowCount == 1 }
        search.text = ""
        try await waitUntil("all chats again") { self.rowCount == 13 }
    }

    /// A long list starts with the first rows and grows as they are scrolled through. Actions on all chats still mean
    /// all of them.
    func testLongListsGrowWhenScrolledToTheirEnd() async throws {
        try addChats(450, saying: "apples")
        showSidebar()
        // 200 chats, "Today", and the row that asks for more.
        try await waitUntil("the first rows") { self.rowCount == 202 }

        search.text = "apples"
        try await waitUntil("the results") { self.search.results?.chatIDs.count == 450 && self.rowCount == 202 }
        try await waitUntil("more results") {
            self.table?.scrollRowToVisible((self.rowCount ?? 1) - 1)
            return self.rowCount == 402
        }
        try await waitUntil("all results") {
            self.table?.scrollRowToVisible((self.rowCount ?? 1) - 1)
            return self.rowCount == 451
        }

        table?.scrollRowToVisible(0)
        search.text = "apple"
        try await waitUntil("the first rows of the next search") { self.search.results?.query == "apple" && self.rowCount == 202 }
    }

    /// ⌘A is a command of the table, which only knows the rows it has.
    func testSelectAllMeansChatsWithoutARowToo() async throws {
        try addChats(450, saying: "apples")
        showSidebar()
        try await waitUntil("the first rows") { self.rowCount == 202 }
        let table = try XCTUnwrap(table)
        window.makeFirstResponder(table)

        table.selectAll(nil)
        try await assertDeleteKeyTakes(450)

        table.deselectRow(1)
        try await assertDeleteKeyTakes(449)

        table.selectRowIndexes(IndexSet(integer: 3), byExtendingSelection: false)
        try await waitUntil("the chat to open") { self.actions.opened.count == 1 }
        try await assertDeleteKeyTakes(1)
        XCTAssertEqual(actions.deleted, actions.opened)
    }

    /// What the user does to a result must reach the chat they see, even when the order changes under an open menu:
    /// deleting the wrong chat can't be undone.
    func testSelectionAndMenusStayWithTheirChatWhenResultsMove() async throws {
        for (minutes, title) in ["A", "B", "C", "D", "E"].enumerated() {
            try addChat(title, says: "apples", minutesAgo: Double(minutes))
        }
        showSidebar()
        search.text = "apples"
        try await waitUntil("the results") { self.search.results?.chatIDs.count == 5 && self.rowCount == 6 }

        let table = try XCTUnwrap(table)
        table.selectRowIndexes(IndexSet(integer: 3), byExtendingSelection: false)
        try await waitUntil("C to open") { self.actions.opened == ["C"] }

        let menu = try XCTUnwrap(menu(ofRow: 1), "no context menu on the first chat")
        try await moveToTop("E")
        try await waitUntil("the highlight to follow C") { table.selectedRowIndexes == IndexSet(integer: 4) }
        XCTAssertEqual(actions.opened, ["C"], "a chat that moves is not a click")

        // The menu belongs to A. E is in its row now.
        let delete = try XCTUnwrap(menu.items.firstIndex { $0.title == "Delete Chat" })
        menu.performActionForItem(at: delete)
        try await waitUntil("the delete request") { !self.actions.deleted.isEmpty }
        XCTAssertEqual(actions.deleted, ["A"])
    }

    // MARK: - Helpers

    private final class Actions {
        var opened: [String] = []
        var deleted: [String] = []
    }

    private struct Sidebar: View {
        let search: ConversationSearchModel
        let actions: Actions
        @State private var selection: ConversationEntity?
        @State private var isSelecting = false

        var body: some View {
            ChatsSidebarSectionView(
                search: search,
                selectedAssistantID: nil,
                regeneratingConversationID: nil,
                selection: $selection,
                isSelectionModeActive: $isSelecting,
                onSelectConversation: {
                    actions.opened.append($0.title)
                    selection = $0
                },
                onToggleStar: { _ in },
                onRename: { _ in },
                onRegenerateTitle: { _ in },
                onDelete: { actions.deleted.append($0.title) },
                onDeleteAtOffsets: { _, _ in },
                onDeleteConversations: { actions.deleted += $0.map(\.title) },
                onSetStarred: { _, _ in }
            )
        }
    }

    private func showSidebar() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 900), styleMask: .titled, backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: Sidebar(search: search, actions: actions)
                .modelContainer(container)
                .environmentObject(ConversationStreamingStore())
                .environmentObject(AppShortcutsStore(defaults: defaults))
                .environmentObject(ShortcutHintController())
        )
    }

    private var table: NSTableView? {
        func find(in view: NSView?) -> NSTableView? {
            guard let view else { return nil }
            return view as? NSTableView ?? view.subviews.lazy.compactMap { find(in: $0) }.first
        }
        window.contentView?.layoutSubtreeIfNeeded()
        return find(in: window.contentView)
    }

    private var rowCount: Int? { table?.numberOfRows }

    /// Asks for the menu that a right-click on the row would open.
    private func menu(ofRow row: Int) throws -> NSMenu? {
        let table = try XCTUnwrap(table)
        let frame = table.rect(ofRow: row)
        let point = table.convert(NSPoint(x: frame.midX, y: frame.midY), to: nil)
        let event = try XCTUnwrap(NSEvent.mouseEvent(
            with: .rightMouseDown, location: point, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
        var view = window.contentView?.hitTest(point)
        while let current = view {
            if let menu = current.menu(for: event) {
                menu.update()
                return menu
            }
            view = current.superview
        }
        return nil
    }

    /// Presses the delete key in the list and checks for how many chats it asks.
    private func assertDeleteKeyTakes(_ count: Int, line: UInt = #line) async throws {
        try await waitUntil("\(count) chats", line: line) {
            self.actions.deleted = []
            let event = NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: self.window.windowNumber,
                context: nil, characters: "\u{7F}", charactersIgnoringModifiers: "\u{7F}", isARepeat: false, keyCode: 51
            )
            event.map(self.window.sendEvent)
            return Set(self.actions.deleted).count == count
        }
    }

    private func addChat(_ title: String, says text: String, minutesAgo: Double = 0) throws {
        let date = Date(timeIntervalSinceNow: -60 * minutesAgo)
        let conversation = ConversationEntity(
            title: title, updatedAt: date, providerID: "openai", modelID: "gpt-5.2",
            modelConfigData: try JSONEncoder().encode(GenerationControls())
        )
        container.mainContext.insert(conversation)
        try append(text, at: date, to: conversation)
    }

    private func addChats(_ count: Int, saying text: String) throws {
        let controls = try JSONEncoder().encode(GenerationControls())
        for number in 0..<count {
            let conversation = ConversationEntity(
                title: "Chat \(number)", providerID: "openai", modelID: "gpt-5.2", modelConfigData: controls
            )
            container.mainContext.insert(conversation)
            let message = try MessageEntity.fromDomain(Message(role: .user, content: [.text(text)]))
            message.conversation = conversation
            conversation.messages.append(message)
            conversation.refreshMessageCount()
        }
        try container.mainContext.save()
    }

    /// What a new message does to the order.
    private func moveToTop(_ title: String) async throws {
        let conversations = try container.mainContext.fetch(FetchDescriptor<ConversationEntity>())
        try append("more apples", at: Date(), to: XCTUnwrap(conversations.first { $0.title == title }))
    }

    private func append(_ text: String, at date: Date, to conversation: ConversationEntity) throws {
        let message = try MessageEntity.fromDomain(Message(role: .user, content: [.text(text)], timestamp: date))
        message.conversation = conversation
        conversation.messages.append(message)
        conversation.refreshMessageCount()
        conversation.updatedAt = date
        try container.mainContext.save()
    }

    private func waitUntil(_ what: String, line: UInt = #line, _ condition: @MainActor () -> Bool) async throws {
        let deadline = Date(timeIntervalSinceNow: 10)
        while !condition() {
            guard Date() < deadline else { return XCTFail("timed out waiting for \(what)", line: line) }
            try await Task.sleep(for: .milliseconds(5))
        }
    }
}
