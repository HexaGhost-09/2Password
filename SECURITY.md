# Security Policy

## Current security status

2Password is early-access software. The Android app has a working local encrypted vault using Argon2id key derivation and AES-256-GCM authenticated encryption. Core vault flows and storage-failure behavior have automated regression coverage, and the v0.0.7 device checklist was reported as passing.

**There has been no independent security audit or external cryptographic review.** Do not use 2Password as the only copy of irreplaceable credentials. The master password is not stored; if it is lost, the vault cannot currently be recovered. Encrypted backup and restore are not available.

Biometric unlock requires a fresh Android system biometric challenge before the app reads the derived vault key from separate Android Keystore-backed encrypted storage. The master password is never stored. If biometric authentication is unavailable or the stored key becomes invalid, the master-password unlock remains the recovery path.

Autofill datasets are supplied only after the user unlocks the encrypted vault. Android controls which application receives the selected dataset. The current release does not save new credentials submitted by other apps.

TOTP seeds are stored inside the AES-256-GCM encrypted vault and are not stored in a separate plaintext preference.

Clipboard clearing is best-effort. Android versions and clipboard providers may restrict clipboard inspection, and a force-stopped process cannot run a timer until the app is opened again.

## Reporting a vulnerability

Please do not report exploitable vulnerabilities in public issues.

Use GitHub's **Report a vulnerability** option in the repository's Security tab to submit a private report. Include a clear description and impact, reproduction steps or a safe proof of concept, affected commit/version/platform, and suggested mitigation.

Do not include real passwords, tokens, private keys, or personal data.

## Response expectations

We will acknowledge reports as soon as reasonably possible, investigate, coordinate a fix, and publish an advisory when appropriate. Please allow time for a fix before public disclosure.

## Security design requirements

- No custom cryptographic algorithms.
- Authenticated encryption and reviewed key derivation.
- Unique random salts and nonces where required by the selected construction.
- No plaintext secrets in logs, telemetry, crash reports, or exported diagnostic bundles.
- Explicit vault locking, memory-handling, backup, and recovery behavior.
- Dependency review and security-focused tests before stable release.


## Backup and recovery

Encrypted backup files use a separate user-supplied password, Argon2id key derivation, and AES-256-GCM authenticated encryption. The backup password is not stored by the app. A backup is only useful if both the file and its password are kept safe and available.

Restoring into an unlocked vault replaces its current records after confirmation. The unlock-screen recovery path decrypts the backup first, then encrypts the recovered records under a newly chosen master password. Recovery disables the old device-bound biometric key before writing the replacement vault.

Do not upload backups to untrusted services or share the backup password with the backup file. Keep at least one copy in a separate, trusted location.

