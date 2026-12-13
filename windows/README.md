# Windows platform

The legacy Flutter Windows runner remains in this directory for compatibility with
older builds. The new Windows desktop client is being rebuilt independently in
[windows-native/2Password.WinUI](../windows-native/2Password.WinUI).

- Native framework: WinUI 3 / Windows App SDK
- UI language: C# and XAML
- Design: Windows 11 Fluent controls, Mica, native title bar and navigation
- Build validation: [windows-native.yml](../.github/workflows/windows-native.yml)

Do not use the Flutter Windows runner for new Windows UI work. Android, iOS,
macOS, Linux and web continue to use their existing Flutter targets unchanged.
