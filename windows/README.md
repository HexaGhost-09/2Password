# Windows platform

This directory contains the Windows runner and Visual Studio project for 2Password.

- UI: Windows-specific navigation, window controls, and keyboard interactions.
- Build: run `flutter build windows` on Windows with Visual Studio C++ desktop tooling installed.
- Security: use Windows-protected credential storage for platform secrets; preserve the shared encrypted vault format.

The complete Flutter runner scaffold is generated and checked in by CI.