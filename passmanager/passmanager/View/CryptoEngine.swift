//
//  CryptoEngine.swift
//  passmanager
//
//  Crypto interfaces (now with real AES‑GCM; Argon2id planned for KDF).a

//

/**
 Cryptography implementation details:

 - Key Derivation:
   Currently derives the VMK (Vault Master Key) as SHA‑256(passphrase || salt).
   This is a placeholder. In production, replace with Argon2id or PBKDF2 for stronger KDF.

 - Symmetric Encryption:
   Uses AES‑GCM (Galois/Counter Mode) from CryptoKit.
   * Key size: 256‑bit (Data passed into `setKey(_:)`).
   * Nonce: 96‑bit (12 bytes), generated randomly for each encryption.
   * Tag: 128‑bit (16 bytes), appended to the ciphertext.

 - Associated Data (AD):
   Optional `Data` passed to `aeadEncrypt`/`aeadDecrypt` (e.g., record id).
   AES‑GCM will authenticate this AD but not encrypt it.

 - VaultAeadBox:
   A Codable struct containing { nonce, ct, tag }.
   Stored as JSON in the vault database, then decoded and decrypted with the VMK.

 This design ensures confidentiality + integrity of payloads
 (AES‑GCM provides authenticated encryption).
 */
import Foundation
import CryptoKit

// MARK: - AEAD Box
public struct VaultAeadBox: Codable, Equatable {
    public let nonce: Data   // 12‑byte nonce
    public let ct: Data      // ciphertext
    public let tag: Data     // 16‑byte GCM tag
}

// MARK: - Crypto Engine Protocol
protocol CryptoEngine {
    /// Set/replace the active key (VMK) used by AEAD operations.
    func setKey(_ key: Data)
    func currentKey() -> Data?

    /// Derive a VMK from passphrase + salt (Argon2id later).
    func deriveVMK(passphrase: String, salt: Data) throws -> Data

    /// Encrypt plaintext with AES‑GCM. `ad` is associated data (e.g., record id).
    func aeadEncrypt(plain: Data, ad: Data?) throws -> VaultAeadBox

    /// Decrypt AES‑GCM ciphertext.
    func aeadDecrypt(box: VaultAeadBox, ad: Data?) throws -> Data
}

// MARK: - Errors
enum CryptoEngineError: Error {
    case keyNotSet
    case invalidNonce
    case decryptFailed
}

// MARK: - AES‑GCM Implementation
final class CryptoEngineAESGCM: CryptoEngine {
    private var keyData: Data?

    // MARK: Key Management
    func setKey(_ key: Data) { self.keyData = key }
    func currentKey() -> Data? { keyData }

    // MARK: VMK Derivation (placeholder)
    func deriveVMK(passphrase: String, salt: Data) throws -> Data {
        // Placeholder KDF: SHA256(passphrase || salt). Replace with Argon2id/PBKDF2 later.
        var material = Data()
        material.append(salt)
        material.append(Data(passphrase.utf8))
        let digest = SHA256.hash(data: material)
        return Data(digest)
    }

    // MARK: AEAD
    func aeadEncrypt(plain: Data, ad: Data?) throws -> VaultAeadBox {
        guard let keyData else { throw CryptoEngineError.keyNotSet }
        let key = SymmetricKey(data: keyData)

        // Random 12‑byte nonce
        let nonceBytes = (0..<12).map { _ in UInt8.random(in: 0...255) }
        let nonceData = Data(nonceBytes)
        guard let nonce = try? AES.GCM.Nonce(data: nonceData) else { throw CryptoEngineError.invalidNonce }

        let sealed = try AES.GCM.seal(plain, using: key, nonce: nonce, authenticating: ad ?? Data())
        return VaultAeadBox(nonce: nonceData, ct: sealed.ciphertext, tag: sealed.tag)
    }

    func aeadDecrypt(box: VaultAeadBox, ad: Data?) throws -> Data {
        guard let keyData else { throw CryptoEngineError.keyNotSet }
        let key = SymmetricKey(data: keyData)
        guard let nonce = try? AES.GCM.Nonce(data: box.nonce) else { throw CryptoEngineError.invalidNonce }
        let sealed = try AES.GCM.SealedBox(nonce: nonce, ciphertext: box.ct, tag: box.tag)
        do {
            return try AES.GCM.open(sealed, using: key, authenticating: ad ?? Data())
        } catch {
            throw CryptoEngineError.decryptFailed
        }
    }
}
