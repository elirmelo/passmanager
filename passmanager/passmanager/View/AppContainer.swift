//
//  KeychainService.swift
//

//
//  AppContainer.swift
//  passmanager
//
//  Central app container: singletons for keychain, crypto and store,
//  session state, and unlock/verification logic.
//

import Foundation
import SwiftUI
import CryptoKit

// Root session state observed by ContentView for screen switching
enum Session {
    case locked
    case unlocked(VaultSession)
}


// Minimal session payload (extend as needed)
struct VaultSession {
    let vmk: Data
}

// Minimal crypto service used for VMK derivation
final class CryptoService {
    /// Derive a VMK from passphrase and salt using SHA256 (placeholder for KDF like PBKDF2/Argon2)
    func deriveVMK(passphrase: String, salt: Data) throws -> Data {
        var data = Data()
        data.append(salt)
        data.append(Data(passphrase.utf8))
        let digest = SHA256.hash(data: data)
        return Data(digest)
    }
}

final class AppContainer: ObservableObject {
    static let shared = AppContainer()

    // Services
    let keychain: any KeychainServicing
    let crypto: CryptoService
    let store: VaultStore

    // UI state
    @Published var session: Session = .locked

    // MARK: - Init
    init() {
        self.keychain = KeychainServiceStub()
        self.crypto = CryptoService()
        self.store = VaultStoreLive()
    }

    // MARK: - Verifier helpers
    private func makeVerifier(from vmk: Data) -> Data {
        // Stable verifier: SHA256("pm-verifier:" || VMK)
        var data = Data("pm-verifier:".utf8)
        data.append(vmk)
        let digest = SHA256.hash(data: data)
        return Data(digest)
    }

    /// Persist a verifier derived from the VMK at vault creation time
    func storeVerifier(for vmk: Data) {
        let v = makeVerifier(from: vmk)
        _ = keychain.savePassphraseVerifier(v)
    }

    // MARK: - Unlock flow
    /// Validate VMK against stored verifier, open DB if needed, then set unlocked session
    func setUnlocked(vmk: Data) {
        // 1) Verify VMK
        guard let expected = keychain.loadPassphraseVerifier() else {
            print("setUnlocked: no verifier stored — refusing to unlock")
            return
        }
        let candidate = makeVerifier(from: vmk)
        guard candidate == expected else {
            print("setUnlocked: invalid VMK — refusing to unlock")
            return
        }
        // 2) Open persistent store
        do {
            if !store.isOpen {
                try store.open(with: vmk)
            }
        } catch {
            print("setUnlocked: store.open error:", error)
            return
        }
        // 3) Publish unlocked state
        session = .unlocked(VaultSession(vmk: vmk))
    }

    // MARK: - Item persistence helpers
    /// Convenience to save a new item built from UI fields.
    func save(title: String, username: String, secret: String) {
        do {
            if let live = store as? VaultStoreLive {
                try live.saveItem(title: title, username: username, secret: secret)
            } else {
                print("save(title:username:secret:): unsupported by current store implementation")
            }
        } catch {
            print("save(title:username:secret:) error:", error)
        }
    }

}
