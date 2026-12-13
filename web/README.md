# Web platform

This directory contains the Flutter web entry point and web assets for 2Password.

- UI: responsive browser layout, distinct from the desktop and mobile shells.
- Build: run `flutter build web`.
- Security: browser storage and cryptographic key handling require a separate security review; do not claim parity with native secure storage until validated.

The complete Flutter web scaffold is generated and checked in by CI.