# Release signing

2Password releases must use a persistent Android signing key. Never commit the keystore or passwords.

## Create the release keystore (Windows PowerShell)

Run once on a trusted computer and keep a secure offline backup:

```powershell
keytool -genkeypair -v -keystore 2password-release.jks -storetype JKS -keyalg RSA -keysize 4096 -validity 10000 -alias 2password
```

Do not lose this file or its passwords. Android will reject an update signed with a different certificate.

## Add GitHub Actions secrets

Open GitHub repository → Settings → Secrets and variables → Actions → New repository secret and add:

- ANDROID_KEYSTORE_BASE64: Base64 contents of the keystore
- ANDROID_KEYSTORE_PASSWORD: keystore password
- ANDROID_KEY_ALIAS: 2password (or the alias you chose)
- ANDROID_KEY_PASSWORD: key password

PowerShell command to copy the Base64 value:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes(".\2password-release.jks")) | Set-Clipboard
```

Keep the original keystore and passwords offline as well. Do not paste them into chat, issues, commits, or workflow logs.

## Existing v0.1.5 installations

Earlier CI releases used the generated Android debug signing configuration, not a persistent release key. A new permanent key will therefore have a different certificate. Before installing the first permanently signed release, export an encrypted .2pvault backup, verify that you know its backup password, uninstall the old app, install the new APK, and restore the encrypted backup. Uninstalling without a verified backup can permanently remove the on-device vault.

The release workflow intentionally refuses to publish when any signing secret is missing.
