# Independent Security Review — Preparation Checklist

**Status: Not yet independently reviewed.**

This document defines the scope for an external security assessment. It is not an audit report, certification, penetration-test result, or claim that the listed areas are secure.

## Review scope

- [ ] Threat model and security boundaries, including local-only storage assumptions
- [ ] Argon2id parameters, salt handling, key lifetime, and master-password handling
- [ ] AES-256-GCM nonce generation, authenticated envelope validation, and error handling
- [ ] Encrypted backup format, password-based key derivation, restore validation, and tamper rejection
- [ ] Recovery behavior, replacement semantics, and biometric-key invalidation
- [ ] Android Keystore integration and biometric authentication lifecycle
- [ ] Android Autofill credential disclosure and authentication gating
- [ ] TOTP secret storage, provisioning URI parsing, and QR scanning
- [ ] Clipboard handling, inactivity locking, and app lifecycle transitions
- [ ] Dependency, build workflow, release artifact, and supply-chain review
- [ ] Android device testing across supported OS versions and backup/restore edge cases

## Required evidence before calling the review complete

1. A named independent reviewer or security firm with relevant application-cryptography experience.
2. A written threat model and review methodology.
3. Reproducible test steps and findings with severity, impact, and affected versions.
4. A remediation record for every accepted finding.
5. A follow-up verification of fixes and a dated final report.

## Current known limitations

- 2Password has not received an independent security audit.
- Backup and recovery have automated tests, but physical-device testing is still required.
- The app is early-access software; do not rely on it as the only copy of irreplaceable credentials.
- A lost master password can only be recovered when a valid encrypted backup and its separate backup password are available. 2Password cannot recover a lost backup password.

## Review status

**Pending external reviewer.** Do not change this status to complete based only on automated tests, code review by the project maintainer, or AI-assisted review.
