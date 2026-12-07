# Security Policy

## Security status

2Password is a local-first Android password manager. Vault data is encrypted on-device using:

- **Argon2id** for master-password-based key derivation.
- **AES-256-GCM** for authenticated vault encryption, with a fresh nonce for each save.
- **Android secure storage / Keystore-backed protection** for protected key material.

The master password is not stored by the app. Biometric unlock requires a fresh Android system biometric authentication before the protected vault key can be accessed. Autofill supplies saved login data only after the vault has been unlocked, and matches are restricted to exact Android-verified website domains or trusted native-app package IDs. New Autofill save requests require an explicit in-app review and confirmation. TOTP secrets and password history are stored inside the encrypted vault.

Encrypted backup and restore are supported. Portable CSV, JSON, and ZIP import/export is available, but these formats are plaintext and include credentials and authenticator secrets. Use encrypted `.2pvault` files for protected backups. Backups use a separate password with Argon2id and AES-256-GCM. Keep the backup file and its password separately; losing either means the backup cannot be restored.

Clipboard clearing is best-effort because Android and clipboard providers can restrict access. Do not assume copied secrets are always cleared automatically.

**Independent security status:** 2Password has not yet received an independent security audit or external cryptographic review. The maintainer threat model is documented in THREAT_MODEL.md; it is not an independent assessment. Automated tests and maintainer fixes are not a substitute for an external review. Treat the app as early-access software and keep a separate, secure backup of important credentials.

**Release integrity:** public releases must use a persistent keystore and verified APK signatures. See docs/RELEASE_SIGNING.md. Earlier v0.1.5 CI builds used generated debug signing, so export and verify an encrypted backup before uninstalling that build.

**Dependency licensing:** the Autofill plugin upstream declares AGPL-3.0 while this repository currently declares GPL-3.0. See DEPENDENCIES.md; GPLv3 and AGPLv3 permit combination under their section 13 terms, but the applicable notices and corresponding-source obligations must be met.

## Reporting a vulnerability

Please do not disclose exploitable vulnerabilities in public issues.

Use GitHub's **Report a vulnerability** option in this repository's Security tab to submit a private report. Include:

- A concise description and potential impact.
- Reproduction steps or a safe proof of concept.
- The affected app version, commit, and Android version.
- Any suggested mitigation, if known.

Do not include real passwords, recovery codes, tokens, private keys, or personal data.

## Response and disclosure

We will acknowledge reports as soon as reasonably possible, investigate the issue, coordinate a fix, and publish a security advisory when appropriate. Please allow reasonable time for investigation and remediation before public disclosure.

## Supported versions

Security fixes are prioritized for the latest published release. Users should update from the official [GitHub Releases](https://github.com/HexaGhost-09/2Password/releases) page.
