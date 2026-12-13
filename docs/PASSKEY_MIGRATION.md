# Passkey migration

2Password's passkey migration codec targets FIDO Credential Exchange Format (CXF) 1.0.

## Implemented in the Flutter vault layer

- Store imported passkey records inside the existing AES-256-GCM encrypted vault.
- Preserve RP ID, credential ID, username, display name, user handle, and PKCS#8 private-key bytes.
- Import CXF 1.0 JSON passkey credentials.
- Export CXF 1.0 JSON passkey credentials.
- Deduplicate imports by RP ID + credential ID.
- Initialize imported signature counters to zero.
- Exclude passkeys with non-zero signature counters from CXF export.
- Include passkeys in encrypted .2pvault backups and recovery.
- Keep private keys out of generic plaintext JSON and CSV exports.

## Security boundaries

A CXF passkey contains the actual private key as PKCS#8 DER, not just account metadata. Export documents therefore contain highly sensitive key material. The preferred future flow is native OS-mediated exchange that keeps the document in memory. Until that integration exists, the app offers an explicitly confirmed plaintext-file fallback; users must store the file temporarily, transfer it only to a trusted provider, and securely delete it immediately afterward. Never log the document.

The Dart codec validates the PKCS#8 `PrivateKeyInfo` structure and supports P-256 (ES256) and Ed25519 keys. It checks P-256 scalar bounds and, when the EC key embeds a public point, verifies that point against the private scalar. CXF records currently do not preserve the originally registered public key, so the codec cannot prove correspondence to the credential's public key. Native provider use still requires that verification.

CXF 1.0 excludes credentials with non-zero signature counters from export. The import codec sets the counter to zero as required by the specification.

## Still required for end-to-end passkey migration

- Native iOS AuthenticationServices credential exchange integration in the Credential Provider extension.
- Android Credential Manager Provider Events integration for import/export using CXF.
- Native WebAuthn/FIDO2 credential creation and assertion support, including RP ID scoping and signature-counter handling.
- Platform-level cryptographic parsing and public-key correspondence verification.
- UI for reviewing, selecting, importing, and exporting passkeys with explicit user confirmation.
- Interoperability tests against another CXF 1.0 credential provider and signed-device tests.

This implementation is the interoperable data-model and encrypted-storage foundation; it does not yet make 2Password an active iOS or Android passkey provider.
