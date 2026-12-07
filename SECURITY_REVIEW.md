# Security Review

**Status: Pending independent review**

This document tracks the external security assessment of 2Password. It is not an audit report, certification, penetration-test result, or declaration that the application is vulnerability-free.

## Implemented security controls

The application currently includes:

- Argon2id-based master-password key derivation.
- AES-256-GCM authenticated encryption for vault data.
- Android secure storage for protected vault key material.
- Biometric-gated access to the protected vault key.
- Encrypted backup and restore using a separate backup password.
- TOTP secret storage inside the encrypted vault.
- Autofill access gated by vault unlock.
- Automated regression coverage for core vault and backup flows.

These controls describe implemented functionality; their presence alone does not establish that the implementation is free from vulnerabilities.

## External review scope

An independent reviewer should assess the actual implementation, including:

- Cryptographic design, Argon2id parameters, salt and nonce handling, and key lifecycle.
- Vault encryption, envelope validation, tamper rejection, and failure handling.
- Backup encryption, restore validation, and recovery behavior.
- CSV, JSON, and ZIP parsing/export, plaintext file handling, and import transaction safety.
- Android Keystore and biometric authentication lifecycle.
- Autofill disclosure boundaries and authentication gating.
- TOTP provisioning URI parsing and QR scanning.
- Clipboard handling, inactivity locking, and Android lifecycle transitions.
- Dependencies, build workflow, release artifacts, and supply-chain risks.

## Completion criteria

Mark this review complete only after all of the following are available:

1. A named independent reviewer or security firm with relevant application-security and cryptography experience.
2. A written assessment with methodology, scope, date, and affected version or commit.
3. Findings documented with severity, impact, and reproduction details.
4. Remediation decisions and fixes recorded for accepted findings.
5. Follow-up verification and a final report.

## Known limitations

- No independent security audit or external cryptographic review has been completed.
- Clipboard clearing is best-effort and depends on Android behavior.
- Losing the master password is recoverable only with a valid encrypted backup and its separate backup password.
- Automated tests do not replace physical-device testing or independent review.

**Review remains pending until an independent assessment and follow-up verification are completed.**
