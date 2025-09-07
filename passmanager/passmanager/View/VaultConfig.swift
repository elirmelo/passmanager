//
//  VaultConfig.swift
//  passmanager
//
//  Created by Elir da Silva Melo on 9/4/25.
//

import Foundation

/// Simple helper to track whether a vault has been initialized.
/// Stores a flag in UserDefaults. Make sure to call `markInitialized()`
/// only after the vault and keys have been successfully created/persisted.
struct VaultConfig {
    private static let key = "VaultInitialized"

    /// Returns true if a vault has been initialized on this device.
    static var isInitialized: Bool {
        UserDefaults.standard.bool(forKey: key)
    }

    /// Marks the vault as initialized (should be called after creation succeeds).
    static func markInitialized() {
        UserDefaults.standard.set(true, forKey: key)
    }

    /// Resets the initialization flag (useful for development or when clearing the vault).
    static func reset() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
