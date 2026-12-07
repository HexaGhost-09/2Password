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

**Release target: v0.1.5** · Android APK

</div>

---

> [!IMPORTANT]
> **Early access software.** v0.1.1 includes encrypted backup and recovery. v0.1.2 adds new vault item types and settings controls; these changes are awaiting release verification. The 19-item device checklist covered earlier vault functionality; the QR scanner, APK updater, and backup/restore flows still require physical-device verification. The project has not received an independent security audit. Do not use it as the only storage location for irreplaceable credentials. Read the [security status](#security-status) before use.

## ✦ What is 2Password?

2Password is a local-first password manager. Your vault is encrypted on your device; there is no account requirement, cloud sync service, or remote backend.

The app uses a clean, dark interface with a lime-green identity and focuses on keeping the core experience simple. Login records can store their website URL, and the Password Monitor checks reused, short, and common weak passwords locally. The notification centre shows local security alerts and can manually check GitHub Releases for updates.

## Current development — v0.1.5

- [ ] Verify Trash shortcut and recent notifications on Home
- [ ] Verify encrypted backup recovery before creating a first vault
- [ ] Verify CSV, JSON, and ZIP import/export, including common CSV headers
- [ ] Confirm existing encrypted vaults remain compatible
- [ ] Verify malformed imports leave the current vault unchanged

## v0.1.5 — Home and portable data

- Move Trash into the Home screen's top area
- Add a recent security-notification preview
- Offer encrypted backup recovery on first launch
- Import and export CSV, JSON, and ZIP formats
- Reduce avoidable release workflow overhead
- Review app flows and document limitations

## Remaining roadmap

Only unfinished work is listed here. Completed foundation and platform features are intentionally omitted.

- [ ] Password history and strength feedback
- [ ] Safe import/export from documented formats
- [ ] Password-manager Autofill save flow
- [ ] Accessibility and compact-screen verification
- [ ] Independent cryptographic and threat-model review
- [ ] Dependency and license audit
- [ ] Reproducible, signed release builds

### Passkeys

Interoperable website passkeys are deferred. WebAuthn requires a relying-party verification service and verified domain association; the current local-only architecture deliberately has neither. Device biometrics are not a substitute for website passkeys.

## Import and export

2Password supports portable CSV, JSON, and ZIP transfer. Imports append records to the unlocked vault. CSV and JSON are plaintext, and ZIP contains plaintext JSON and CSV files. Use the encrypted `.2pvault` backup for protected recovery.

## Release roadmap

### Milestone 08 — Vault web origins and security centre · v0.1.5

- [ ] Verify website field on login entries
- [ ] Verify manual Password Monitor scans
- [ ] Verify security and app-update notifications
- [ ] Verify v0.1.3 vault compatibility

### Later milestones

- [ ] Password history and strength feedback
- [ ] Safe import/export
- [ ] Autofill save flow
- [ ] Interoperable passkeys only if a trusted relying-party service is approved
- [ ] Independent security review and release hardening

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
  <img src="https://img.shields.io/badge/⬇%20DOWNLOAD%20ANDROID%20APK-v0.1.5-B7F36B?style=for-the-badge&labelColor=10150C" alt="Download 2Password for Android" />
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

- CSV, JSON, and ZIP import/export files are plaintext and include credentials and authenticator secrets. Use encrypted `.2pvault` backups for protected recovery.
- No independent security audit has been performed.
- The master password is not stored. Recovery is available through an encrypted backup and its separate backup password.
- Encrypted backup and recovery are available from v0.1.1. Keep the backup file and its separate password in trusted locations; losing either prevents recovery.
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
| Current target | v0.1.5 |
| Platform | Android |
| Application ID | `com.two.password.app` |
| License | [GNU GPL v3.0](LICENSE) |
| Source | [GitHub repository](https://github.com/HexaGhost-09/2Password) |

---

<div align="center">

**Built with care. Kept under your control.**

<sub>2Password · Open source · Local first</sub>

</div>
