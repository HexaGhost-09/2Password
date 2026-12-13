# iOS shared vault security

2Password uses the following App Group identifier:

`group.com.two.password.app`

## Data layout

- `vault.enc` in the App Group container contains only the existing AES-256-GCM encrypted vault envelope. It is written atomically with complete file protection.
- The 32-byte vault data-encryption key is stored separately in the shared Keychain.
- The Keychain item uses the App Group as its access group and `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly` with `userPresence` access control. Reading it requires biometrics or the device passcode; it is not an always-readable shared secret.
- Existing installs migrate the encrypted envelope from the previous FlutterSecureStorage location when the shared copy is first read. The legacy encrypted copy remains as a fallback if App Group provisioning is unavailable.

## Apple Developer setup required

1. Register `group.com.two.password.app` under the same Apple Developer team used to sign 2Password.
2. Enable the App Groups capability for the Runner target and select that group.
3. When the Credential Provider extension target is added, enable the same App Group capability on that target. It must use the same group identifier and a compatible Keychain access group.
4. Regenerate or update provisioning profiles so the App Group entitlement is included.
5. Test on a signed physical device with a device passcode configured. The shared Keychain key is deliberately unavailable on devices without a passcode.

Apple documents that registered App Groups also act as Keychain access groups. The extension must still implement its own native access to the shared container and protected Keychain item; the Flutter method channel in Runner is not itself the extension implementation.

## Current boundary

This commit adds the Runner-side storage bridge and key protection. It does not create the Credential Provider extension target or make iOS AutoFill available yet. CI can compile the unsigned iOS Simulator app, but only a correctly provisioned signed-device build can verify App Group and Keychain entitlements end to end.
