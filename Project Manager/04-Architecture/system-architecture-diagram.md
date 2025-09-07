# System Architecture (Textual Overview)

## Client
- Mobile apps (iOS/Android) implement: UI, local database (SQLCipher or Room/Realm + encryption), crypto layer, sync engine, autofill providers.
- Browser extensions communicate with a native helper (where required) using a secure channel.

## Crypto Layer
- Master Key derived from passphrase using Argon2id (tuned for device class).
- Per‑item Data Keys; AES‑256‑GCM for content; HKDF for subkeys (auth/tagging).
- Key wrapping for shares (X25519 + XChaCha20‑Poly1305 as alternative).

## Sync Service (E2EE)
- Stores only encrypted blobs + metadata (version, counters). No plaintext or key material.
- Auth via device keys; rate‑limited endpoints; opaque identifiers.
- Optional push notifications for delta availability.

## Telemetry
- Strictly opt‑in, privacy‑preserving. No event contains secrets or domains.
