# Testing Plan

## Test Types
- Unit tests for crypto wrappers (vectors), vault CRUD, generator.
- Integration tests for sync (multi‑device), conflict resolution.
- UI tests for autofill flows on major apps/sites.
- Security tests: tamper detection, replay, corrupted blobs.
- Accessibility tests: VoiceOver/TalkBack, Dynamic Type.

## Test Matrix
- iOS 16–18 devices (A‑series/M‑series); Android 9–15 (mid/low/high tiers).
- Browsers: latest two majors for Chrome/Firefox/Edge/Safari.

## Tooling
- XCTest, JUnit, Espresso/XCUITest; OWASP MASVS guidance; dependency checks.
