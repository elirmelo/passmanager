# Non‑Functional Requirements

## Security
- Zero‑knowledge design; audited open crypto spec.
- Hardware‑backed key storage (iOS Secure Enclave/Keychain; Android StrongBox/Keystore) when available.
- Secure memory handling, constant‑time crypto ops where feasible.

## Performance
- App cold start < 2.0 s; unlock < 400 ms median.
- Search results within 150 ms for 2k items on mid‑range devices.

## Reliability
- Sync resilient to network loss; eventual consistency within 60 s of connectivity.
- No data loss on unexpected termination; WAL journaling for local DB.

## Usability & Accessibility
- WCAG 2.1 AA; Dynamic Type; VoiceOver/TalkBack compatibility.

## Compliance (Guidance)
- GDPR/CCPA principles (data minimization, portability via encrypted export).
- No analytics on vault content; metrics are client‑side and anonymized.

## Platform
- iOS 16+/Android 9+; desktop extensions for latest two major browser versions.
