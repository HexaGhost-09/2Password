# Roadmap

## v0.1.5 — Home, recovery, and portable data

- [ ] Verify Trash shortcut and deleted-item count on Home
- [ ] Verify recent notification preview and full notification centre navigation
- [ ] Verify encrypted backup recovery on first launch before vault creation
- [ ] Verify CSV import/export and common password-manager headers
- [ ] Verify JSON import/export and malformed-file rejection
- [ ] Verify ZIP import/export and archive integrity
- [ ] Confirm imports append without replacing existing vault records
- [ ] Confirm existing encrypted vaults remain compatible
- [ ] Complete regression review and physical-device testing
- [ ] Verify release workflow build-time improvements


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
