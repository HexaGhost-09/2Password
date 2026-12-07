<div align="center">

<img src="assets/branding/2password-icon.svg" alt="2Password logo" width="132" />

# 2Password

### Your passwords. Your device. Your control.

A free and open-source, local-first password manager built with Flutter.

[![Latest release](https://img.shields.io/github/v/release/HexaGhost-09/2Password?style=flat-square&color=B7F36B&label=release)](https://github.com/HexaGhost-09/2Password/releases/latest)
[![Stars](https://img.shields.io/github/stars/HexaGhost-09/2Password?style=flat-square&color=B7F36B&label=stars)](https://github.com/HexaGhost-09/2Password/stargazers)
[![License](https://img.shields.io/github/license/HexaGhost-09/2Password?style=flat-square&color=B7F36B)](LICENSE)
[![CI](https://img.shields.io/github/actions/workflow/status/HexaGhost-09/2Password/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/HexaGhost-09/2Password/actions/workflows/ci.yml)
[![Downloads](https://img.shields.io/github/downloads/HexaGhost-09/2Password/total?style=flat-square&color=B7F36B&label=downloads)](https://github.com/HexaGhost-09/2Password/releases)

<br />

<a href="https://github.com/HexaGhost-09/2Password/releases/latest">
  <img src="https://img.shields.io/badge/GET%20IT%20ON-GITHUB-10150C?style=for-the-badge&logo=github&logoColor=B7F36B&labelColor=B7F36B&color=10150C" alt="Get it on GitHub" />
</a>
<a href="https://github.com/HexaGhost-09/2Password">
  <img src="https://img.shields.io/badge/VIEW-SOURCE-10150C?style=for-the-badge&logo=github&logoColor=white&labelColor=30382A&color=10150C" alt="View source code" />
</a>

**Latest version: [v0.1.1](https://github.com/HexaGhost-09/2Password/releases/tag/v0.1.1)** · Android APK

</div>

---

> [!IMPORTANT]
> **Early access software.** v0.1.1 adds encrypted backup and recovery to the encrypted-vault core. The 19-item device checklist covered earlier vault functionality; the QR scanner, APK updater, and backup/restore flows still require physical-device verification. The project has not received an independent security audit. Do not use it as the only storage location for irreplaceable credentials. Read the [security status](#security-status) before use.

## ✦ What is 2Password?

2Password is a local-first password manager. Your vault is encrypted on your device; there is no account requirement, cloud sync service, or remote backend.

The app uses a clean, dark interface with a lime-green identity and focuses on keeping the core experience simple. Settings includes a GitHub release checker that can download and hand the official Android APK to the system installer.

## Features

| Feature | Status |
|---|---|
| Master-password setup and unlock | <img src="https://img.shields.io/badge/READY-B7F36B?style=flat-square&labelColor=10150C" alt="Ready" /> |
| Argon2id key derivation | <img src="https://img.shields.io/badge/READY-B7F36B?style=flat-square&labelColor=10150C" alt="Ready" /> |
| AES-256-GCM authenticated encryption | <img src="https://img.shields.io/badge/READY-B7F36B?style=flat-square&labelColor=10150C" alt="Ready" /> |
| Encrypted local vault persistence | <img src="https://img.shields.io/badge/READY-B7F36B?style=flat-square&labelColor=10150C" alt="Ready" /> |
| Create, view, edit, search and delete logins | <img src="https://img.shields.io/badge/READY-B7F36B?style=flat-square&labelColor=10150C" alt="Ready" /> |
| Categories and category filters | <img src="https://img.shields.io/badge/READY-B7F36B?style=flat-square&labelColor=10150C" alt="Ready" /> |
| Inactivity auto-lock | <img src="https://img.shields.io/badge/READY-B7F36B?style=flat-square&labelColor=10150C" alt="Ready" /> |
| Timed clipboard clearing | <img src="https://img.shields.io/badge/READY-B7F36B?style=flat-square&labelColor=10150C" alt="Ready" /> |
| Favorites | <img src="https://img.shields.io/badge/READY-B7F36B?style=flat-square&labelColor=10150C" alt="Ready" /> |
| Password generator with four independent character groups | <img src="https://img.shields.io/badge/READY-B7F36B?style=flat-square&labelColor=10150C" alt="Ready" /> |
| Save-failure rollback and vault metadata validation | <img src="https://img.shields.io/badge/IMPLEMENTED-B7F36B?style=flat-square&labelColor=10150C" alt="Implemented" /> |
| Android biometric unlock with Keystore-encrypted key storage | <img src="https://img.shields.io/badge/IMPLEMENTED-B7F36B?style=flat-square&labelColor=10150C" alt="Implemented" /> |
| Android Autofill after vault authentication | <img src="https://img.shields.io/badge/IMPLEMENTED-B7F36B?style=flat-square&labelColor=10150C" alt="Implemented" /> |
| Standalone TOTP authenticator with encrypted storage and QR scanning | <img src="https://img.shields.io/badge/IMPLEMENTED-B7F36B?style=flat-square&labelColor=10150C" alt="Implemented" /> |
| In-app GitHub release checker and APK download/install flow | <img src="https://img.shields.io/badge/IMPLEMENTED-B7F36B?style=flat-square&labelColor=10150C" alt="Implemented" /> |
| Encrypted backup and restore with a separate backup password | <img src="https://img.shields.io/badge/IMPLEMENTED-B7F36B?style=flat-square&labelColor=10150C" alt="Implemented" /> |
| Unlock-screen recovery with a new master password | <img src="https://img.shields.io/badge/IMPLEMENTED-B7F36B?style=flat-square&labelColor=10150C" alt="Implemented" /> |
| Independent security review | <img src="https://img.shields.io/badge/PENDING-FFB86B?style=flat-square&labelColor=10150C" alt="Pending external review" /> |
| Manual vault lock | <img src="https://img.shields.io/badge/READY-B7F36B?style=flat-square&labelColor=10150C" alt="Ready" /> |

The v0.0.7 device checklist passed all 19 tested items. v0.0.8 hardened vault write reliability and metadata validation. v0.0.9 added biometric unlock, Autofill filling, and TOTP support. v0.1.0 added the in-app GitHub release checker and separate QR-scannable authenticator. v0.1.1 adds encrypted backup, restore, and a recovery path for a lost master password. The new flows still require physical-device verification.

## Release roadmap

A lightweight sprint-style view of the project. These are feature milestones, not dated delivery promises.

<details open>
<summary><strong>Milestone 01 — Encrypted vault foundation</strong> · v0.0.2–v0.0.4</summary>

- [x] Master-password setup and unlock
- [x] Argon2id key derivation
- [x] AES-256-GCM encryption
- [x] Encrypted local persistence
- [x] Login entry creation, viewing and deletion
- [x] Search and favorites
- [x] Password generator
- [x] Official 2Password launcher branding
</details>

<details>
<summary><strong>Milestone 02 — Everyday usability</strong> · v0.0.5</summary>

- [x] Edit existing login entries
- [x] Create custom categories and filter the vault by category
- [x] Auto-lock after 5 minutes of inactivity, including elapsed background time checked on resume
- [x] Clear copied passwords after 30 seconds when supported by the platform
- [x] Improve accessibility labels and editing UI
</details>

<details>
<summary><strong>Milestone 03 — Platform integration</strong> · v0.0.9</summary>

- [x] Android Keystore-backed biometric unlock (device verification pending)
- [x] Android Autofill with vault authentication (device verification pending)
- [x] TOTP authenticator with encrypted Base32 secrets and RFC 6238 codes
</details>

<details>
<summary><strong>Milestone 04 — Updates and authenticator</strong> · v0.1.0</summary>

- [x] Check GitHub Releases from Settings
- [x] Download and launch the Android APK installer
- [x] Store authenticator accounts separately from login entries
- [x] Scan standard otpauth TOTP QR codes
</details>

<details>
<summary><strong>Milestone 05 — Backup and review</strong> · v0.1.1</summary>

- [x] Encrypted backup and restore with a separate backup password
- [x] Restore into an unlocked vault
- [x] Recover from the unlock screen using a backup and new master password
- [ ] Independent security review by an external reviewer
</details>

## ⭐ Star history

If you find 2Password useful, consider giving the project a star. It helps others discover the project.

<div align="center">
  <a href="https://star-history.com/#HexaGhost-09/2Password&Date">
    <img src="https://api.star-history.com/svg?repos=HexaGhost-09/2Password&type=Date" alt="2Password GitHub star history chart" width="700" />
  </a>
</div>

## Download

<div align="center">

<a href="https://github.com/HexaGhost-09/2Password/releases/latest">
  <img src="https://img.shields.io/badge/⬇%20DOWNLOAD%20ANDROID%20APK-v0.1.1-B7F36B?style=for-the-badge&labelColor=10150C" alt="Download 2Password for Android" />
</a>

**[Open all releases](https://github.com/HexaGhost-09/2Password/releases)** · **[View release notes](CHANGELOG.md)**

</div>

Install the APK from GitHub Releases. Android may ask you to allow installation from your browser or file manager.

## Build from source

Requirements: Flutter stable and the Android SDK.

```bash
git clone https://github.com/HexaGhost-09/2Password.git
cd 2Password
flutter pub get
flutter run
```

## Security status

The current implementation uses:

- **Argon2id** for master-password-based key derivation (19 MiB memory, 2 iterations, parallelism 1).
- **AES-256-GCM** for authenticated encryption, with a fresh nonce for each save.
- **flutter_secure_storage** for storing the encrypted vault envelope using Android secure-storage facilities.

Important limitations:

- No independent security audit has been performed.
- The master password is not stored. If it is lost, the vault cannot currently be recovered.
- Encrypted backup and recovery are available in v0.1.1. Keep the backup file and its separate password in trusted locations; losing either prevents recovery.
- Clipboard clearing is best-effort: some Android versions or clipboard providers may restrict clipboard reads, so clearing cannot be guaranteed. Expiry is checked again when the app resumes; a force-stopped process cannot execute a timer while stopped.
- Android biometric unlock requires a fresh system biometric challenge before reading the derived vault key from Android Keystore-backed encrypted storage. The master password is never stored.
- Android Autofill returns saved login datasets only after the vault is unlocked. The user must enable 2Password in Android Autofill settings. Saving new credentials from other apps is not included in this release.
- TOTP secrets are stored as part of the encrypted vault. The authenticator uses RFC 6238 with SHA-1, six digits, and a 30-second period by default. Authenticator seeds are stored in a dedicated collection inside the encrypted vault, separate from login records. QR scanning accepts standard `otpauth://totp/` provisioning URIs.
- The in-app updater checks the latest stable GitHub Release and installs the published Android APK through Android's package installer. Android may require the user to allow 2Password to install unknown apps.

Please read [SECURITY.md](SECURITY.md) before reporting or relying on security claims. Never reuse a weak master password.

## Contributing

Issues, bug reports and thoughtful contributions are welcome.

- [Open an issue](https://github.com/HexaGhost-09/2Password/issues)
- [Read the contributing guide](CONTRIBUTING.md)
- [View the roadmap](ROADMAP.md)

## Project details

| | |
|---|---|
| App name | 2Password |
| Current release | [v0.1.1](https://github.com/HexaGhost-09/2Password/releases/tag/v0.1.1) |
| Platform | Android |
| Application ID | `com.two.password.app` |
| License | [GNU GPL v3.0](LICENSE) |
| Source | [GitHub repository](https://github.com/HexaGhost-09/2Password) |

---

<div align="center">

**Built with care. Kept under your control.**

<sub>2Password · Open source · Local first</sub>

</div>
