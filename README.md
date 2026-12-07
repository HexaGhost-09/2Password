# 2Password

**A free and open-source, local-first password manager built with Flutter.**

> **Early access:** v0.0.4 includes the official app branding and Android launcher icon, alongside the first encrypted local vault foundation. It has not undergone an independent security audit. Do not use it as the only place for irreplaceable credentials.

## Branding

The official 2Password identity is the lime-green key mark on a black background. Its vector source is [assets/branding/2password-icon.svg](assets/branding/2password-icon.svg). Android launcher icon assets are generated from this source during release builds.

## v0.0.4

- Official 2Password key logo and generated Android adaptive launcher icon.
- Transparent Android status and gesture-navigation system bars with edge-to-edge rendering.
- Master-password vault creation and unlock.
- Argon2id key derivation (19 MiB memory, 2 iterations, parallelism 1).
- AES-256-GCM authenticated encryption with a fresh nonce for each save.
- Encrypted vault envelope stored locally through Android Keystore-backed secure storage.
- Create, view, search, favorite, and delete login entries.
- Password generator with configurable length, numbers, and symbols.
- Manual vault lock; no account, cloud sync, or network backend.
- Android application ID: `com.two.password.app`; launcher name: **2Password**.

The master password is never stored. Losing it means the vault cannot be unlocked. There is no recovery or export feature yet.

## Run locally

Install Flutter stable, then:

```sh
flutter pub get
flutter run
```

## Security status

The cryptographic operations use the maintained `cryptography` package. The encrypted envelope is stored using `flutter_secure_storage`, which uses platform secure-storage facilities on Android. This is an early implementation, not a completed password manager security design.

- No independent security audit has been performed.
- No encrypted backup or recovery exists.
- Clipboard clearing and inactivity auto-lock are not implemented yet.
- Android Autofill, biometrics, TOTP, and cloud sync are not implemented.
- Do not reuse a weak master password.

Report security issues privately using the instructions in [SECURITY.md](SECURITY.md).

## Development status

| Area | Status |
|---|---|
| Master password setup and unlock | Implemented |
| Argon2id + AES-256-GCM vault core | Initial implementation |
| Encrypted local persistence | Implemented |
| Login entry create/view/delete | Implemented |
| Search and favorites | Implemented |
| Password generator | Implemented |
| Edit entries and categories | Planned |
| Auto-lock and clipboard clearing | Planned |
| Encrypted backup and recovery | Planned |
| Biometrics and Android Autofill | Planned |
| Independent security review | Not started |

## License

GNU General Public License v3.0. See [LICENSE](LICENSE).

## Project links

- [Roadmap](ROADMAP.md)
- [Security policy](SECURITY.md)
- [Contributing guide](CONTRIBUTING.md)
- [Changelog](CHANGELOG.md)
- [Releases](https://github.com/HexaGhost-09/2Password/releases)
