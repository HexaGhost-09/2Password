# macOS platform

This directory contains the macOS runner and Xcode project for 2Password.

- UI: macOS-specific navigation, window layout, menus, and keyboard interactions.
- Build: run `flutter build macos` on macOS or open the generated Xcode workspace.
- Security: use Keychain-backed secure storage; do not introduce plaintext vault storage.

The complete Flutter runner scaffold is generated and checked in by CI.