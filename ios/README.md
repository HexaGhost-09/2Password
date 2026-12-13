# iOS platform

This directory contains the iOS runner and Xcode project for 2Password.

- UI: native iOS presentation through the shared Flutter application layer.
- Build: open `Runner.xcworkspace` in Xcode or run `flutter build ios` on macOS.
- Signing: an Apple development team and provisioning profile are required for device installation. Unsigned IPA files are not installable on standard iOS devices.
- Security: keep vault encryption and key derivation in the shared Dart core; use iOS Keychain-backed secure storage for platform secrets.

The complete Flutter runner scaffold is generated and checked in by CI.