# 2Password

**A free and open-source, local-first password manager.**

> **Early development:** v0.0.1 is a UI demo only. It uses sample data held in memory and has no encrypted vault, secure persistence, or production security implementation. Do not enter real passwords or rely on this app to protect secrets.

## v0.0.1 Demo

- Flutter + Dart application foundation.
- Dark and light appearance.
- Sample vault with login, card, and note entries.
- Search, category filters, and favorites.
- Demo item details and temporary in-memory item creation.
- Password generator preview.
- No account, backend, cloud sync, or external service.

### Run locally

Install Flutter stable, then:

```sh
flutter pub get
flutter run
```

The Android release APK is published with GitHub Releases when the `v*` release workflow completes.

## Project goals

- Local-first vault with strong encryption at rest.
- Offline access without an account.
- Master-password-based key derivation and secure key handling.
- Optional device authentication where supported.
- Password generator, search, tags, secure notes, and password health checks.
- Encrypted export and restore controlled by the user.
- Accessible, modern interface with dark and light themes.
- Transparent development, reproducible releases, and community review.

## Security principles

- Use established, maintained cryptographic libraries; never invent cryptography.
- Keep plaintext credentials out of logs, crash reports, analytics, and backups.
- Use authenticated encryption and a memory-hard password KDF with reviewed parameters.
- Generate salts, keys, and nonces using the operating system's cryptographically secure random source.
- Lock the vault after inactivity and clear sensitive clipboard contents where supported.

See [SECURITY.md](SECURITY.md), [ROADMAP.md](ROADMAP.md), and [CHANGELOG.md](CHANGELOG.md).

## Development status

| Area | Status |
|---|---|
| Flutter demo UI | v0.0.1 |
| Encrypted vault core | Not implemented |
| Secure persistence | Not implemented |
| Password entry management | Demo-only, in-memory |
| Import/export and recovery | Not implemented |
| Autofill integrations | Not implemented |
| Independent security review | Not started |

## License

GNU General Public License v3.0. See [LICENSE](LICENSE).

## Project links

- [Roadmap](ROADMAP.md)
- [Security policy](SECURITY.md)
- [Contributing guide](CONTRIBUTING.md)
- [Changelog](CHANGELOG.md)
- [Releases](https://github.com/HexaGhost-09/2Password/releases)
