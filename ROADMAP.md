# Roadmap

This roadmap is directional. Security milestones require review before stable release.

## Phase 0 — Project foundation
- [x] Public repository, documentation, and security policy
- [x] Flutter application scaffold and CI

## Phase 1 — Local encrypted vault foundation
- [x] Master password setup and unlock
- [x] Argon2id key derivation and AES-256-GCM authenticated encryption
- [x] Encrypted local persistence
- [x] Basic login create, view, delete, search, and favorites
- [ ] Vault format migration and key hierarchy review
- [ ] Independent cryptographic and threat-model review

## Phase 2 — Password manager essentials
- [ ] Edit entries and add categories
- [ ] Secure notes, identities, and payment cards
- [ ] Password history and strength feedback
- [ ] Clipboard clearing and inactivity auto-lock

## Phase 3 — Recovery and platform integration
- [ ] Encrypted backup and restore
- [ ] Biometric unlock backed by platform secure storage
- [ ] Android Autofill integration
- [ ] TOTP support

## Phase 4 — Release readiness
- [ ] Dependency and license audit
- [ ] External security assessment
- [ ] Reproducible, signed release builds
- [ ] Accessibility and cross-platform testing
- [ ] Stable 1.0 only after security and recovery criteria are met

## Version direction
- `0.0.1` — first UI demo
- `0.0.2` — encrypted local vault foundation
- `0.1.0` — complete local vault item management
- `0.2.0` — auto-lock, clipboard handling, and security hardening
- `0.3.0` — encrypted backup and recovery
- `0.4.0` — biometrics and Android Autofill
- `1.0.0` — stable release after independent security review
