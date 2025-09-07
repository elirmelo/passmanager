//
//  KeychainService.swift
//  passmanager
//
//  Biometric + Keychain interface (backed by Keychain + LAContext)
//

import Foundation
import LocalAuthentication
import Security

protocol KeychainServicing {
    // Existing
    func deviceSalt() -> Data
    func savePassphraseVerifier(_ data: Data) -> Bool
    func loadPassphraseVerifier() -> Data?
    func unlockWithBiometrics(completion: @escaping (Result<Data, Error>) -> Void)

    // New – used on vault creation and explicit reads
    func storeVMKWithBiometry(_ vmk: Data) throws
    func loadVMKWithBiometry(context: LAContext) throws -> Data
}

private enum BiometryError: Error, CustomStringConvertible {
    case unavailable(String)
    case failed(String)
    case keychain(OSStatus)
    case notFound

    var description: String {
        switch self {
        case .unavailable(let m): return "Biometry unavailable: \(m)"
        case .failed(let m): return "Biometry failed: \(m)"
        case .keychain(let s): return "Keychain status: \(s)"
        case .notFound: return "VMK not found in Keychain"
        }
    }
}

final class KeychainServiceStub: KeychainServicing {
    // MARK: Constants
    private let defaults = UserDefaults.standard
    private let saltKey = "passmanager.device.salt"
    private let verifierKey = "passmanager.passphrase.verifier"

    // Keychain item identifiers for VMK
    private let vmkService = "passmanager.vmk"
    private let vmkAccount = "vmk"

    // MARK: - Helpers
    private static func describeLAError(_ error: Error?) -> String {
        guard let error = error as NSError? else { return "unknown" }
        let code = LAError.Code(rawValue: error.code)
        switch code {
        case .authenticationFailed: return "authenticationFailed"
        case .userCancel: return "userCancel"
        case .userFallback: return "userFallback"
        case .systemCancel: return "systemCancel"
        case .passcodeNotSet: return "passcodeNotSet"
        case .biometryNotAvailable: return "biometryNotAvailable"
        case .biometryNotEnrolled: return "biometryNotEnrolled"
        case .biometryLockout: return "biometryLockout"
        default: return "\(error.domain)#\(error.code)"
        }
    }

    // Persist a 32‑byte random salt on first use, then reuse
    func deviceSalt() -> Data {
        if let data = defaults.data(forKey: saltKey) { return data }
        let new = Data((0..<32).map { _ in UInt8.random(in: 0...255) })
        defaults.set(new, forKey: saltKey)
        _ = defaults.synchronize()
        return new
    }

    // MARK: - Biometry-backed VMK (Keychain)
    func storeVMKWithBiometry(_ vmk: Data) throws {
        // Remove any prior item to avoid duplicate errors
        let delQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: vmkService,
            kSecAttrAccount as String: vmkAccount
        ]
        SecItemDelete(delQuery as CFDictionary)

        // Access control: biometryCurrentSet (invalidates if biometrics change)
        var error: Unmanaged<CFError>?
        guard let sac = SecAccessControlCreateWithFlags(nil,
                                                        kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
                                                        [.biometryCurrentSet],
                                                        &error) else {
            throw error!.takeRetainedValue() as Error
        }

        let add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: vmkService,
            kSecAttrAccount as String: vmkAccount,
            kSecUseDataProtectionKeychain as String: true,
            kSecAttrAccessControl as String: sac,
            kSecValueData as String: vmk
        ]
        let status = SecItemAdd(add as CFDictionary, nil)
        guard status == errSecSuccess else { throw BiometryError.keychain(status) }
    }

    func loadVMKWithBiometry(context: LAContext) throws -> Data {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: vmkService,
            kSecAttrAccount as String: vmkAccount,
            kSecUseAuthenticationContext as String: context,
            kSecReturnData as String: true,
            kSecUseDataProtectionKeychain as String: true
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status != errSecItemNotFound else { throw BiometryError.notFound }
        guard status == errSecSuccess, let data = item as? Data else {
            throw BiometryError.keychain(status)
        }
        return data
    }

    // MARK: - Biometrics flow used by UI (UnlockView)
    func unlockWithBiometrics(completion: @escaping (Result<Data, Error>) -> Void) {
        let ctx = LAContext()
        ctx.localizedCancelTitle = "Cancelar"
        ctx.localizedFallbackTitle = "Usar Código"

        var err: NSError?
        // Use policy that allows passcode fallback (more reliable for lockout/no enrollment)
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
            let message = KeychainServiceStub.describeLAError(err)
            DispatchQueue.main.async { completion(.failure(BiometryError.unavailable(message))) }
            return
        }

        let reason = "Autentique-se para desbloquear seu cofre."
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { [weak self] ok, evalErr in
            guard let self else {
                DispatchQueue.main.async { completion(.failure(BiometryError.failed("context deallocated"))) }
                return
            }
            if ok {
                do {
                    let vmk = try self.loadVMKWithBiometry(context: ctx)
                    DispatchQueue.main.async { completion(.success(vmk)) }
                } catch {
                    DispatchQueue.main.async { completion(.failure(error)) }
                }
            } else {
                let message = KeychainServiceStub.describeLAError(evalErr)
                DispatchQueue.main.async { completion(.failure(BiometryError.failed(message))) }
            }
        }
    }

    // MARK: - Passphrase verifier (existing behavior)
    func savePassphraseVerifier(_ data: Data) -> Bool {
        defaults.set(data, forKey: verifierKey)
        return defaults.synchronize()
    }

    func loadPassphraseVerifier() -> Data? {
        return defaults.data(forKey: verifierKey)
    }
}
