# Contributing

Thanks for helping improve 2Password.

## Before you start

- Check existing issues and discussions before opening a duplicate.
- For significant changes, open an issue first to agree on scope.
- Never include real credentials, tokens, private keys, or recovery codes in commits, screenshots, logs, or test fixtures.
- Security vulnerabilities must be reported privately as described in [SECURITY.md](SECURITY.md).

## Pull requests

1. Keep changes focused and explain the reason for the change.
2. Add or update tests for behavior changes.
3. Update documentation when behavior, setup, or security assumptions change.
4. Run formatting, static analysis, and tests relevant to the changed code.
5. Describe platform-specific behavior and known limitations.
6. Do not claim a security property without evidence and tests.

## Commit messages

Use concise imperative messages, for example: `feat: add vault entry model`, `fix: handle empty search query`, `docs: clarify encrypted backup format`, `test: cover vault lock behavior`.

## Development setup

Install Flutter stable and the Android SDK, then run `flutter pub get`, `dart format .`, `flutter analyze`, and `flutter test`. Use synthetic credentials only in tests. Portable exports are plaintext and must not be committed or shared.

## Code of conduct

Be respectful, constructive, and welcoming. Harassment, discrimination, doxxing, and sharing another person's private information are not acceptable.
