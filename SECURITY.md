# Security Policy

## Current security status

2Password is in early development. There is no production-ready vault implementation and no independent security audit. **Do not use this project to store real credentials until a stable release explicitly states that it is ready.**

## Reporting a vulnerability

Please do not report exploitable vulnerabilities in public issues.

Use GitHub's **Report a vulnerability** option in the repository's Security tab to submit a private report. Include a clear description and impact, reproduction steps or a safe proof of concept, affected commit/version/platform, and suggested mitigation.

Do not include real passwords, tokens, private keys, or personal data.

## Response expectations

We will acknowledge reports as soon as reasonably possible, investigate, coordinate a fix, and publish an advisory when appropriate. Please allow time for a fix before public disclosure.

## Security design requirements

- No custom cryptographic algorithms.
- Authenticated encryption and reviewed key derivation.
- Unique random salts and nonces where required by the selected construction.
- No plaintext secrets in logs, telemetry, crash reports, or exported diagnostic bundles.
- Explicit vault locking, memory-handling, backup, and recovery behavior.
- Dependency review and security-focused tests before stable release.
