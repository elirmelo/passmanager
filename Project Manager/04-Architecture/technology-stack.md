# Technology Stack

## Mobile
- iOS: Swift/SwiftUI, Keychain + Secure Enclave, CryptoKit.
- Android: Kotlin/Jetpack Compose (or Views), Android Keystore/StrongBox, SQLCipher/Room.

## Desktop Extensions
- TypeScript, WebExtensions API, native host bridge where needed.

## Crypto
- Argon2id (libsodium or platform‑native where available).
- AES‑256‑GCM / XChaCha20‑Poly1305; X25519 for key exchange; Ed25519 for signatures.

## Backend (Sync)
- Minimal Node/Go service with object storage (S3‑compatible). No plaintext handling.
- Queue for push notifications; rate limiting and DoS protections.

## QA & Tooling
- Unit/UI tests (XCTest/JUnit), static analysis (SwiftLint/Detekt), dependency review.
