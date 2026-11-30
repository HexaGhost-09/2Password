# 2Password

**A free and open-source, local-first password manager.**

2Password is an independent project exploring a privacy-first password manager with a polished experience across devices. The goal is to keep your vault under your control: encrypted locally, usable offline, and never dependent on a mandatory account or hosted service.

> **Early development:** This repository currently contains project documentation and GitHub infrastructure. The application, cryptographic implementation, and security review have not been completed. Do not store real credentials in this project or rely on it to protect secrets yet.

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
- Document threat assumptions, recovery limitations, and security changes.

Security details and vulnerability reporting: [SECURITY.md](SECURITY.md).

## Planned technology

The initial application direction is **Flutter + Dart** to share UI and core application logic across supported platforms. Platform-specific secure storage and autofill integrations will use native APIs where required. Final platform scope and cryptographic dependencies will be confirmed before implementation.

## Development status

| Area | Status |
|---|---|
| Project and security documentation | In progress |
| UI and design system | Planned |
| Encrypted vault core | Not implemented |
| Password entry management | Not implemented |
| Import/export and recovery | Not implemented |
| Autofill integrations | Not implemented |
| Independent security review | Not started |

See [ROADMAP.md](ROADMAP.md) for milestones.

## Contributing

Contributions, bug reports, and thoughtful security feedback are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Please do not submit real passwords, private keys, recovery codes, or other secrets in issues.

## License

This project is licensed under the GNU General Public License v3.0. See [LICENSE](LICENSE).

## Project links

- [Roadmap](ROADMAP.md)
- [Security policy](SECURITY.md)
- [Contributing guide](CONTRIBUTING.md)
- [Changelog](CHANGELOG.md)
- [Releases](https://github.com/HexaGhost-09/2Password/releases)
