//
//  VaultStore.swift
//  passmanager
//
//  Canonical models + errors + protocol for the vault storage layer.
//

import Foundation

// MARK: - Errors

enum VaultError: Error {
    case notOpen
    case alreadyOpen
    case notFound
    case invalidState
    case ioError
}

// MARK: - Models

enum VaultItemType: String, Codable { case login, secureNote, paymentCard, identity }

struct VaultItemMeta: Codable, Equatable, Identifiable {
    let id: String
    let type: VaultItemType
    var title: String
    var tags: [String]
    var updatedAt: Date
}

struct VaultItemRecord: Codable, Equatable, Identifiable {
    let id: String
    var meta: VaultItemMeta
    var payload: Data // AEAD ciphertext blob (to be wired)
}

// MARK: - Protocol

protocol VaultStore {
    // Session
    var isOpen: Bool { get }
    func open(with vmk: Data) throws
    func close()

    // CRUD
    func upsertItem(_ record: VaultItemRecord) throws
    func deleteItem(id: String) throws
    func fetchItem(id: String) throws -> VaultItemRecord
    func listItems(query: String?) throws -> [VaultItemMeta]

    // Transactions (no-op for simple stores)
    func performTransaction<T>(_ body: () throws -> T) throws -> T
}
