# Scope Definition (MVP)

## In Scope
- Local encrypted vault with client‑side Argon2id + AES‑256‑GCM.
- Cross‑device sync using end‑to‑end encrypted blobs.
- Item types: Login, Secure Note, Payment Card, Identity.
- Password generator; autofill on iOS/Android; browser extensions.
- Import from CSV/JSON and common managers; encrypted export.
- Recovery kit & optional recovery contact (escrow public‑key flow).

## Out of Scope (MVP)
- Self‑hosted sync server (documented for later).
- Enterprise SSO/SCIM, large org policy controls.
- Built‑in TOTP generator (planned for v1.x).

## Assumptions
- Zero‑knowledge: servers never see plaintext or master secrets.
- Users accept that losing master passphrase + recovery factors means data is unrecoverable.
