# Roadmap

Only unfinished work is listed. Completed features are intentionally omitted.

## v0.1.6 — verification and release hardening

- [ ] Verify password history persistence, encryption, and 10-entry retention
- [ ] Verify strength feedback for common, repeated, short, and long passwords
- [ ] Verify Android Autofill save request review and cancel paths on a physical device
- [ ] Verify exact verified-domain and trusted-package matching on Android 10+
- [ ] Complete TalkBack, text-scaling, keyboard-navigation, and compact-screen testing
- [ ] Review the generated transitive dependency license inventory
- [ ] Verify GPLv3/AGPLv3 notices and corresponding-source obligations
- [ ] Configure a persistent signing keystore and protect an offline backup
- [ ] Verify release signature, SHA-256 checksum, pinned Flutter toolchain, and dependency lockfile
- [ ] Obtain an independent cryptographic and threat-model assessment

## Passkeys — deferred by local-only architecture

- [ ] Revisit interoperable WebAuthn/passkey support only if a trusted relying-party verification service and verified domain association are approved
- [ ] Do not present locally stored key material or device biometrics as website passkey support

## Stable 1.0 release readiness

- [ ] Independent security review completed and findings resolved or formally accepted
- [ ] Reproducible build verification from a clean runner
- [ ] Signed release process and recovery procedure tested
- [ ] Dependency licenses and attribution reviewed
- [ ] Physical-device regression suite completed
