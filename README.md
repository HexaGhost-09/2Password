<div align="center">

<img src="assets/branding/2password-icon.svg" alt="2Password logo" width="112" />

# 2Password

### Your passwords. Your device. Your control.

A free, open-source, local-first password manager for Android.

[![Latest release](https://img.shields.io/github/v/release/HexaGhost-09/2Password?style=flat-square&color=B7F36B)](https://github.com/HexaGhost-09/2Password/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/HexaGhost-09/2Password/total?style=flat-square&color=B7F36B)](https://github.com/HexaGhost-09/2Password/releases)
[![Stars](https://img.shields.io/github/stars/HexaGhost-09/2Password?style=flat-square&color=B7F36B)](https://github.com/HexaGhost-09/2Password/stargazers)
[![License](https://img.shields.io/github/license/HexaGhost-09/2Password?style=flat-square&color=B7F36B)](LICENSE)
[![CI](https://img.shields.io/github/actions/workflow/status/HexaGhost-09/2Password/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/HexaGhost-09/2Password/actions/workflows/ci.yml)

[**Download for Android**](https://github.com/HexaGhost-09/2Password/releases/latest) · [Source code](https://github.com/HexaGhost-09/2Password)

</div>

---

## About

2Password keeps your credentials in an encrypted vault stored on your device. No account or cloud sync is required.

## Features

- Encrypted local vault using Argon2id and AES-256-GCM.
- Logins, secure notes, identities, and payment cards.
- Search, categories, favorites, and bulk item actions.
- Password generator, password history, and strength feedback.
- Android biometric unlock and Autofill integration.
- Standalone TOTP authenticator with QR scanning.
- Local Password Monitor for weak or reused passwords.
- Encrypted backup and restore.
- CSV, JSON, and ZIP import/export. These portable formats are **not encrypted**.
- Trash with restore and permanent-delete options.
- In-app GitHub release update checker.

## Download

Get the latest Android APK from [GitHub Releases](https://github.com/HexaGhost-09/2Password/releases/latest).

Android may ask you to allow your browser or file manager to install apps from unknown sources. Keep an encrypted vault backup before updating or reinstalling.

## Build from source

Requirements: Flutter 3.50.2 and the Android SDK.

```bash
git clone https://github.com/HexaGhost-09/2Password.git
cd 2Password
flutter pub get --enforce-lockfile
flutter run
```

## Security

- The vault uses Argon2id for key derivation and AES-256-GCM for authenticated encryption.
- The master password is not stored by the app.
- CSV, JSON, and ZIP exports contain plaintext credentials. Use the encrypted `.2pvault` backup for protected recovery.
- Clipboard clearing is best-effort and cannot be guaranteed on every Android version.
- **No independent security audit has been completed.** Automated tests and maintainer review are not a substitute for external assessment.

Read the [security policy](SECURITY.md), [maintainer threat model](THREAT_MODEL.md), and [dependency license inventory](DEPENDENCIES.md).

## Release signing

See [release signing instructions](docs/RELEASE_SIGNING.md). Verify the APK checksum published with each release.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) or [open an issue](https://github.com/HexaGhost-09/2Password/issues).

## Project

| | |
|---|---|
| Platform | Android |
| Application ID | `com.two.password.app` |
| License | [GNU GPL v3.0](LICENSE) |
| Releases | [GitHub Releases](https://github.com/HexaGhost-09/2Password/releases) |
| Star history | [View chart](https://star-history.com/#HexaGhost-09/2Password&Date) |

<div align="center">

**Built with care. Kept under your control.**

</div>
