# 2Password for Windows — native WinUI 3

Independent Windows desktop application built with C# and XAML. It does not host Flutter, Material, or the Flutter fluent_ui package.

- **Framework:** WinUI 3 / Windows App SDK 2.7.2
- **Native UI:** NavigationView, TitleBar, InfoBar, ContentDialog, PasswordBox, Mica backdrop
- **Theme:** Windows dark theme with 2Password lime accent
- **Crypto:** Argon2id (19 MiB, 2 iterations) + AES-256-GCM using the shared v1 envelope
- **Storage:** %LOCALAPPDATA%\2Password\vault.json

Build on Windows with the .NET 10 SDK and Windows App SDK tooling:

```powershell
dotnet restore 2Password.WinUI.csproj
dotnet build 2Password.WinUI.csproj -c Release -p:Platform=x64
```

**Migration warning:** this first native foundation uses its own local file store. The previous Flutter Windows app uses a separate secure-storage location. Do not uninstall the previous Windows build or remove its data until encrypted backup import/migration has been implemented and verified.

This is the first native foundation, not full feature parity. Encrypted backup migration, passkeys, Autofill, TOTP, password monitor, settings parity, and full entry editing remain follow-up work.
