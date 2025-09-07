# Project Brief — LockBox (Working Title)

## Purpose
LockBox is a cross‑platform password manager designed to help individuals and small teams securely store, organize, and auto‑fill credentials and sensitive notes without forgetting them. The app emphasizes privacy-by-design, zero‑knowledge encryption, and frictionless daily use.

## Target Audience
- Everyday users who reuse/forget passwords and want better security hygiene.
- Freelancers and small teams needing a lightweight, share‑with‑trust approach.
- Privacy‑conscious users who prefer end‑to‑end encryption and transparent, local-first control.

## Problem to Solve
- Forgotten passwords and insecure reuse across sites.
- Storing credentials in browsers/notes without strong encryption.
- Friction during logins on mobile and desktop.
- Lack of clear recovery paths when devices are lost.

## Value Proposition
- Zero‑knowledge: all vault contents encrypted client‑side (AES‑256‑GCM) with keys derived from a master passphrase (Argon2id).
- Seamless autofill on iOS/Android; desktop browser extensions for Chrome, Edge, Firefox, Safari.
- Secure sharing using per‑item keys wrapped by recipient public keys.
- Encrypted cloud sync with offline‑first local vaults.
- Built‑in password generator and breach checks (opt‑in via anonymized k‑anonymity).

## Success Metrics (MVP → v1.0)
- Onboarding to a working vault in < 90 seconds.
- ≥ 90% successful autofill attempts.
- App crash rate < 0.3% per DAU.
- Median unlock time < 400 ms on modern devices.
- Day‑30 retention ≥ 35% for new cohorts.
