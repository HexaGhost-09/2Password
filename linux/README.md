# Linux platform

This directory contains the Linux runner and CMake project for 2Password.

- UI: Linux desktop layout and keyboard interactions, with desktop environment conventions.
- Build: run `flutter build linux` on Linux with the required GTK development packages.
- Security: integrate with the desktop secret service where available; preserve the shared encrypted vault format.

The complete Flutter runner scaffold is generated and checked in by CI.