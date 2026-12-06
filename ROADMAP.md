# Roadmap

This roadmap is directional. Milestones may change as design and security reviews progress.

## Phase 0 — Project foundation
- [x] Public repository and project identity
- [x] Initial documentation and security policy
- [x] Contribution templates and GitHub automation
- [ ] Confirm platform scope and product requirements
- [ ] Finalize threat model and cryptographic design

## Phase 1 — Application foundation
- [x] Flutter application scaffold and design system (demo foundation)
- [x] Navigation and dark/light themes
- [ ] Production local persistence layer and migration strategy
- [x] Initial widget tests and CI analysis

## Phase 2 — Secure vault
- [ ] Master password setup and unlock flow
- [ ] Reviewed password KDF and authenticated encryption integration
- [ ] Key hierarchy, vault format, and versioning
- [ ] Locking, inactivity timeout, and sensitive-data handling
- [ ] Security-focused tests and threat-model review

## Phase 3 — Password manager essentials
- [ ] Create, edit, view, and delete encrypted vault items
- [ ] Logins, secure notes, identities, and payment cards
- [ ] Search, tags, favorites, and password generator
- [ ] Password history and strength feedback

## Phase 4 — Recovery and platform integration
- [ ] Encrypted backup and restore
- [ ] Biometric unlock backed by platform secure storage
- [ ] Android Autofill integration
- [ ] iOS AutoFill integration, subject to platform scope
- [ ] TOTP support and clipboard clearing

## Phase 5 — Release readiness
- [ ] Dependency and license audit
- [ ] Threat-model review and external security assessment
- [ ] Reproducible release builds and signed artifacts
- [ ] Accessibility and cross-platform testing
- [ ] Stable 1.0 release only after security and recovery criteria are met

## Version direction
- `0.0.1` — first UI demo
- `0.1.0` — application foundation
- `0.2.0` — vault unlock and encryption foundation
- `0.3.0` — vault item management
- `0.4.0` — organization, search, and favorites
- `0.5.0` — password generator and health checks
- `0.6.0` — biometrics and auto-lock
- `0.7.0` — encrypted backup and restore
- `0.8.0` — autofill and TOTP
- `0.9.0` — hardening and release candidates
- `1.0.0` — stable release after security review
