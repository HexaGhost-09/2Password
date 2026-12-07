# Roadmap

Only unfinished work is listed below. Completed features are intentionally omitted.

## v0.1.4 — Website field and security centre

- [ ] Verify website URL create/edit/display on Android
- [ ] Verify Password Monitor scan for duplicate, short, and common weak passwords
- [ ] Verify notification centre security alerts and manual GitHub update check
- [ ] Confirm existing v0.1.3 vaults open without migration or data loss

## v0.2.0 — Local-first improvements

- [ ] Password history
- [ ] Password strength feedback
- [ ] Safe import/export using a documented format
- [ ] Autofill save flow for newly created credentials
- [ ] Accessibility and compact-screen testing

## Passkeys — deferred by local-only architecture

- [ ] Revisit interoperable WebAuthn/passkey support only if a trusted relying-party verification service and verified domain association are approved
- [ ] Do not present locally stored key material or device biometrics as website passkey support

## Release readiness

- [ ] Independent cryptographic and threat-model review
- [ ] Dependency and license audit
- [ ] Reproducible, signed release builds
- [ ] Resolve all findings from external review
- [ ] Stable 1.0 only after security and recovery criteria are met
