# Changelog

All notable project changes will be documented here.
This project follows [Semantic Versioning](https://semver.org/).

## [0.0.2] - 2026-12-06

### Added
- Master-password setup and unlock flow.
- Argon2id key derivation and AES-256-GCM authenticated encryption.
- Encrypted local vault persistence through secure storage.
- Create, view, search, favorite, and delete login entries.
- Password generator with configurable options.
- Manual vault lock.
- Android application ID `two.password.app` and display name `2Password`.
- Backend persistence and unlock tests.

### Security
- Master password is not persisted; the encryption key is held only while unlocked.
- Vault data is authenticated and encrypted before storage.
- This implementation has not received an independent security audit. Backup, recovery, inactivity lock, and clipboard clearing remain future work.

## [0.0.1] - 2026-12-06

### Added
- First Flutter UI demo and Android release automation.
- Demo vault dashboard and password generator preview.

### Security
- UI-only demo; no encrypted vault or persistent credential storage.
