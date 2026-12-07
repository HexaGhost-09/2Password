# 2Password threat model

**Assessment type:** maintainer-authored, internal  
**Status:** preliminary; independent cryptographic and application-security review not completed  
**Scope:** Android application and release pipeline around v0.1.6

This document records the intended security boundaries and known residual risks. It is not a penetration test, formal verification, or certification.

## Assets

- Master password and derived 256-bit vault key.
- Plaintext login entries, password history, secure notes, identity and payment-card fields.
- TOTP shared secrets and generated one-time codes.
- Encrypted local vault envelope and encrypted backup files.
- Android secure-storage and biometric key material.
- Credentials passed to Android Autofill.
- Plaintext CSV, JSON, and ZIP exports.
- Android release-signing keystore and GitHub Actions secrets.

## Trust boundaries

1. **Application process:** decrypted entries and keys exist in process memory while the vault is unlocked.
2. **Android secure storage / Keystore:** stores the encrypted vault envelope and protected biometric key material.
3. **Android Autofill framework:** supplies app/domain metadata and save-request values. The app must not trust arbitrary view labels or unverified website claims.
4. **Target app or browser:** may be malicious or may misrepresent the website it displays.
5. **Import/export files:** files are untrusted input; CSV, JSON, and ZIP exports are plaintext.
6. **Build pipeline and package registry:** dependencies, Flutter SDK, Gradle, signing secrets, and release artifacts are supply-chain inputs.

## Threats and controls

| Threat | Current control | Residual risk |
|---|---|---|
| Offline theft of the vault file | Argon2id key derivation and AES-256-GCM authenticated encryption | Weak master passwords remain guessable; independent parameter review is pending |
| Vault tampering | AES-GCM authentication tag and envelope validation | Parser and migration behavior need external review |
| Password-history disclosure | History is stored within the encrypted vault and capped at 10 changes | Values are visible in process memory while unlocked and when explicitly revealed |
| Credential phishing through Autofill | Exact verified web-domain matching or exact trusted package matching; unknown origins receive no credentials | Android/browser implementation behavior varies; physical-device testing and external review remain necessary |
| Silent credential capture during signup | Android save request opens an in-app review; storage occurs only after explicit confirmation | User can still approve a deceptive app/site; identity signals are not a substitute for user judgment |
| Malicious import file | Import parser validates data before committing changes | ZIP parser limits, malformed inputs, and resource exhaustion require ongoing tests |
| Plaintext export leakage | UI warns that CSV/JSON/ZIP are unencrypted; encrypted backup is offered separately | User can leave exports in shared storage or cloud-backed folders |
| Clipboard snooping | Best-effort timed clearing avoids clearing unrelated copied text | Android clipboard access and third-party keyboards are outside app control |
| Compromised/rooted device | Local encryption and Android secure storage raise the attack cost | A privileged attacker controlling the OS while the vault is unlocked may capture plaintext or keys |
| Compromised build or signing key | Pinned Flutter toolchain, lockfile, signed APK, checksum, and protected Actions secrets | Signing-key theft or CI compromise can produce malicious updates |

## Cryptographic design to review

- Master-password KDF: Argon2id, 19 MiB memory, 2 iterations, parallelism 1, 32-byte output.
- Vault cipher: AES-256-GCM with a 16-byte random salt and a fresh 12-byte nonce per save.
- Encrypted backups: separate backup password, Argon2id, and AES-256-GCM.
- Password history: stored as part of the encrypted vault payload, not as separate plaintext files.

The parameters and implementation have not been independently assessed. The Dart runtime does not guarantee zeroization of every copy of key material or immutable strings.

## Out of scope / assumptions

- A fully compromised Android OS, root-level malware, malicious accessibility service, or hostile keyboard can observe data while it is being entered or displayed.
- The app does not provide cloud sync, remote breach checking, interoperable WebAuthn passkeys, or protection against a user approving an intentionally deceptive Autofill save prompt.
- Physical-device testing is required for Android Autofill, biometric prompts, secure-storage migration, accessibility services, and file-picker behavior.

## Release and governance risks

- v0.1.5 used generated debug signing. The first persistent signing key changes the APK certificate; users must export and verify an encrypted backup before uninstalling the earlier app.
- The application repository declares GPL-3.0. The upstream Autofill plugin repository declares AGPL-3.0. GPLv3 and AGPLv3 permit combination under their section 13 terms; preserve each component's notices and provide corresponding source as required for the combined distribution.
- No independent reviewer has signed off this model. Keep SECURITY_REVIEW.md marked pending until a written external report and follow-up verification exist.
