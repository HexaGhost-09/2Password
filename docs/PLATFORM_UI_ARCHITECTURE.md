# Platform UI architecture

2Password uses one shared Flutter/Dart vault core and adapts the application
chrome to the host operating system. Platform-specific presentation must never
change the encrypted vault format or business rules.

## Navigation and presentation

- **Android:** Material navigation and mobile-first layouts.
- **iOS:** Cupertino tab navigation, safe-area-aware screens, and iOS page
  transitions. Native Keychain and Face ID integration must be validated on
  real devices.
- **Windows:** Dedicated desktop sidebar and content title bar. Windows Hello,
  keyboard shortcuts, window sizing, and packaging remain platform validation
  work.
- **macOS:** Sidebar-oriented desktop layout with macOS-style spacing and
  toolbar hierarchy. Keychain and Touch ID require macOS testing.
- **Linux:** Desktop sidebar layout with GNOME-friendly spacing. Secure storage
  depends on a supported system keyring service.
- **Tablets:** Expanded layouts use a persistent sidebar instead of mobile
  bottom navigation.

## Shared functionality

Vault entries, Argon2id key derivation, AES-256-GCM encryption, import/export,
TOTP, password monitoring, and backup compatibility remain shared. Do not
introduce a platform-specific vault serialization or plaintext fallback.

## Native project scaffolding

The existing CI workflow runs Flutter's project generator for Android, iOS,
macOS, Windows, and Linux. Generated native runner directories are committed
by the existing CI maintenance step. This creates build entry points and
platform configuration; it does not by itself certify a platform as supported.

## Release readiness checklist

A platform is not production-ready until its build succeeds on the native
runner, secure storage and lock lifecycle are tested, import/export and backup
restore pass, and its release artifact is verified. iOS device distribution
requires Apple signing; an unsigned build is only suitable for compile checks.
