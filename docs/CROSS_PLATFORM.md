# Cross-platform architecture (v0.1.8)

2Password remains one local-first product with one vault format and a shared
security/data layer. Platform-specific presentation and operating-system
integrations must sit at the edges of that shared core.

## Targets

| Target | Presentation direction | v0.1.8 status |
|---|---|---|
| Android phone | Existing 2Password design, compact navigation | Existing target |
| Android tablet | Responsive two-pane layout | Foundation added; screen adaptation pending |
| iPhone | iOS navigation, sheets, safe areas, Face ID | Foundation added; native integration pending |
| iPad | Split view and keyboard/pointer support | Foundation added; screen adaptation pending |
| Windows | Fluent-inspired window, sidebar, shortcuts, menus | Foundation added; desktop integration pending |
| macOS | macOS toolbar/sidebar, menus, Touch ID where supported | Foundation added; desktop integration pending |
| Linux | GNOME/desktop conventions and system keyring | Foundation added; packaging pending |
| Web | Responsive browser UI and browser-safe storage | Foundation added; browser security review pending |

The shared platform classification and responsive breakpoint layer lives in
lib/platform/platform_profile.dart. Use PlatformProfile.of(context) in screen
composition and keep vault/business logic free of UI-platform checks.

## Security rules

- Do not change the Argon2id/AES-256-GCM vault envelope or .2pvault format
  during the platform migration.
- Do not silently fall back to plaintext storage if a platform secure-storage
  provider is missing or unavailable.
- Treat browser storage as a separate threat model: browser storage is exposed
  to same-origin script execution and is not equivalent to an OS keychain.
- Keep biometric unlock optional and platform-specific. The master password
  must remain a supported recovery path.
- Android Autofill and QR scanning are optional platform capabilities. They
  must not prevent the core vault from starting on other targets.
- Never claim a platform is production-ready until its storage, lock lifecycle,
  import/export, backup restore, and release artifact have been tested there.

## Migration sequence

1. Add platform/window classification and responsive screen primitives.
2. Extract vault storage, preferences, biometric, autofill, scanner, and file
   handling behind capability interfaces.
3. Add desktop/tablet navigation and keyboard/pointer interactions.
4. Add iOS/iPadOS presentation and validate Keychain/Face ID behavior.
5. Add Windows/macOS/Linux secure-storage providers and installers.
6. Add a browser-specific encrypted persistence adapter and threat review.
7. Enable per-platform CI/build jobs only after plugin support and runtime
   behavior are verified.

## iOS distribution

A locally built unsigned IPA is an archive for later signing, not an installable
App Store package. Installing on physical iPhones requires signing with a valid
Apple certificate and provisioning profile. App Store distribution additionally
requires Apple's normal review and distribution process.
