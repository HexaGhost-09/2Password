# Roadmap

Only unfinished work is listed. Completed features are intentionally omitted.

## v0.1.5 — verification

- [ ] Verify Home Trash shortcut and live deleted-item count
- [ ] Verify recent security-notification preview and notification-centre navigation
- [ ] Verify encrypted backup recovery before first vault creation
- [ ] Verify CSV import/export with common password-manager headers
- [ ] Verify JSON import/export, including nested login records
- [ ] Verify ZIP archive import/export and size-limit handling
- [ ] Verify malformed imports leave the vault unchanged
- [ ] Confirm existing v0.1.4 vaults remain compatible
- [ ] Complete Android physical-device file-picker and recovery tests

## v0.2.0 — local-first improvements

- [ ] Password history
- [ ] Password strength feedback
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
