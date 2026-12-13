<div align="center">

<img src="assets/branding/2password-icon.png" width="96" alt="2Password">

# 2Password

**Your passwords. Your device. Your control.**

A private, open-source password manager. Your vault stays encrypted and local.

[![Latest release](https://img.shields.io/github/v/release/HexaGhost-09/2Password?style=for-the-badge&color=B7F36B)](https://github.com/HexaGhost-09/2Password/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/HexaGhost-09/2Password/total?style=for-the-badge&color=222222)](https://github.com/HexaGhost-09/2Password/releases)

</div>

## Download 2Password v0.2.1

<div align="center">

| Platform | Download |
|:--|:--:|
| **Android** | [Download APK](https://github.com/HexaGhost-09/2Password/releases/download/v0.2.1/2Password.apk) |
| **Windows** | [Download installer](https://github.com/HexaGhost-09/2Password/releases/download/v0.2.1/2Password.exe) |
| **macOS** | [Download DMG](https://github.com/HexaGhost-09/2Password/releases/download/v0.2.1/2Password.dmg) |
| **Linux** | [Download DEB](https://github.com/HexaGhost-09/2Password/releases/download/v0.2.1/2Password.deb) |
| **iPhone & iPad** | [Download unsigned IPA](https://github.com/HexaGhost-09/2Password/releases/download/v0.2.1/2Password.ipa) |

</div>

The iOS package is unsigned and must be signed before installation. The website is hosted separately; no web bundle is attached to releases. There is no Google Play listing yet.

## Beta testing — v0.2.2 Beta

**Pre-release** Version 0.2.2 (build 22). This is a testing build; back up your encrypted vault before installing.

| Platform | Beta download |
|:--|:--:|
| **Android** | [Download APK](https://github.com/HexaGhost-09/2Password/releases/download/v0.2.2-beta/2Password.apk) |
| **Windows** | [Download installer](https://github.com/HexaGhost-09/2Password/releases/download/v0.2.2-beta/2Password.exe) |
| **macOS** | [Download DMG](https://github.com/HexaGhost-09/2Password/releases/download/v0.2.2-beta/2Password.dmg) |
| **Linux** | [Download DEB](https://github.com/HexaGhost-09/2Password/releases/download/v0.2.2-beta/2Password.deb) |
| **iPhone & iPad** | [Download unsigned IPA](https://github.com/HexaGhost-09/2Password/releases/download/v0.2.2-beta/2Password.ipa) |

Beta builds check for later beta releases from the in-app App updates setting. Stable builds continue checking stable releases.

## Screenshots

<div align="center">
  <img src="Screenshots/1.png" width="30%" alt="2Password screenshot 1">
  <img src="Screenshots/1797072674718.jpeg" width="30%" alt="2Password screenshot 2">
  <img src="Screenshots/1797072804216.jpeg" width="30%" alt="2Password screenshot 3">
</div>

## What you get

- Encrypted local vault using **Argon2id + AES-256-GCM**.
- Logins, secure notes, identities and payment cards.
- Password generator, password monitor and TOTP authenticator.
- Android Autofill and biometric unlock where supported.
- Encrypted backup, restore and import/export tools.
- No account or cloud subscription required.

## Project

- [Source code](https://github.com/HexaGhost-09/2Password)
- [All releases](https://github.com/HexaGhost-09/2Password/releases)
- [Report a bug](https://github.com/HexaGhost-09/2Password/issues)
- [Security policy](SECURITY.md)
- [Contributing](CONTRIBUTING.md)

**License:** GNU GPL-3.0

<div align="center">

*Your vault. Your keys. Your control.*

</div>

## Platform support

- Android: system Autofill provider; Chrome 135+ may require enabling 2Password in Chrome Settings → Autofill services. Internet is an automatically granted normal permission. Camera and Android 13+ notification access are OS-controlled; the current Notifications centre is in-app only and does not post system notifications.
- iOS: system Password AutoFill integration is planned and is not available in this build. Camera and Face ID usage descriptions are configured; internet access needs no separate iOS permission.
- Windows: a separate native WinUI 3 / C# application is under development in `windows-native/2Password.WinUI`. The current v0.2.2 download is still the legacy Flutter Windows build; do not treat the new native project as a replacement until migration and feature-parity testing are complete.
- Cloud backup: coming soon; this build keeps vault data encrypted and local, with manual encrypted backup files available.
- Passkeys: CXF 1.0 migration import/export is available for portable credentials. Device-bound or non-exportable keys cannot be recreated from metadata alone; native credential-provider integration is not available yet.
