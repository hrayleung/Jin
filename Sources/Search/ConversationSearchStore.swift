import Foundation
import SQLite3

/// Reads chats for search straight from the SwiftData store file.
///
/// SwiftData would load every message, inline images included, into a model context and hold up the main one while it
/// does. This is a read-only connection of its own. The store is in WAL mode, where a reader neither blocks the app's
/// saves nor waits for them.
///
/// Table and column names follow Core Data's scheme, `Z` and the name in capitals. `ConversationSearchIndexTests` reads
/// back what SwiftData wrote, so renaming a model or property these queries use fails there.
final class ConversationSearchStore {
    struct Chat {
        let key: Int64
        /// Core Data counts this up whenever a save changes the chat. That covers its messages too: everything that
        /// adds, edits or deletes one also writes the chat's `updatedAt` or `messageCount`.
        let version: Int64
        let id: UUID
        let title: String
        let modelID: String
        let providerID: String
    }

    private let connection: SQLiteReader
    private let dataVersionQuery: SQLiteReader.Query
    private let chatsQuery: SQLiteReader.Query
    private let providersQuery: SQLiteReader.Query
    private let messageKeysQuery: SQLiteReader.Query

    init(url: URL) throws {
        connection = try SQLiteReader(url: url)
        dataVersionQuery = try connection.query("PRAGMA data_version")
        chatsQuery = try connection.query("""
            SELECT Z_PK, Z_OPT, ZID, ZTITLE, ZMODELID, ZPROVIDERID FROM ZCONVERSATIONENTITY AS chat
            WHERE EXISTS (SELECT 1 FROM ZMESSAGEENTITY WHERE ZCONVERSATION = chat.Z_PK)
            ORDER BY COALESCE(ZISSTARRED, 0) DESC, COALESCE(ZLASTACTIVITYAT, ZUPDATEDAT) DESC, ZCREATEDAT DESC
            """)
        providersQuery = try connection.query("SELECT ZID, ZNAME FROM ZPROVIDERCONFIGENTITY")
        messageKeysQuery = try connection.query("""
            SELECT Z_PK FROM ZMESSAGEENTITY
            WHERE ZCONVERSATION = ? AND ZROLE IN ('\(MessageRole.user.rawValue)', '\(MessageRole.assistant.rawValue)')
                AND typeof(ZCONTENTDATA) = 'blob'
            ORDER BY ZTIMESTAMP, Z_PK
            """)
    }

    /// Lets `body` see one state of the store, whatever is saved meanwhile.
    func withSnapshot<Result>(_ body: () throws -> Result) throws -> Result {
        try connection.execute("BEGIN")
        defer { try? connection.execute("COMMIT") }
        return try body()
    }

    /// Changes whenever another connection, such as SwiftData's, has saved something.
    func dataVersion() throws -> Int64 {
        var version: Int64 = 0
        try dataVersionQuery.forEachRow { version = $0.integer(0) }
        return version
    }

    /// Every chat that has messages, in the order of the sidebar: starred ones first, then by last activity.
    func chats() throws -> [Chat] {
        var chats: [Chat] = []
        try chatsQuery.forEachRow { row in
            guard let id = row.uuid(2) else { return }
            chats.append(Chat(
                key: row.integer(0),
                version: row.integer(1),
                id: id,
                title: row.text(3),
                modelID: row.text(4),
                providerID: row.text(5)
            ))
        }
        return chats
    }

    func providerNames() throws -> [String: String] {
        var names: [String: String] = [:]
        try providersQuery.forEachRow { names[$0.text(0)] = $0.text(1) }
        return names
    }

    /// The user and assistant messages of a chat, oldest first.
    func messageKeys(ofChat key: Int64) throws -> [Int64] {
        var messageKeys: [Int64] = []
        try messageKeysQuery.forEachRow(binding: key) { messageKeys.append($0.integer(0)) }
        return messageKeys
    }

    /// For reading the stored content of messages. Let go of it before the snapshot ends.
    func messageContents() -> SQLiteBlobs {
        connection.blobs(table: "ZMESSAGEENTITY", column: "ZCONTENTDATA")
    }
}

/// The little of SQLite's C interface that `ConversationSearchStore` needs.
private final class SQLiteReader {
    private let handle: OpaquePointer

    init(url: URL) throws {
        var opened: OpaquePointer?
        let result = sqlite3_open_v2(url.path, &opened, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX, nil)
        guard result == SQLITE_OK, let opened else {
            defer { sqlite3_close_v2(opened) }
            throw SQLiteReadError(database: opened)
        }
        handle = opened
        sqlite3_busy_timeout(handle, 2_000)
    }

    deinit {
        // Waits for the prepared queries to go first, in whatever order they are released.
        sqlite3_close_v2(handle)
    }

    func execute(_ sql: String) throws {
        guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else { throw failure }
    }

    func blobs(table: String, column: String) -> SQLiteBlobs {
        SQLiteBlobs(database: handle, table: table, column: column)
    }

    func query(_ sql: String) throws -> Query {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else { throw failure }
        return Query(statement: statement, connection: self)
    }

    private var failure: SQLiteReadError { SQLiteReadError(database: handle) }

    final class Query {
        private let statement: OpaquePointer
        private unowned let connection: SQLiteReader

        fileprivate init(statement: OpaquePointer, connection: SQLiteReader) {
            self.statement = statement
            self.connection = connection
        }

        deinit { sqlite3_finalize(statement) }

        func forEachRow(binding parameter: Int64? = nil, _ body: (Row) -> Void) throws {
            defer { sqlite3_reset(statement) }
            if let parameter { sqlite3_bind_int64(statement, 1, parameter) }
            while true {
                switch sqlite3_step(statement) {
                case SQLITE_ROW: body(Row(statement: statement))
                case SQLITE_DONE: return
                default: throw connection.failure
                }
            }
        }
    }

    struct Row {
        fileprivate let statement: OpaquePointer

        func integer(_ column: Int32) -> Int64 { sqlite3_column_int64(statement, column) }

        func text(_ column: Int32) -> String {
            sqlite3_column_text(statement, column).map { String(cString: $0) } ?? ""
        }

        func uuid(_ column: Int32) -> UUID? {
            guard let bytes = sqlite3_column_blob(statement, column),
                  sqlite3_column_bytes(statement, column) == MemoryLayout<uuid_t>.size else { return nil }
            return UUID(uuid: bytes.loadUnaligned(as: uuid_t.self))
        }
    }
}

/// Reads the blobs of one column, row by row, into the same memory.
///
/// A message can hold 40 MB of images. A query would allocate that much for each one, and malloc keeps freed blocks of
/// that size: indexing 5 MB of text left the app 50 MB larger. This memory comes from the system and goes back to it.
final class SQLiteBlobs {
    private let database: OpaquePointer
    private let table: String
    private let column: String
    private var blob: OpaquePointer?
    private var memory = UnsafeMutableRawBufferPointer(start: nil, count: 0)

    fileprivate init(database: OpaquePointer, table: String, column: String) {
        self.database = database
        self.table = table
        self.column = column
    }

    deinit {
        sqlite3_blob_close(blob)
        munmap(memory.baseAddress, memory.count)
    }

    /// The bytes are only valid inside `body`.
    func withBlob(ofRow key: Int64, _ body: (UnsafeBufferPointer<UInt8>) -> Void) throws {
        let result = blob == nil
            ? sqlite3_blob_open(database, "main", table, column, key, 0, &blob)
            : sqlite3_blob_reopen(blob, key)
        guard result == SQLITE_OK else { throw SQLiteReadError(database: database) }
        let count = sqlite3_blob_bytes(blob)
        try makeRoom(for: Int(count))
        guard sqlite3_blob_read(blob, memory.baseAddress, count, 0) == SQLITE_OK else {
            throw SQLiteReadError(database: database)
        }
        body(UnsafeBufferPointer(rebasing: memory.bindMemory(to: UInt8.self)[..<Int(count)]))
    }

    private func makeRoom(for count: Int) throws {
        guard count > memory.count || memory.isEmpty else { return }
        munmap(memory.baseAddress, memory.count)
        memory = UnsafeMutableRawBufferPointer(start: nil, count: 0)
        let size = max(count, 1 << 20)
        guard let start = mmap(nil, size, PROT_READ | PROT_WRITE, MAP_ANON | MAP_PRIVATE, -1, 0), start != MAP_FAILED else {
            throw POSIXError(.ENOMEM)
        }
        memory = UnsafeMutableRawBufferPointer(start: start, count: size)
    }
}

private struct SQLiteReadError: LocalizedError {
    let errorDescription: String?

    init(database: OpaquePointer?) {
        errorDescription = "Could not read the chat store: \(String(cString: sqlite3_errmsg(database)))"
    }
}
