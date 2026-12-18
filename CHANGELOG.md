# Changelog

## [Unreleased]

## [0.2.3-beta] - 2026-12-18

### Security
- Lock master-password and biometric unlock for 30 seconds after 10 consecutive failed master-password attempts.
- Persist failed-attempt counters and lockout expiry in platform-secure storage so restarting the app does not bypass the delay.
- Add a confirmed device-reset action on the unlock screen that deletes the encrypted local vault and its biometric unlock key, then returns the app to first-run setup.
- Clear in-memory vault collections and unlock-attempt state during a device reset.

### Verification
- Add regression tests for the 10-attempt lockout, lockout persistence/expiry behavior, biometric lockout, and complete local vault reset.
- CI formatting, static analysis, and automated tests must pass before publishing this beta.
- Physical-device verification of secure-storage deletion and the unlock countdown remains required.

## [0.2.2-beta] - 2026-12-13

### Release
- Publish v0.2.2 as a GitHub prerelease for cross-platform beta testing.
- Build all platform artifacts as version 0.2.2 (build 22) with the beta update channel enabled.

### Platform alignment
- Align all native package versions to 0.2.2 (build 22) while marking this release as beta through build-time channel metadata.
- Upgrade CI and release builds to Flutter 3.50.3 / Dart 3.14.3.
- Refresh compatible Flutter dependencies: file_picker 13.6.1, open_filex 5.0.0, flutter_secure_storage 11.2.0, package_info_plus 10.2.2, local_auth 3.0.3, http 1.7.0, path_provider 2.1.6, and flutter_lints 6.0.0.
- Keep fluent_ui, cryptography, mobile_scanner, archive, OTP, and Autofill dependencies on their current stable versions.

### Permissions and networking
- Declare Android INTERNET, CAMERA, USE_BIOMETRIC, and POST_NOTIFICATIONS permissions in the checked-in manifest and release build configuration.
- Add the macOS outgoing network-client entitlement to debug and release builds.
- Android grants INTERNET automatically; Android 13+ still requires user approval for POST_NOTIFICATIONS. The in-app Notifications centre remains local-only and does not currently post OS notifications.
- iOS does not require an app manifest permission for ordinary internet access; native iOS notification permission and delivery are not implemented.

### Fixed
- Migrate file import/export to the current static file_picker API and add scoped macOS file-picker entitlements.
- Make the update checker recognize the current 2Password.apk asset name as well as legacy Android asset names.
- Let beta builds check for newer prereleases while stable builds continue checking stable releases only.
- Compare prerelease versions correctly so a beta does not appear newer than the corresponding stable version.
- Use one pubspec-derived version/build number across Android, iOS, Windows, macOS, and Linux.
- Keep the iOS IPA unsigned; native iOS Password AutoFill remains unavailable.

## [0.2.1] - 2026-12-13

### Fixed
- Restore portable authenticator import validation and remove duplicated orphaned vault-service code.
- Correct Fluent UI package imports, safely unwrap the optional iOS SharedVaultPlugin registrar, and make Android release branding resilient to Flutter-generated manifest labels.
- Keep dependency lockfiles synchronized with the resolved Flutter packages.

### Build and CI
- Stop `flutter create` from regenerating the checked-in iOS Xcode project, preserving native extension targets and entitlements as iOS work is added.
- Add the iOS App Group encrypted-vault container and shared Keychain bridge; protect the shared 256-bit vault key with user-presence access control and migrate existing encrypted vault data on read.
- Add a macOS-hosted unsigned iOS Simulator build check so Xcode project errors are caught in CI.

### Added
- Add a Windows 11-style Fluent navigation shell while retaining the shared encrypted vault screens.
- Add CXF 1.0 passkey import/export, encrypted-vault storage and backup recovery, duplicate detection, and signature-counter export filtering.
- Clarify Android browser Autofill setup, including Chrome 135+ provider selection.
- Show iOS Password AutoFill and cloud backup as coming soon instead of implying they are available.

### Scope
- The iOS shared-vault bridge is in place, but the Credential Provider extension target, extension-side implementation, Apple Developer App Group registration, and signed-device verification are still pending.
- Add the FIDO CXF 1.0 passkey import/export codec and encrypted-vault persistence; native iOS/Android credential-provider exchange and WebAuthn cryptographic verification remain pending.


## [0.2.0] - 2026-12-13

### Release
- Stable v0.2.0 cross-platform release.

### Fixed
- Replace Flutter template branding with the 2Password logo across Android, iOS, macOS, Windows, and Linux packages.
- Publish clean platform installers with consistent 2Password filenames.
- Remove website builds and checksum files from GitHub Releases.
- Add concise release notes and align the app version across platforms.

### Downloads
- Android: `2Password.apk`
- Windows: `2Password.exe` installer
- macOS: `2Password.dmg`
- iOS: unsigned `2Password.ipa`
- Linux: `2Password.deb`


## [0.1.7] - Unreleased

### Added
- Long-press vault items to enter multi-selection mode.
- Select multiple visible vault items, select all visible items, and clear the selection.
- Move selected items to Trash in one encrypted vault transaction.
- Add or remove Favorites for multiple selected items in one transaction.
- Confirm bulk deletion before moving items to Trash.


## [0.1.6] - Unreleased

### Added
- Keep up to 10 previous passwords per login entry inside the encrypted vault. History is created only when a password actually changes.
- Add a local password-strength estimate to login editing and the password generator.
- Handle Android Autofill save requests with a review-and-confirm dialog; cancelling does not save credentials.
- Add a Settings toggle for Android Autofill's new-login save prompts.
- Match website Autofill entries only to an exact Android-verified domain and native-app entries only to a trusted exact package ID.
- Add an optional Android app package field to login records for native-app Autofill matching.
- Add regression tests for password history encryption/retention, Autofill origin matching, and compact-screen text scaling.
- Add a maintainer threat model and an automated resolved-dependency license inventory.

### Security and release hardening
- Upgrade flutter_autofill_service to 0.23.0 for the upstream Autofill trust-signal and secret-handling fixes.
- Pin CI and release builds to Flutter 3.50.2 and Java 17; require a committed dependency lockfile.
- Require a persistent Android release keystore, verify APK signatures, and publish SHA-256 checksums.
- Independent cryptographic review is still pending; see SECURITY_REVIEW.md and THREAT_MODEL.md.
- The Autofill plugin declares AGPL-3.0 upstream while the application repository is GPL-3.0. Preserve AGPL notices and satisfy GPLv3/AGPLv3 corresponding-source obligations when distributing the combined application.
- The v0.1.5 APK used generated debug signing. Back up and verify the vault before uninstalling it to install the first permanently signed release.

## [0.1.5] - 2026-12-07

### Added
- Move Trash access to the top of Home with a live deleted-item count.
- Add a Recent notifications preview and shortcut to the full notification centre.
- Make encrypted backup recovery available on first launch, before a local vault exists.
- Add portable CSV, JSON, and ZIP import/export. Imports append to the unlocked vault and preserve the existing vault contents.
- Include JSON, CSV, and a plaintext warning note in ZIP exports.

### Security and compatibility
- Portable CSV, JSON, and ZIP exports are unencrypted and contain credentials and authenticator secrets. Use `.2pvault` encrypted backups for protected recovery.
- Malformed imports are validated before committing changes; the encrypted vault format is unchanged.

### Build
- Remove verbose Gradle output and the unnecessary package-index refresh; retain dependency caching, analysis, tests, and transient-failure retries.

### Verification
- Automated portable-format round-trip, common CSV compatibility, and malformed-import tests are required before publication.
- Android file-picker, first-run recovery, and Home navigation still require physical-device verification.


## [0.1.4] - 2026-12-07

### Added
- Add a Website URL field to login entries, including create, edit, search, and detail views. The URL is stored inside the encrypted vault and existing vaults remain compatible.
- Promote Password Monitor into the main navigation with an explicit Scan passwords action.
- Add an in-app Notifications centre for local password warnings and manually requested GitHub release checks.
- Highlight common weak passwords as critical alerts and surface reused and short passwords as security warnings.
- Add an encrypted-vault regression test for website URL persistence across lock and unlock.

### Scope and limitations
- Passkeys are deferred in this local-only release. Interoperable website passkeys require WebAuthn relying-party challenge verification and a verified domain association; device biometrics alone are not website passkeys.
- Notifications are in-app only. Security findings are generated locally; update checks contact GitHub only when requested. Android push notifications are not included.
- Password Monitor does not query breach databases and cannot confirm leaked credentials.
- No independent security audit has been performed.

### Verification
- CI formatting, static analysis, and automated tests must pass before publishing the APK.
- Website, navigation, and notification flows still require physical-device verification.


## [0.1.3] - 2026-12-07

### Fixed
- Replace the QR scanner with a managed camera controller, QR-only detection, and single-result handling.
- Add camera-unavailable and unsupported-QR feedback.

### Added
- Add Scan authenticator code to the vault plus menu.
- Add encrypted Trash with restore, permanent-delete, and empty-trash actions; include deleted items in encrypted backups.
- Add first-install onboarding cards with a locally persisted completion flag.
- Add an on-device Password Monitor for reused, short, and common weak passwords.

### Verification
- CI and physical-device camera testing are required before treating this build as stable.
- Password Monitor is local-only and does not query external breach databases.
- No independent security audit has been performed.


## [0.1.2] - 2026-12-07

### Added
- Add secure notes, identity records, and payment cards to the encrypted vault.
- Mask payment card numbers and security codes by default in item details.
- Add a selectable inactivity auto-lock timeout (1, 5, 10, 15, 30, or 60 minutes), persisted across app restarts.
- Reorganize Settings into expandable Security, Vault, and App sections.

### Changed
- Search now includes the additional fields of typed vault items.
- Preserve existing login and authenticator records when opening older vaults.
- Keep all new item data inside the existing encrypted vault and encrypted backup format.

### Verification
- CI formatting, static analysis, and the full automated test suite passed.
- Physical-device verification of the new Android flows remains outstanding.
- Independent security review remains outstanding.


## [0.1.1] - 2026-12-07

### Added
- Portable encrypted backup files using Argon2id key derivation and AES-256-GCM authenticated encryption.
- Backup passwords are independent from the device master password; plaintext vault contents are never written into the backup file.
- Restore into an unlocked vault, with confirmation before replacing current entries and authenticator records.
- Recovery from the unlock screen using a backup file and its backup password, followed by setting a new master password.
- Recovery resets the previous device-bound biometric key before replacing the local vault.
- Automated coverage for encrypted backup confidentiality, restore, incorrect backup passwords, master-password recovery, and Settings navigation.

### Changed
- Removed the duplicate Settings shortcut from the top-right of the home screen. Settings remains available in bottom navigation.
- Updated the app version to 0.1.1.

### Security status
- CI formatting, static analysis, and automated tests passed on 2026-12-07.
- Backup and recovery have automated test coverage, but still require physical-device testing.
- No independent security review or audit has been performed. See [SECURITY_REVIEW.md](SECURITY_REVIEW.md).


## [0.1.0] - 2026-12-07

### Added
- In-app GitHub Releases checker that compares the latest stable release with the installed app version.
- Download and launch the Android package installer for the official GitHub APK. Android may require enabling "Install unknown apps" for 2Password.
- Dedicated authenticator collection, stored separately from login records but encrypted within the same vault.
- Scan standard `otpauth://totp/` QR provisioning codes, with manual Base32 entry as a fallback.
- Migration of existing login-attached TOTP secrets into the standalone authenticator collection when the old vault is unlocked.

### Improved
- Login create/edit forms no longer contain authenticator secret fields.
- Added tests for provisioning URI parsing and encrypted standalone authenticator storage.

### Verification
- CI formatting, static analysis, and automated tests passed for this release. Physical-device testing of QR camera access and APK installation is still required before treating these new Android flows as device-verified.
- No independent security audit has been performed.


## [0.0.9] - 2026-12-07

### Added
- Android biometric unlock requires a fresh system biometric challenge before reading the derived vault key from separate Android Keystore-backed encrypted storage. The master password is never stored.
- Android Autofill service integration. Saved login datasets are returned only after the user unlocks the vault; Android must have 2Password selected as the Autofill provider.
- TOTP authenticator tab with Base32 secret validation, RFC 6238 SHA-1 codes, six-digit/30-second defaults, and timed refresh.
- TOTP secrets are persisted inside the existing AES-256-GCM encrypted vault.
- Automated tests for biometric-key restore, encrypted TOTP persistence, RFC 6238 test vectors, and secret validation.

### Build
- Android version metadata: `0.0.9+9`.

### Improved
- Normalize whitespace and padding in Base32 TOTP secrets before generating codes.
- Upgraded flutter_secure_storage through its v10 migration path so existing v9 secure-storage data can migrate.
- Added release-time Android manifest and Autofill activity configuration.

### Limitations
- Android Autofill fills saved credentials after authentication; saving newly created credentials from other apps is not implemented.
- Biometric and Autofill flows still require physical-device verification across supported Android versions.
- No independent security audit has been performed.


## [0.0.8] - 2026-12-07

### Improved
- Made vault mutations transactional: failed encrypted-storage writes restore the previous in-memory entries instead of leaving unsaved changes visible.
- Prevented vault setup from reporting success when the initial encrypted write fails.
- Validate the encrypted envelope version, algorithm identifiers, Argon2id parameters, salt, nonce, and authentication-tag lengths before attempting unlock.
- Added regression tests for failed create, add, edit, favorite, and delete writes, plus unsupported vault metadata.
- Updated the in-app version and README feature statuses using the completed v0.0.7 device checklist.

### Notes
- No vault data migration is required for existing v0.0.7 installations; the version-1 encrypted format is unchanged.
- No independent security audit has been performed.

# Changelog

## [0.0.7] - 2026-12-07

### Fixed
- Made five-minute background auto-lock reliable by measuring elapsed wall-clock time and checking it immediately when the app resumes.
- Added independent uppercase, lowercase, number, and symbol controls to the password generator; generation is disabled if every group is turned off.
- Made clipboard expiry resume-aware and protected unrelated clipboard contents by clearing only when the clipboard still contains the copied secret.
- Re-applied transparent edge-to-edge system-bar styling through the app's overlay region.
- Made login editing dialogs scrollable and keyboard-aware on compact screens.
- Corrected the in-app version label to 0.0.7.
- Added regression tests for selected password character groups and background auto-lock.
- Added release-time checks for Android application ID, display name, and launcher icon resources.

### Notes
- Clipboard clearing remains best-effort because Android versions and clipboard providers can restrict clipboard inspection. A force-stopped process cannot run a timed clear until the app is opened again.
- No independent security audit has been performed.

## [0.0.6] - 2026-12-07

### Release
- Published a review build based on the existing encrypted-vault implementation.
- Updated Android package version metadata to 0.0.6 (build 6).

### Not included yet
- Android biometric unlock, Android Autofill, and TOTP authenticator support remain planned.
- Encrypted backup/restore and a recovery workflow remain planned.
- No independent security review has been performed.

## [0.0.5] - 2026-12-07

### Added
- Edit existing login entries without deleting and recreating them.
- Organize logins with custom categories and filter the vault by category.
- Automatically lock the vault after 5 minutes of inactivity or 5 minutes in the background.
- Clear copied passwords and generated passwords from the clipboard after 30 seconds when the platform permits clipboard inspection.
- Added category migration defaults for existing entries created before v0.0.5.
- Added regression coverage for editing, encrypted persistence, and category retention after relocking.

### Improved
- Added category-aware vault search and clearer editing controls.
- Added settings information for inactivity lock and clipboard protection.
- Improved accessibility labels for favorite and password-copy actions.


All notable project changes will be documented here.
This project follows [Semantic Versioning](https://semver.org/).

## [0.0.4] - 2026-12-07

### Added
- Introduced the official 2Password lime-green key logo as a vector SVG brand asset.
- Generated Android launcher icons, including adaptive launcher icon resources, from the official logo.

### Changed
- Updated the release workflow to generate and install the launcher icon during Android builds.
- Updated app version metadata and release documentation to 0.0.4.

## [0.0.3] - 2026-12-06

### Changed
- Made Android status bar and gesture-navigation area transparent using edge-to-edge rendering.
- Corrected the Android application ID to `com.two.password.app`.
- Fixed a narrow-screen overflow in the password generator.
- Made the bottom navigation surface transparent so the app background continues behind the system gesture area.
- Updated version metadata and release documentation to 0.0.3.
- Fixed vault locking to safely drop the immutable key reference.
- Reduced KDF cost only in automated tests; production remains Argon2id at 19 MiB and 2 iterations.

### Fixed
- Made the generator navigation widget test deterministic so CI cannot stall on animation settling.
- Removed the immutable-buffer exception from the vault lock test.
- Prevented long-running tests from repeatedly executing production-cost Argon2id derivation.

## [0.0.2] - 2026-12-06

### Added
- Master-password setup and unlock flow.
- Argon2id key derivation and AES-256-GCM authenticated encryption.
- Encrypted local vault persistence through secure storage.
- Create, view, search, favorite, and delete login entries.
- Password generator with configurable options.
- Manual vault lock.
- Android application ID `two.password.app` and display name `2Password`.
- Backend persistence and unlock tests.

### Security
- Master password is not persisted; the encryption key is held only while unlocked.
- Vault data is authenticated and encrypted before storage.
- This implementation has not received an independent security audit. Backup, recovery, inactivity lock, and clipboard clearing remain future work.

## [0.0.1] - 2026-12-06

### Added
- First Flutter UI demo and Android release automation.
- Demo vault dashboard and password generator preview.

### Security
- UI-only demo; no encrypted vault or persistent credential storage.
