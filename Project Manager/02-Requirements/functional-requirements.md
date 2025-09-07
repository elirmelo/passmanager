# Functional Requirements

## FR‑1 Vault & Items
- Create, read, update, delete items (Login, Secure Note, Card, Identity).
- Grouping via folders/tags; global search with local indexing.

## FR‑2 Security & Crypto
- Client‑side encryption AES‑256‑GCM; keys derived with Argon2id (memory‑hard).
- Unique per‑vault salt; per‑item data keys; key wrapping with vault master key.
- Optional biometric unlock (FaceID/TouchID, Android BiometricPrompt); keys remain hardware‑protected.

## FR‑3 Sync
- Encrypted delta sync; conflict resolution via CRDT or last‑writer‑wins with merge prompts.
- Device trust management: list/rename/revoke devices.

## FR‑4 Autofill
- System autofill providers on iOS/Android.
- Browser extensions with content scripts and native app bridge.

## FR‑5 Import/Export
- Import from CSV/JSON/1PIF; guided mapping; local‑only staging.
- Encrypted export (.lockbox.enc) with passphrase confirmation.

## FR‑6 Recovery
- Recovery kit PDF/QR containing encrypted seed and public parameters.
- Optional recovery contact using public‑key wrapping; threshold‑based unlock (e.g., 2‑of‑3 factors).

## FR‑7 Breach Check (Opt‑in)
- k‑anonymity API for password hash prefixes; never uploads plaintext secrets.

## FR‑8 Audit & Activity
- Local audit log (unlock, share, device add/remove).
- Weak/reused/old password reports.
