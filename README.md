# 2Password

### Your passwords. Your device. Your control.

A free, open-source, local-first password manager built with Flutter.

[![Latest release](https://img.shields.io/github/v/release/HexaGhost-09/2Password?style=flat-square&color=B7F36B)](https://github.com/HexaGhost-09/2Password/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/HexaGhost-09/2Password/total?style=flat-square&color=B7F36B)](https://github.com/HexaGhost-09/2Password/releases)
[![Stars](https://img.shields.io/github/stars/HexaGhost-09/2Password?style=flat-square&color=B7F36B)](https://github.com/HexaGhost-09/2Password/stargazers)
[![License](https://img.shields.io/github/license/HexaGhost-09/2Password?style=flat-square&color=B7F36B)](LICENSE)
[![CI](https://img.shields.io/github/actions/workflow/status/HexaGhost-09/2Password/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/HexaGhost-09/2Password/actions/workflows/ci.yml)

[Source code](https://github.com/HexaGhost-09/2Password) · [Releases](https://github.com/HexaGhost-09/2Password/releases)

---

## About

2Password stores credentials in an encrypted local vault. No account or cloud
sync is required. The cross-platform work keeps one vault format and security
core while adapting the interface and OS integrations to each platform.

## Features

- Encrypted local vault using Argon2id and AES-256-GCM.
- Logins, secure notes, identities, and payment cards.
- Search, categories, favorites, and bulk item actions.
- Password generator, password history, and strength feedback.
- Biometric unlock and platform capabilities where supported.
- Android Autofill integration.
- Standalone TOTP authenticator with QR scanning where supported.
- Local Password Monitor for weak or reused passwords.
- Encrypted backup and restore.
- CSV, JSON, and ZIP import/export. These portable formats are **not encrypted**.
- Trash with restore and permanent-delete options.
- In-app GitHub release update checker.

## Platform support

v0.1.8 begins the cross-platform foundation. Platform detection and responsive
breakpoints are in place, but this does **not** mean every target is ready for
daily use yet. Desktop, iOS/iPadOS, and web still require platform-specific
storage/authentication adapters, UI adaptation, packaging, and testing.

| Platform | v0.1.8 status |
|---|---|
| Android phone | Existing supported app |
| Android tablet | Responsive adaptation in progress |
| iPhone / iPad | Foundation; native integration in progress |
| Windows / macOS / Linux | Foundation; desktop integration in progress |
| Web | Foundation; browser storage/security work in progress |

See [the cross-platform architecture plan](docs/CROSS_PLATFORM.md).

## Download

For the currently supported Android build, get the APK from
[GitHub Releases](https://github.com/HexaGhost-09/2Password/releases/latest).
Keep an encrypted vault backup before updating or reinstalling.

## Build from source

Requirements: Flutter 3.50.2 and the platform SDK required for the target.

```bash
git clone https://github.com/HexaGhost-09/2Password.git
cd 2Password
flutter pub get --enforce-lockfile
flutter run
```

## Security

- The vault uses Argon2id for key derivation and AES-256-GCM for authenticated
  encryption.
- The master password is not stored by the app.
- CSV, JSON, and ZIP exports contain plaintext credentials. Use the encrypted
  .2pvault backup for protected recovery.
- Clipboard clearing is best-effort and cannot be guaranteed on every Android
  version.
- **No independent security audit has been completed.** Automated tests and
  maintainer review are not a substitute for external assessment.

Read the [security policy](SECURITY.md), [maintainer threat model](THREAT_MODEL.md),
and [dependency license inventory](DEPENDENCIES.md).

## Release signing

See [release signing instructions](docs/RELEASE_SIGNING.md). Verify the APK
checksum published with each release.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) or [open an issue](https://github.com/HexaGhost-09/2Password/issues).

## Project

| | |
|---|---|
| Version | 0.1.8 |
| Application ID | com.two.password.app |
| License | [GNU GPL v3.0](LICENSE) |
| Releases | [GitHub Releases](https://github.com/HexaGhost-09/2Password/releases) |

**Built with care. Kept under your control.**
