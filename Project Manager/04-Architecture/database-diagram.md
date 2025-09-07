# Database Diagram (Logical)

- `vault_meta` (id, created_at, kdf_params, salt, device_id)
- `items` (id, type, title, url, username, notes_enc, data_enc, tags_json, updated_at, created_at)
- `shares` (item_id, recipient_pubkey, wrapped_key, created_at)
- `devices` (device_id, name, added_at, revoked_at)
- `audit_log` (ts, event_type, payload_enc)

Notes:
- Sensitive columns stored as ciphertext blobs; minimal plaintext indexing (e.g., normalized domain for search if tokenized locally).
- Full‑text search index built locally on decrypted projections in memory or via encrypted search techniques (future).
