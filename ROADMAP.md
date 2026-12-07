# Roadmap

This roadmap is directional. Security milestones require independent review before a stable 1.0 release.

## Phase 0 — Project foundation
- [x] Public repository, documentation, and security policy
- [x] Flutter application scaffold and CI

## Phase 1 — Local encrypted vault foundation
- [x] Master-password setup and unlock
- [x] Argon2id key derivation and AES-256-GCM authenticated encryption
- [x] Encrypted local persistence
- [x] Login create, view, edit, delete, search, favorites, and categories
- [x] Vault locking and inactivity auto-lock
- [x] Timed clipboard clearing (best-effort on Android)
- [x] Roll back in-memory changes when encrypted storage writes fail
- [x] Validate encrypted vault format and cryptographic metadata
- [ ] Independent cryptographic and threat-model review

## Phase 2 — Password manager essentials
- [ ] Secure notes, identities, and payment cards
- [ ] Password history and strength feedback
- [ ] Import/export with a documented, safe format
- [ ] Accessibility and broader device-size testing

## Phase 3 — Platform integration (v0.0.9)
- [x] Android biometric unlock with a fresh system challenge and Android Keystore-encrypted key storage
- [x] Android Autofill service with vault authentication before credential disclosure (saving new credentials is future work)
- [x] TOTP authenticator support with encrypted secret storage and RFC 6238-compatible codes

## Phase 4 — Updates and authenticator (v0.1.0)
- [x] In-app GitHub latest-release checker
- [x] Download and launch Android APK package installer
- [x] Dedicated authenticator collection inside encrypted vault
- [x] Scan standard TOTP `otpauth://` QR codes

## Phase 5 — Backup and recovery (v0.1.1)
- [x] Encrypted backup and restore with a separate backup password
- [x] Recovery workflow using a backup file and a new master password

## Phase 6 — Release readiness
- [ ] Dependency and license audit
- [ ] Independent security review by an external reviewer
- [ ] Reproducible, signed release builds
- [ ] Accessibility and cross-platform testing
- [ ] Stable 1.0 only after security and recovery criteria are met

## Version direction
- `0.0.1` — first UI demo
- `0.0.2` — encrypted local vault foundation
- `0.0.5` — everyday vault usability
- `0.0.7` — verified core app behavior
- `0.0.8` — vault write reliability and envelope validation
- `0.0.9` — Android biometric unlock, Autofill filling, and TOTP
- `0.1.0` — GitHub update checker, APK installer, and standalone QR-scannable authenticator
- `0.1.1` — encrypted backup, restore, recovery, and home navigation cleanup
- `0.2.0` — expanded local vault item types and import/export
- `0.3.0` — expanded platform integration and usability
- `1.0.0` — stable release after independent security review
