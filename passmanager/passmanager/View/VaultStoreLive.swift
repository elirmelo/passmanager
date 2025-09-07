//
//  VaultStoreLive.swift
//  passmanager
//
//  SQLite-backed implementation of VaultStore.
//  Minimal external deps (uses built-in SQLite3). AES-GCM/AEAD envelope
//  will be wired later; for now we persist opaque ciphertext blobs.
//

import Foundation
import SQLite3

// MARK: - Live SQLite Store

final class VaultStoreLive: VaultStore {
    private var db: OpaquePointer?
    private var openFlag = false
    private let dbFilename = "passmanager.sqlite"

    var isOpen: Bool { openFlag }

    // MARK: Open/Close
    func open(with vmk: Data) throws {
        guard !openFlag else { throw VaultError.alreadyOpen }

        // Resolve DB path in Documents
        let urls = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        guard let docURL = urls.first else { throw VaultError.ioError }
        let dbURL = docURL.appendingPathComponent(dbFilename)

        // Open (create if needed)
        if sqlite3_open(dbURL.path, &db) != SQLITE_OK {
            throw VaultError.ioError
        }

        // Pragmas: WAL for durability, foreign keys on (future proof)
        try exec("PRAGMA journal_mode=WAL;")
        try exec("PRAGMA foreign_keys=ON;")

        // Migrate schema if needed
        try migrate()

        openFlag = true
    }

    func close() {
        guard let db else { return }
        _ = sqlite3_close(db)
        self.db = nil
        openFlag = false
    }

    // MARK: CRUD
    func upsertItem(_ record: VaultItemRecord) throws {
        guard openFlag, let db else { throw VaultError.notOpen }
        let sql = """
        INSERT INTO vault_items (id, type, title, tags, updated_at, payload)
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            type=excluded.type,
            title=excluded.title,
            tags=excluded.tags,
            updated_at=excluded.updated_at,
            payload=excluded.payload;
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }

        let meta = record.meta
        let tagsJSON = try jsonEncode(meta.tags)
        let dateStr = iso8601(meta.updatedAt)

        bindText(stmt, index: 1, meta.id)
        bindText(stmt, index: 2, meta.type.rawValue)
        bindText(stmt, index: 3, meta.title)
        bindText(stmt, index: 4, tagsJSON)
        bindText(stmt, index: 5, dateStr)
        bindBlob(stmt, index: 6, record.payload)

        try stepDone(stmt)
    }

    func deleteItem(id: String) throws {
        guard openFlag else { throw VaultError.notOpen }
        let stmt = try prepare("DELETE FROM vault_items WHERE id = ?;")
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, index: 1, id)
        try stepDone(stmt)
        if sqlite3_changes(db) == 0 {
            throw VaultError.notFound
        }
    }

    func fetchItem(id: String) throws -> VaultItemRecord {
        guard openFlag else { throw VaultError.notOpen }
        let sql = "SELECT id, type, title, tags, updated_at, payload FROM vault_items WHERE id = ? LIMIT 1;"
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, index: 1, id)

        let rc = sqlite3_step(stmt)
        guard rc == SQLITE_ROW else { throw VaultError.notFound }
        return try rowToRecord(stmt)
    }

    func listItems(query: String?) throws -> [VaultItemMeta] {
        guard openFlag else { throw VaultError.notOpen }
        let base = "SELECT id, type, title, tags, updated_at FROM vault_items"
        let order = " ORDER BY datetime(updated_at) DESC;"

        if let q = query?.trimmingCharacters(in: .whitespacesAndNewlines), !q.isEmpty {
            let sql = base + " WHERE lower(title) LIKE ? OR lower(tags) LIKE ?" + order
            let stmt = try prepare(sql)
            defer { sqlite3_finalize(stmt) }
            let like = "%" + q.lowercased() + "%"
            bindText(stmt, index: 1, like)
            bindText(stmt, index: 2, like)
            var metas: [VaultItemMeta] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let m = try rowToMeta(stmt) { metas.append(m) }
            }
            return metas
        } else {
            let stmt = try prepare(base + order)
            defer { sqlite3_finalize(stmt) }
            var metas: [VaultItemMeta] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let m = try rowToMeta(stmt) { metas.append(m) }
            }
            return metas
        }
    }

    func performTransaction<T>(_ body: () throws -> T) throws -> T {
        guard openFlag else { throw VaultError.notOpen }
        try exec("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let result = try body()
            try exec("COMMIT;")
            return result
        } catch {
            try? exec("ROLLBACK;")
            throw error
        }
    }

    // MARK: - Schema & Migration
    private func migrate() throws {
        // Single initial schema version (v1)
        let createItems = """
        CREATE TABLE IF NOT EXISTS vault_items (
            id TEXT PRIMARY KEY,
            type TEXT NOT NULL,
            title TEXT NOT NULL,
            tags TEXT NOT NULL,              -- JSON array of strings
            updated_at TEXT NOT NULL,        -- ISO8601
            payload BLOB NOT NULL            -- AEAD ciphertext blob
        );
        """

        let idx1 = "CREATE INDEX IF NOT EXISTS idx_vault_items_updated_at ON vault_items(updated_at);"
        let idx2 = "CREATE INDEX IF NOT EXISTS idx_vault_items_title ON vault_items(title);"

        let createConfig = """
        CREATE TABLE IF NOT EXISTS vault_config (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            use_biometrics INTEGER NOT NULL DEFAULT 0,
            last_unlock TEXT,
            theme TEXT
        );
        """

        try exec(createItems)
        try exec(idx1)
        try exec(idx2)
        try exec(createConfig)

        // Ensure a single config row exists
        try exec("INSERT OR IGNORE INTO vault_config (id, use_biometrics) VALUES (1, 0);")
    }

    // MARK: - Row mapping
    private func rowToRecord(_ stmt: OpaquePointer?) throws -> VaultItemRecord {
        guard let stmt else { throw VaultError.invalidState }
        let id = String(cString: sqlite3_column_text(stmt, 0))
        let typeRaw = String(cString: sqlite3_column_text(stmt, 1))
        let title = String(cString: sqlite3_column_text(stmt, 2))
        let tagsJSON = String(cString: sqlite3_column_text(stmt, 3))
        let updatedAtStr = String(cString: sqlite3_column_text(stmt, 4))
        let payloadData = dataFromColumn(stmt, 5)

        guard let type = VaultItemType(rawValue: typeRaw) else { throw VaultError.invalidState }
        let tags: [String] = try jsonDecode(tagsJSON)
        let updatedAt = dateFromISO8601(updatedAtStr)

        let meta = VaultItemMeta(id: id, type: type, title: title, tags: tags, updatedAt: updatedAt)
        return VaultItemRecord(id: id, meta: meta, payload: payloadData)
    }

    private func rowToMeta(_ stmt: OpaquePointer?) throws -> VaultItemMeta? {
        guard let stmt else { return nil }
        guard let idC = sqlite3_column_text(stmt, 0),
              let typeC = sqlite3_column_text(stmt, 1),
              let titleC = sqlite3_column_text(stmt, 2),
              let tagsC = sqlite3_column_text(stmt, 3),
              let updatedC = sqlite3_column_text(stmt, 4) else { return nil }
        let id = String(cString: idC)
        let typeRaw = String(cString: typeC)
        let title = String(cString: titleC)
        let tagsJSON = String(cString: tagsC)
        let updatedAtStr = String(cString: updatedC)
        guard let type = VaultItemType(rawValue: typeRaw) else { return nil }
        let tags: [String] = (try? jsonDecode(tagsJSON)) ?? []
        let updatedAt = dateFromISO8601(updatedAtStr)
        return VaultItemMeta(id: id, type: type, title: title, tags: tags, updatedAt: updatedAt)
    }

    // MARK: - SQLite helpers
    private func prepare(_ sql: String) throws -> OpaquePointer? {
        guard let db else { throw VaultError.notOpen }
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK {
            throw VaultError.ioError
        }
        return stmt
    }

    private func exec(_ sql: String) throws {
        guard let db else { throw VaultError.notOpen }
        if sqlite3_exec(db, sql, nil, nil, nil) != SQLITE_OK {
            throw VaultError.ioError
        }
    }

    private func stepDone(_ stmt: OpaquePointer?) throws {
        let rc = sqlite3_step(stmt)
        guard rc == SQLITE_DONE else { throw VaultError.ioError }
    }

    private func bindText(_ stmt: OpaquePointer?, index: Int32, _ value: String) {
        sqlite3_bind_text(stmt, index, value, -1, SQLITE_TRANSIENT)
    }

    private func bindBlob(_ stmt: OpaquePointer?, index: Int32, _ data: Data) {
        data.withUnsafeBytes { bytes in
            sqlite3_bind_blob(stmt, index, bytes.baseAddress, Int32(data.count), SQLITE_TRANSIENT)
        }
    }

    private func dataFromColumn(_ stmt: OpaquePointer?, _ col: Int32) -> Data {
        let length = Int(sqlite3_column_bytes(stmt, col))
        guard let ptr = sqlite3_column_blob(stmt, col) else {
            return Data()
        }
        return Data(bytes: ptr, count: length)
    }

    // MARK: - JSON & Date helpers
    private func jsonEncode<T: Encodable>(_ value: T) throws -> String {
        let enc = JSONEncoder()
        let data = try enc.encode(value)
        return String(data: data, encoding: .utf8) ?? "[]"
    }

    private func jsonDecode<T: Decodable>(_ json: String) throws -> T {
        let data = json.data(using: .utf8) ?? Data()
        return try JSONDecoder().decode(T.self, from: data)
    }

    private lazy var iso8601Formatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private func iso8601(_ date: Date) -> String { iso8601Formatter.string(from: date) }
    private func dateFromISO8601(_ s: String) -> Date { iso8601Formatter.date(from: s) ?? Date() }
}

// Needed to pass transient blobs/strings to SQLite
private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// MARK: - Convenience High-Level API
extension VaultStoreLive {
    /// Create and persist a new login item using basic fields.
    /// NOTE: Payload is stored as a simple JSON for now; replace with AEAD-encrypted blob when wiring crypto.
    func saveItem(title: String, username: String, secret: String) throws {
        let id = UUID().uuidString
        let meta = VaultItemMeta(
            id: id,
            type: .login,
            title: title,
            tags: [],
            updatedAt: Date()
        )

        // TODO: Replace with encrypted payload (AES-GCM) using VMK once crypto is wired
        let payloadDict: [String: String] = [
            "username": username,
            "secret": secret
        ]
        let payloadData = try JSONEncoder().encode(payloadDict)

        let record = VaultItemRecord(id: id, meta: meta, payload: payloadData)
        try upsertItem(record)
    }
}
