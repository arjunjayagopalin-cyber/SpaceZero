import Foundation
import SQLite3
import Darwin

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public enum ArchiveDatabaseError: LocalizedError {
    case open(String)
    case statement(String)

    public var errorDescription: String? {
        switch self {
        case .open(let message): return "Local archive could not open: \(message)"
        case .statement(let message): return "Local archive error: \(message)"
        }
    }
}

/// SQLite-backed local archive. Everything stays on the Mac: no accounts, no sync,
/// no third-party database. The archive is also the offline cache for every feed.
public actor ArchiveDatabase {
    private var handle: OpaquePointer?
    private let path: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public nonisolated static func defaultPath() -> String {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent("SpaceZero", isDirectory: true)
            .appendingPathComponent("spacezero.sqlite3")
            .path
    }

    public init(path: String = ArchiveDatabase.defaultPath()) throws {
        self.path = path
        if path != ":memory:" {
            let directory = URL(fileURLWithPath: path).deletingLastPathComponent()
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            if path == Self.defaultPath() {
                Self.migrateLegacyArchiveIfNeeded(to: path)
            }
        }
        var database: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        guard sqlite3_open_v2(path, &database, flags, nil) == SQLITE_OK, let database else {
            let message = database.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
            if let database { sqlite3_close(database) }
            throw ArchiveDatabaseError.open(message)
        }
        do {
            try Self.execute("PRAGMA journal_mode = WAL;", on: database)
            try Self.execute("PRAGMA synchronous = NORMAL;", on: database)
            try Self.execute("PRAGMA foreign_keys = ON;", on: database)
            try Self.execute("PRAGMA busy_timeout = 5000;", on: database)
            try Self.execute("""
            CREATE TABLE IF NOT EXISTS items (
                id TEXT PRIMARY KEY,
                published REAL NOT NULL,
                domain TEXT NOT NULL,
                epistemic TEXT NOT NULL,
                source TEXT NOT NULL,
                title TEXT NOT NULL,
                summary TEXT NOT NULL,
                payload BLOB NOT NULL,
                fetched REAL NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_items_published ON items(published DESC);
            CREATE INDEX IF NOT EXISTS idx_items_fetched ON items(fetched DESC);
            CREATE TABLE IF NOT EXISTS watchlist (
                id TEXT PRIMARY KEY,
                payload BLOB NOT NULL,
                added REAL NOT NULL
            );
            CREATE TABLE IF NOT EXISTS kv (
                key TEXT PRIMARY KEY,
                payload BLOB NOT NULL
            );
            CREATE VIRTUAL TABLE IF NOT EXISTS items_fts USING fts5(
                title, summary, source,
                content='items',
                content_rowid='rowid',
                tokenize='unicode61 remove_diacritics 2'
            );
            CREATE TRIGGER IF NOT EXISTS items_ai AFTER INSERT ON items BEGIN
                INSERT INTO items_fts(rowid, title, summary, source)
                VALUES (new.rowid, new.title, new.summary, new.source);
            END;
            CREATE TRIGGER IF NOT EXISTS items_ad AFTER DELETE ON items BEGIN
                INSERT INTO items_fts(items_fts, rowid, title, summary, source)
                VALUES ('delete', old.rowid, old.title, old.summary, old.source);
            END;
            CREATE TRIGGER IF NOT EXISTS items_au AFTER UPDATE ON items BEGIN
                INSERT INTO items_fts(items_fts, rowid, title, summary, source)
                VALUES ('delete', old.rowid, old.title, old.summary, old.source);
                INSERT INTO items_fts(rowid, title, summary, source)
                VALUES (new.rowid, new.title, new.summary, new.source);
            END;
            CREATE TABLE IF NOT EXISTS fetch_log (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                source TEXT NOT NULL,
                attempted REAL NOT NULL,
                ok INTEGER NOT NULL,
                latency_ms REAL,
                message TEXT
            );
            CREATE INDEX IF NOT EXISTS idx_fetch_log_source_time
                ON fetch_log(source, attempted DESC);
            CREATE TABLE IF NOT EXISTS item_overrides (
                id TEXT PRIMARY KEY,
                domain TEXT NOT NULL,
                updated REAL NOT NULL
            );
            """, on: database)
            handle = database

            // Existing archives predate FTS; rebuild once when the index is short.
            let itemCount = try? Self.scalarInt("SELECT COUNT(*) FROM items;", on: database)
            let ftsCount = try? Self.scalarInt("SELECT COUNT(*) FROM items_fts;", on: database)
            if let itemCount, itemCount > 0, itemCount != ftsCount {
                try Self.execute("INSERT INTO items_fts(items_fts) VALUES('rebuild');", on: database)
            }
        } catch {
            sqlite3_close(database)
            throw error
        }
    }

    deinit {
        if let handle { sqlite3_close(handle) }
    }

    // MARK: Items

    public func upsert(_ items: [IntelItem]) throws {
        guard !items.isEmpty else { return }
        let sql = """
        INSERT INTO items (id, published, domain, epistemic, source, title, summary, payload, fetched)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            published = excluded.published,
            domain = excluded.domain,
            epistemic = excluded.epistemic,
            source = excluded.source,
            title = excluded.title,
            summary = excluded.summary,
            payload = excluded.payload,
            fetched = excluded.fetched;
        """
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        try execute("BEGIN IMMEDIATE;")
        do {
            for item in items {
                sqlite3_reset(statement)
                sqlite3_clear_bindings(statement)
                bind(statement, 1, item.id)
                sqlite3_bind_double(statement, 2, item.published.timeIntervalSince1970)
                bind(statement, 3, item.domain.rawValue)
                bind(statement, 4, item.epistemic.rawValue)
                bind(statement, 5, item.source)
                bind(statement, 6, item.title)
                bind(statement, 7, item.summary)
                if let payload = try? encoder.encode(item) {
                    bind(statement, 8, payload)
                } else {
                    sqlite3_bind_null(statement, 8)
                }
                sqlite3_bind_double(statement, 9, Date().timeIntervalSince1970)
                guard sqlite3_step(statement) == SQLITE_DONE else {
                    throw ArchiveDatabaseError.statement(String(cString: sqlite3_errmsg(handle)))
                }
            }
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    public func loadItems(limit: Int = 600) throws -> [IntelItem] {
        // The archive is a record diary, not an event calendar: newest cached
        // records first, with rowid preserving insertion order within a batch.
        let statement = try prepare("SELECT payload FROM items ORDER BY fetched DESC, rowid DESC LIMIT ?;")
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int(statement, 1, Int32(limit))
        var items: [IntelItem] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let data = data(statement, 0), let item = try? decoder.decode(IntelItem.self, from: data) {
                items.append(item)
            }
        }
        return items
    }

    public func searchItems(_ query: String, limit: Int = 200) throws -> [IntelItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return try loadItems(limit: limit) }
        let match = Self.ftsQuery(trimmed)
        guard !match.isEmpty else { return try loadItems(limit: limit) }
        // BM25 ranks the archive; the FTS table is kept in sync by triggers.
        let statement = try prepare("""
        SELECT i.payload FROM items_fts
        JOIN items i ON i.rowid = items_fts.rowid
        WHERE items_fts MATCH ?
        ORDER BY bm25(items_fts), i.published DESC
        LIMIT ?;
        """)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, match)
        sqlite3_bind_int(statement, 2, Int32(limit))
        var items: [IntelItem] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let data = data(statement, 0), let item = try? decoder.decode(IntelItem.self, from: data) {
                items.append(item)
            }
        }
        return items
    }

    public func recordFetch(
        source: SourceID,
        ok: Bool,
        latencyMilliseconds: Double?,
        message: String?,
        at date: Date = Date()
    ) throws {
        let statement = try prepare("""
        INSERT INTO fetch_log (source, attempted, ok, latency_ms, message)
        VALUES (?, ?, ?, ?, ?);
        """)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, source.rawValue)
        sqlite3_bind_double(statement, 2, date.timeIntervalSince1970)
        sqlite3_bind_int(statement, 3, ok ? 1 : 0)
        if let latencyMilliseconds {
            sqlite3_bind_double(statement, 4, latencyMilliseconds)
        } else {
            sqlite3_bind_null(statement, 4)
        }
        if let message { bind(statement, 5, message) } else { sqlite3_bind_null(statement, 5) }
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw ArchiveDatabaseError.statement(String(cString: sqlite3_errmsg(handle)))
        }
    }

    /// Success ratio per source over the recent window, used by the health UI.
    public func uptime(days: Int = 7) throws -> [SourceID: Double] {
        let cutoff = Date().addingTimeInterval(-Double(max(1, days)) * 86_400)
        let statement = try prepare("""
        SELECT source, AVG(ok) * 100.0 FROM fetch_log
        WHERE attempted >= ?
        GROUP BY source;
        """)
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_double(statement, 1, cutoff.timeIntervalSince1970)
        var result: [SourceID: Double] = [:]
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let raw = string(statement, 0), let id = SourceID(rawValue: raw) else { continue }
            result[id] = sqlite3_column_double(statement, 1)
        }
        return result
    }

    public func pruneFetchLog(olderThan date: Date) throws {
        let statement = try prepare("DELETE FROM fetch_log WHERE attempted < ?;")
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_double(statement, 1, date.timeIntervalSince1970)
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw ArchiveDatabaseError.statement(String(cString: sqlite3_errmsg(handle)))
        }
    }

    public func fetchLogCount() throws -> Int {
        let statement = try prepare("SELECT COUNT(*) FROM fetch_log;")
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { return 0 }
        return Int(sqlite3_column_int(statement, 0))
    }

    // MARK: Curation overrides

    /// User re-tags are persisted separately from the ingest payload so a
    /// refresh may replace the item’s source while preserving the user’s
    /// domain decision.
    public func loadItemOverrides() throws -> [String: Domain] {
        let statement = try prepare("SELECT id, domain FROM item_overrides;")
        defer { sqlite3_finalize(statement) }
        var result: [String: Domain] = [:]
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = string(statement, 0),
                  let raw = string(statement, 1),
                  let domain = Domain(rawValue: raw) else { continue }
            result[id] = domain
        }
        return result
    }

    public func setItemOverride(id: String, domain: Domain, at date: Date = Date()) throws {
        let statement = try prepare("""
        INSERT INTO item_overrides (id, domain, updated) VALUES (?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET domain = excluded.domain, updated = excluded.updated;
        """)
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id)
        bind(statement, 2, domain.rawValue)
        sqlite3_bind_double(statement, 3, date.timeIntervalSince1970)
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw ArchiveDatabaseError.statement(String(cString: sqlite3_errmsg(handle)))
        }
    }

    public func clearItemOverride(id: String) throws {
        let statement = try prepare("DELETE FROM item_overrides WHERE id = ?;")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, id)
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw ArchiveDatabaseError.statement(String(cString: sqlite3_errmsg(handle)))
        }
    }

    public func integrityCheck() throws -> Bool {
        let statement = try prepare("PRAGMA quick_check;")
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { return false }
        return (string(statement, 0) ?? "").lowercased() == "ok"
    }

    public func itemCount() throws -> Int {
        let statement = try prepare("SELECT COUNT(*) FROM items;")
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { return 0 }
        return Int(sqlite3_column_int(statement, 0))
    }

    public func pruneItems(olderThan date: Date) throws {
        let statement = try prepare("DELETE FROM items WHERE published < ?;")
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_double(statement, 1, date.timeIntervalSince1970)
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw ArchiveDatabaseError.statement(String(cString: sqlite3_errmsg(handle)))
        }
    }

    public func clearItems() throws {
        try execute("DELETE FROM items;")
    }

    // MARK: Watchlist

    public func saveWatchlist(_ entries: [WatchEntry]) throws {
        try execute("BEGIN IMMEDIATE;")
        do {
            try execute("DELETE FROM watchlist;")
            let statement = try prepare("INSERT INTO watchlist (id, payload, added) VALUES (?, ?, ?);")
            defer { sqlite3_finalize(statement) }
            for entry in entries {
                sqlite3_reset(statement)
                sqlite3_clear_bindings(statement)
                bind(statement, 1, entry.id)
                if let payload = try? encoder.encode(entry) { bind(statement, 2, payload) }
                sqlite3_bind_double(statement, 3, entry.added.timeIntervalSince1970)
                guard sqlite3_step(statement) == SQLITE_DONE else {
                    throw ArchiveDatabaseError.statement(String(cString: sqlite3_errmsg(handle)))
                }
            }
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    public func loadWatchlist() throws -> [WatchEntry] {
        let statement = try prepare("SELECT payload FROM watchlist ORDER BY added DESC;")
        defer { sqlite3_finalize(statement) }
        var entries: [WatchEntry] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let data = data(statement, 0), let entry = try? decoder.decode(WatchEntry.self, from: data) {
                entries.append(entry)
            }
        }
        return entries
    }

    // MARK: Key-value cache

    public func saveCache(_ data: Data, key: String) throws {
        let statement = try prepare("INSERT INTO kv (key, payload) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET payload = excluded.payload;")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, key)
        bind(statement, 2, data)
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw ArchiveDatabaseError.statement(String(cString: sqlite3_errmsg(handle)))
        }
    }

    public func loadCache(key: String) throws -> Data? {
        let statement = try prepare("SELECT payload FROM kv WHERE key = ? LIMIT 1;")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, key)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return data(statement, 0)
    }

    public func deleteCache(key: String) throws {
        let statement = try prepare("DELETE FROM kv WHERE key = ?;")
        defer { sqlite3_finalize(statement) }
        bind(statement, 1, key)
        _ = sqlite3_step(statement)
    }

    // MARK: Legacy migration

    /// The app is sandboxed in release builds, so Application Support moves
    /// into the container. On first launch, copy the pre-sandbox archive (and
    /// its WAL sidecars) before opening it. The entitlement is read-only and
    /// scoped to the old SpaceZero directory.
    private nonisolated static func migrateLegacyArchiveIfNeeded(to target: String) {
        let manager = FileManager.default
        guard !manager.fileExists(atPath: target) else { return }
        guard let legacy = legacyArchiveURL(), manager.fileExists(atPath: legacy.path) else { return }
        try? manager.createDirectory(
            at: URL(fileURLWithPath: target).deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        for suffix in ["", "-wal", "-shm"] {
            let source = URL(fileURLWithPath: legacy.path + suffix)
            let destination = URL(fileURLWithPath: target + suffix)
            guard manager.fileExists(atPath: source.path) else { continue }
            try? manager.copyItem(at: source, to: destination)
        }
    }

    private nonisolated static func legacyArchiveURL() -> URL? {
        // getpwuid returns the real home path even inside an App Sandbox,
        // unlike NSHomeDirectory() which points at the container.
        guard let passwd = getpwuid(getuid()), let home = passwd.pointee.pw_dir else { return nil }
        return URL(fileURLWithPath: String(cString: home))
            .appendingPathComponent("Library/Application Support/SpaceZero/spacezero.sqlite3")
    }

    // MARK: SQLite plumbing

    private func execute(_ sql: String) throws {
        guard let handle else { throw ArchiveDatabaseError.open("database is closed") }
        try Self.execute(sql, on: handle)
    }

    private nonisolated static func execute(_ sql: String, on handle: OpaquePointer) throws {
        var errorMessage: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(handle, sql, nil, nil, &errorMessage) != SQLITE_OK {
            let message = errorMessage.map { String(cString: $0) } ?? "unknown error"
            sqlite3_free(errorMessage)
            throw ArchiveDatabaseError.statement(message)
        }
    }

    private nonisolated static func scalarInt(_ sql: String, on handle: OpaquePointer) throws -> Int {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw ArchiveDatabaseError.statement(String(cString: sqlite3_errmsg(handle)))
        }
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { return 0 }
        return Int(sqlite3_column_int(statement, 0))
    }

    /// FTS5 boolean query built only from alphanumeric tokens. This avoids
    /// passing user punctuation into MATCH and keeps prefix search enabled.
    nonisolated static func ftsQuery(_ input: String) -> String {
        let tokens = input
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .prefix(8)
        return tokens.map { "\($0)*" }.joined(separator: " AND ")
    }

    private func prepare(_ sql: String) throws -> OpaquePointer {
        guard let handle else { throw ArchiveDatabaseError.open("database is closed") }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw ArchiveDatabaseError.statement(String(cString: sqlite3_errmsg(handle)))
        }
        return statement
    }

    private func bind(_ statement: OpaquePointer, _ index: Int32, _ value: String) {
        sqlite3_bind_text(statement, index, value, -1, sqliteTransient)
    }

    private func bind(_ statement: OpaquePointer, _ index: Int32, _ data: Data) {
        _ = data.withUnsafeBytes { buffer in
            sqlite3_bind_blob(statement, index, buffer.baseAddress, Int32(buffer.count), sqliteTransient)
        }
    }

    private func data(_ statement: OpaquePointer, _ column: Int32) -> Data? {
        guard let pointer = sqlite3_column_blob(statement, column) else { return nil }
        let count = Int(sqlite3_column_bytes(statement, column))
        return Data(bytes: pointer, count: count)
    }

    private func string(_ statement: OpaquePointer, _ column: Int32) -> String? {
        guard let pointer = sqlite3_column_text(statement, column) else { return nil }
        return String(cString: pointer)
    }
}
