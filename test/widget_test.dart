import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/main.dart';
import 'package:app/vault_service.dart';
import 'package:app/password_strength.dart';
import 'package:app/autofill_matching.dart';

class FailingVaultStorage implements VaultStorage {
  final MemoryVaultStorage inner = MemoryVaultStorage();
  bool failWrites = false;

  @override
  Future<String?> read() => inner.read();

  @override
  Future<void> write(String value) async {
    if (failWrites) throw StateError('Simulated secure-storage write failure.');
    await inner.write(value);
  }

  @override
  Future<void> delete() => inner.delete();
}

class TestBiometricAuthenticator implements BiometricAuthenticator {
  TestBiometricAuthenticator({List<bool> results = const [true]})
    : _results = results;
  final List<bool> _results;
  int _index = 0;

  @override
  Future<bool> authenticate({required String reason}) async {
    final index = _index < _results.length ? _index : _results.length - 1;
    _index++;
    return _results[index];
  }
}

class MemoryBiometricKeyStorage implements BiometricKeyStorage {
  String? value;
  @override
  Future<bool> get isEnabled async => value != null;
  @override
  Future<void> write(String key) async => value = key;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> delete() async => value = null;
}

void main() {
  test('ten failed master-password attempts lock all unlock methods for 30 seconds', () async {
    final storage = MemoryVaultStorage();
    final attemptStorage = MemoryUnlockAttemptStorage();
    final biometric = MemoryBiometricKeyStorage();
    var now = DateTime.utc(2026, 12, 18, 12);
    final service = VaultService(
      storage: storage,
      biometricStorage: biometric,
      unlockAttemptStorage: attemptStorage,
      clock: () => now,
      memoryKiB: 1024,
      iterations: 1,
    );
    await service.initialize();
    await service.createVault('correct horse battery staple');
    await service.enableBiometricUnlock();
    await service.lock();

    for (var i = 0; i < 9; i++) {
      expect(await service.unlock('incorrect password'), isFalse);
    }
    expect(await service.failedUnlockAttempts, 9);
    expect(await service.unlock('incorrect password'), isFalse);
    expect(await service.failedUnlockAttempts, 10);
    expect(await service.unlockLockoutRemaining, VaultService.unlockLockoutDuration);
    service.dispose();

    // A fresh service instance simulates closing and reopening the app.
    final restarted = VaultService(
      storage: storage,
      biometricStorage: biometric,
      unlockAttemptStorage: attemptStorage,
      clock: () => now,
      memoryKiB: 1024,
      iterations: 1,
    );
    await restarted.initialize();
    expect(await restarted.unlock('correct horse battery staple'), isFalse);
    expect(await restarted.unlockWithBiometrics(), isFalse);

    now = now.add(const Duration(seconds: 31));
    expect(await restarted.unlockLockoutRemaining, Duration.zero);
    expect(await restarted.unlock('correct horse battery staple'), isTrue);
    expect(await restarted.failedUnlockAttempts, 0);
    restarted.dispose();
  });

  test('reset deletes encrypted vault and biometric key and clears memory', () async {
    final storage = MemoryVaultStorage();
    final biometric = MemoryBiometricKeyStorage();
    final service = VaultService(
      storage: storage,
      biometricStorage: biometric,
      unlockAttemptStorage: MemoryUnlockAttemptStorage(),
      memoryKiB: 1024,
      iterations: 1,
    );
    await service.initialize();
    await service.createVault('correct horse battery staple');
    await service.addEntry(
      title: 'Private',
      username: 'user@example.com',
      password: 'device-only-secret',
      notes: '',
    );
    await service.enableBiometricUnlock();
    expect(biometric.value, isNotNull);

    await service.resetVault();

    expect(storage.value, isNull);
    expect(biometric.value, isNull);
    expect(service.hasVault, isFalse);
    expect(service.isUnlocked, isFalse);
    expect(service.entries, isEmpty);
    expect(service.deletedEntries, isEmpty);
    expect(service.authenticatorCodes, isEmpty);
    expect(service.passkeys, isEmpty);
    service.dispose();
  });

  test(
    'password changes retain the previous password inside the encrypted vault',
    () async {
      final storage = MemoryVaultStorage();
      final service = VaultService(
        storage: storage,
        memoryKiB: 1024,
        iterations: 1,
      );
      await service.initialize();
      await service.createVault('correct horse battery staple');
      await service.addEntry(
        title: 'Mail',
        username: 'user@example.com',
        password: 'First-secret-123!',
        notes: '',
      );
      final id = service.entries.single['id'] as String;
      await service.updateEntry(
        id: id,
        title: 'Mail',
        username: 'user@example.com',
        password: 'Second-secret-456!',
        notes: '',
        category: 'Personal',
      );
      expect(service.entries.single['passwordHistory'], hasLength(1));
      expect(
        service.entries.single['passwordHistory'].single['password'],
        'First-secret-123!',
      );
      expect(storage.value, isNot(contains('First-secret-123!')));
      await service.lock();
      expect(await service.unlock('correct horse battery staple'), isTrue);
      expect(
        service.entries.single['passwordHistory'].single['password'],
        'First-secret-123!',
      );
      await service.updateEntry(
        id: id,
        title: 'Mail',
        username: 'user@example.com',
        password: 'Second-secret-456!',
        notes: '',
        category: 'Personal',
      );
      expect(service.entries.single['passwordHistory'], hasLength(1));
      service.dispose();
    },
  );

  test(
    'portable JSON preserves encrypted-vault password history metadata',
    () async {
      final source = VaultService(
        storage: MemoryVaultStorage(),
        memoryKiB: 1024,
        iterations: 1,
      );
      await source.initialize();
      await source.createVault('source master password 123');
      await source.addEntry(
        title: 'Mail',
        username: 'a',
        password: 'Old-secret-123!',
        notes: '',
      );
      final id = source.entries.single['id'] as String;
      await source.updateEntry(
        id: id,
        title: 'Mail',
        username: 'a',
        password: 'New-secret-456!',
        notes: '',
        category: 'Personal',
      );
      final json = source.exportPortableJson();
      final destination = VaultService(
        storage: MemoryVaultStorage(),
        memoryKiB: 1024,
        iterations: 1,
      );
      await destination.initialize();
      await destination.createVault('destination master password 456');
      await destination.importPortableData('json', utf8.encode(json));
      expect(destination.entries.single['passwordHistory'], hasLength(1));
      expect(
        destination.entries.single['passwordHistory'].single['password'],
        'Old-secret-123!',
      );
      source.dispose();
      destination.dispose();
    },
  );

  test('password history is capped at ten previous values', () async {
    final service = VaultService(
      storage: MemoryVaultStorage(),
      memoryKiB: 1024,
      iterations: 1,
    );
    await service.initialize();
    await service.createVault('correct horse battery staple');
    await service.addEntry(
      title: 'Mail',
      username: '',
      password: 'Password-00!',
      notes: '',
    );
    final id = service.entries.single['id'] as String;
    for (var i = 1; i <= 12; i++) {
      await service.updateEntry(
        id: id,
        title: 'Mail',
        username: '',
        password: 'Password-${i.toString().padLeft(2, '0')}!',
        notes: '',
        category: 'Uncategorized',
      );
    }
    expect(service.entries.single['passwordHistory'], hasLength(10));
    expect(
      service.entries.single['passwordHistory'].first['password'],
      'Password-11!',
    );
    service.dispose();
  });

  test(
    'password strength feedback flags common and rewards long varied passwords',
    () {
      expect(assessPasswordStrength('').label, 'Not set');
      expect(assessPasswordStrength('password123').score, 0);
      expect(
        assessPasswordStrength('Maple!Orbit7-Cobalt-River').score,
        greaterThan(assessPasswordStrength('abc123').score),
      );
    },
  );

  test(
    'Autofill matching requires exact verified domains and trusted package IDs',
    () {
      expect(
        matchesVerifiedWebDomain(
          'https://www.example.com/login',
          'example.com',
        ),
        isTrue,
      );
      expect(
        matchesVerifiedWebDomain(
          'https://example.com.attacker.test',
          'example.com',
        ),
        isFalse,
      );
      expect(
        matchesVerifiedWebDomain('https://example.com', 'evil-example.com'),
        isFalse,
      );
      expect(
        matchesTrustedAppPackage('com.example.mail', 'com.example.mail'),
        isTrue,
      );
      expect(
        matchesTrustedAppPackage('com.example.mail', 'com.example.mail.fake'),
        isFalse,
      );
    },
  );

  testWidgets('password strength summary is exposed to screen readers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PasswordStrengthIndicator(
            password: 'Maple!Orbit7-Cobalt-River',
          ),
        ),
      ),
    );
    expect(
      find.bySemanticsLabel(RegExp(r'Password strength: Very strong')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets(
    'password strength feedback fits a compact screen with larger text',
    (tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(320, 568),
            textScaler: TextScaler.linear(1.5),
          ),
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(12),
                child: PasswordStrengthIndicator(
                  password: 'Maple!Orbit7-Cobalt-River',
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Strength estimate'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test('biometric unlock restores the vault using a protected key', () async {
    final storage = MemoryVaultStorage();
    final biometric = MemoryBiometricKeyStorage();
    final service = VaultService(
      storage: storage,
      biometricStorage: biometric,
      biometricAuthenticator: TestBiometricAuthenticator(),
      memoryKiB: 1024,
      iterations: 1,
    );
    await service.initialize();
    await service.createVault('correct horse battery staple');
    await service.addEntry(
      title: 'Biometric test',
      username: 'user@example.com',
      password: 'private-secret',
      notes: '',
    );
    await service.enableBiometricUnlock();
    expect(await service.biometricUnlockEnabled, isTrue);
    await service.lock();
    expect(await service.unlockWithBiometrics(), isTrue);
    expect(service.entries.single['password'], 'private-secret');
    await service.disableBiometricUnlock();
    expect(await service.biometricUnlockEnabled, isFalse);
    service.dispose();
  });

  test(
    'biometric unlock refuses access when authentication is cancelled',
    () async {
      final storage = MemoryVaultStorage();
      final biometric = MemoryBiometricKeyStorage();
      final service = VaultService(
        storage: storage,
        biometricStorage: biometric,
        biometricAuthenticator: TestBiometricAuthenticator(
          results: [true, false],
        ),
        memoryKiB: 1024,
        iterations: 1,
      );
      await service.initialize();
      await service.createVault('correct horse battery staple');
      await service.enableBiometricUnlock();
      await service.lock();
      expect(await service.unlockWithBiometrics(), isFalse);
      expect(service.isUnlocked, isFalse);
      service.dispose();
    },
  );

  test(
    'standalone authenticator secrets remain inside encrypted vault',
    () async {
      const seed = 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ';
      final storage = MemoryVaultStorage();
      final service = VaultService(
        storage: storage,
        memoryKiB: 1024,
        iterations: 1,
      );
      await service.initialize();
      await service.createVault('correct horse battery staple');
      await service.addAuthenticatorCode(
        issuer: 'Mail',
        account: 'me@example.com',
        secret: seed,
      );
      expect(service.entries, isEmpty);
      expect(service.authenticatorCodes.single['secret'], seed);
      expect(storage.value, isNot(contains(seed)));
      await service.lock();
      expect(await service.unlock('correct horse battery staple'), isTrue);
      expect(service.authenticatorCodes.single['secret'], seed);
      service.dispose();
    },
  );

  test('vault encrypts, locks, and restores saved entries', () async {
    final storage = MemoryVaultStorage();
    final first = VaultService(
      storage: storage,
      memoryKiB: 1024,
      iterations: 1,
    );
    await first.initialize();
    expect(first.hasVault, isFalse);
    await first.createVault('correct horse battery staple');
    await first.addEntry(
      title: 'Example',
      username: 'user@example.com',
      password: 'not-a-real-password',
      notes: 'test record',
    );
    expect(first.entries, hasLength(1));
    expect(storage.value, isNot(contains('not-a-real-password')));
    await first.lock();
    expect(first.isUnlocked, isFalse);

    final second = VaultService(
      storage: storage,
      memoryKiB: 1024,
      iterations: 1,
    );
    await second.initialize();
    expect(await second.unlock('wrong password'), isFalse);
    expect(await second.unlock('correct horse battery staple'), isTrue);
    expect(second.entries.single['title'], 'Example');
    expect(second.entries.single['password'], 'not-a-real-password');
    first.dispose();
    second.dispose();
  });

  test(
    'edits entries and preserves categories across lock and unlock',
    () async {
      final storage = MemoryVaultStorage();
      final service = VaultService(
        storage: storage,
        memoryKiB: 1024,
        iterations: 1,
      );
      await service.initialize();
      await service.createVault('correct horse battery staple');
      await service.addEntry(
        title: 'Personal mail',
        username: 'me@example.com',
        password: 'old-secret',
        notes: 'original note',
        category: 'Personal',
      );
      final id = service.entries.single['id'] as String;
      await service.updateEntry(
        id: id,
        title: 'Work mail',
        username: 'work@example.com',
        password: 'new-secret',
        notes: 'updated note',
        category: 'Work',
      );
      expect(service.entries.single['title'], 'Work mail');
      expect(service.entries.single['category'], 'Work');
      expect(storage.value, isNot(contains('new-secret')));
      await service.lock();
      expect(await service.unlock('correct horse battery staple'), isTrue);
      expect(service.entries.single['password'], 'new-secret');
      expect(service.entries.single['category'], 'Work');
      service.dispose();
    },
  );

  test('failed vault creation leaves the app in setup state', () async {
    final storage = FailingVaultStorage()..failWrites = true;
    final service = VaultService(
      storage: storage,
      memoryKiB: 1024,
      iterations: 1,
    );
    await service.initialize();

    await expectLater(
      service.createVault('correct horse battery staple'),
      throwsA(isA<StateError>()),
    );

    expect(service.hasVault, isFalse);
    expect(service.isUnlocked, isFalse);
    expect(service.entries, isEmpty);
    expect(await storage.read(), isNull);
    service.dispose();
  });

  test('failed entry writes roll back in-memory mutations', () async {
    final storage = FailingVaultStorage();
    final service = VaultService(
      storage: storage,
      memoryKiB: 1024,
      iterations: 1,
    );
    await service.initialize();
    await service.createVault('correct horse battery staple');

    storage.failWrites = true;
    await expectLater(
      service.addEntry(
        title: 'Uncommitted',
        username: 'user@example.com',
        password: 'secret',
        notes: '',
      ),
      throwsA(isA<StateError>()),
    );
    expect(service.entries, isEmpty);

    storage.failWrites = false;
    await service.addEntry(
      title: 'Saved entry',
      username: 'user@example.com',
      password: 'original-secret',
      notes: 'keep this',
    );
    final id = service.entries.single['id'] as String;

    storage.failWrites = true;
    await expectLater(
      service.updateEntry(
        id: id,
        title: 'Unsaved edit',
        username: 'changed@example.com',
        password: 'changed-secret',
        notes: 'changed',
        category: 'Work',
      ),
      throwsA(isA<StateError>()),
    );
    expect(service.entries.single['title'], 'Saved entry');
    expect(service.entries.single['password'], 'original-secret');

    await expectLater(service.toggleFavorite(id), throwsA(isA<StateError>()));
    expect(service.entries.single['favorite'], isFalse);

    await expectLater(service.deleteEntry(id), throwsA(isA<StateError>()));
    expect(service.entries, hasLength(1));
    expect(service.entries.single['title'], 'Saved entry');

    storage.failWrites = false;
    await service.lock();
    expect(await service.unlock('correct horse battery staple'), isTrue);
    expect(service.entries.single['title'], 'Saved entry');
    expect(service.entries.single['password'], 'original-secret');
    expect(service.entries.single['favorite'], isFalse);
    service.dispose();
  });

  test('rejects unsupported encrypted vault metadata', () async {
    final storage = MemoryVaultStorage();
    final creator = VaultService(
      storage: storage,
      memoryKiB: 1024,
      iterations: 1,
    );
    await creator.initialize();
    await creator.createVault('correct horse battery staple');

    final envelope = jsonDecode(storage.value!) as Map<String, dynamic>;
    envelope['cipher'] = 'unsupported-cipher';
    storage.value = jsonEncode(envelope);

    final reader = VaultService(
      storage: storage,
      memoryKiB: 1024,
      iterations: 1,
    );
    await reader.initialize();
    expect(await reader.unlock('correct horse battery staple'), isFalse);
    expect(reader.isUnlocked, isFalse);
    creator.dispose();
    reader.dispose();
  });

  testWidgets('shows master password setup for a new vault', (tester) async {
    final service = VaultService(
      storage: MemoryVaultStorage(),
      memoryKiB: 1024,
      iterations: 1,
    );
    await service.initialize();
    await tester.pumpWidget(TwoPasswordApp(service: service));
    await tester.pumpAndSettle();
    expect(find.text('Create encrypted vault'), findsOneWidget);
    expect(find.text('Master password'), findsOneWidget);
    expect(find.text('Restore from encrypted backup'), findsOneWidget);
  });

  testWidgets(
    'generator exposes all character groups and generates selected types',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: GeneratorPanel())),
      );
      expect(find.text('Include uppercase (A–Z)'), findsOneWidget);
      expect(find.text('Include lowercase (a–z)'), findsOneWidget);
      expect(find.text('Include numbers (0–9)'), findsOneWidget);
      expect(find.text('Include symbols (!@#)'), findsOneWidget);

      await tester.tap(find.text('Include lowercase (a–z)'));
      await tester.tap(find.text('Include numbers (0–9)'));
      await tester.tap(find.text('Include symbols (!@#)'));
      await tester.pump();
      await tester.tap(find.text('Generate'));
      await tester.pump();
      final generated = tester
          .widget<SelectableText>(find.byType(SelectableText).first)
          .data!;
      expect(generated, isNotEmpty);
      expect(generated, generated.toUpperCase());
      expect(generated, hasLength(20));
    },
  );

  test('background auto-lock expires at five minutes', () {
    final lastInteraction = DateTime(2026, 12, 7, 12);
    expect(
      isIdleLockExpired(
        lastInteraction,
        lastInteraction.add(const Duration(minutes: 4, seconds: 59)),
      ),
      isFalse,
    );
    expect(
      isIdleLockExpired(
        lastInteraction,
        lastInteraction.add(const Duration(minutes: 5)),
      ),
      isTrue,
    );
    expect(
      isIdleLockExpired(
        lastInteraction,
        lastInteraction.add(const Duration(minutes: 6)),
      ),
      isTrue,
    );
  });

  test(
    'secure notes identities and payment cards persist and survive encrypted backup',
    () async {
      final source = VaultService(
        storage: MemoryVaultStorage(),
        memoryKiB: 1024,
        iterations: 1,
        backupMemoryKiB: 1024,
        backupIterations: 1,
      );
      await source.initialize();
      await source.createVault('typed vault master password 123');
      await source.addEntry(
        title: 'Private note',
        username: '',
        password: '',
        notes: 'private note body',
        type: 'secureNote',
        fields: const {'note': 'private note body'},
      );
      await source.addEntry(
        title: 'Personal identity',
        username: '',
        password: '',
        notes: '',
        type: 'identity',
        fields: const {'fullName': 'Example User', 'email': 'user@example.com'},
      );
      await source.addEntry(
        title: 'Everyday card',
        username: '',
        password: '',
        notes: '',
        type: 'paymentCard',
        fields: const {
          'cardholder': 'Example User',
          'cardNumber': '4111111111111111',
          'securityCode': '123',
        },
      );

      expect(
        source.entries.map((e) => e['type']),
        containsAll(['secureNote', 'identity', 'paymentCard']),
      );
      final backup = await source.exportEncryptedBackup(
        'typed backup password 123',
      );
      expect(backup, isNot(contains('4111111111111111')));
      expect(backup, isNot(contains('private note body')));

      final target = VaultService(
        storage: MemoryVaultStorage(),
        memoryKiB: 1024,
        iterations: 1,
        backupMemoryKiB: 1024,
        backupIterations: 1,
      );
      await target.initialize();
      await target.createVault('another master password 123');
      await target.restoreEncryptedBackup(backup, 'typed backup password 123');
      expect(target.entries, hasLength(3));
      expect(
        target.entries.firstWhere(
          (e) => e['type'] == 'paymentCard',
        )['fields']['cardNumber'],
        '4111111111111111',
      );
      expect(
        target.entries.firstWhere(
          (e) => e['type'] == 'secureNote',
        )['fields']['note'],
        'private note body',
      );
      source.dispose();
      target.dispose();
    },
  );

  test('encrypted backup restores logins and authenticator codes', () async {
    final sourceStorage = MemoryVaultStorage();
    final source = VaultService(
      storage: sourceStorage,
      memoryKiB: 1024,
      iterations: 1,
      backupMemoryKiB: 1024,
      backupIterations: 1,
    );
    await source.initialize();
    await source.createVault('source master password 123');
    await source.addEntry(
      title: 'Mail',
      username: 'user@example.com',
      password: 'private-password-value',
      notes: 'private note',
      category: 'Personal',
    );
    await source.addAuthenticatorCode(
      issuer: 'Example',
      account: 'user@example.com',
      secret: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
    );
    final backup = await source.exportEncryptedBackup(
      'separate backup password 123',
    );
    expect(backup, isNot(contains('private-password-value')));
    expect(backup, isNot(contains('GEZDGNBVGY3TQOJQ')));

    final target = VaultService(
      storage: MemoryVaultStorage(),
      memoryKiB: 1024,
      iterations: 1,
      backupMemoryKiB: 1024,
      backupIterations: 1,
    );
    await target.initialize();
    await target.createVault('target master password 123');
    await target.restoreEncryptedBackup(backup, 'separate backup password 123');
    expect(target.entries.single['password'], 'private-password-value');
    expect(
      target.authenticatorCodes.single['secret'],
      'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
    );

    await expectLater(
      target.restoreEncryptedBackup(backup, 'incorrect backup password'),
      throwsA(anything),
    );
    expect(target.entries.single['password'], 'private-password-value');
    source.dispose();
    target.dispose();
  });

  test('backup recovery replaces the lost master password safely', () async {
    final backupSource = VaultService(
      storage: MemoryVaultStorage(),
      memoryKiB: 1024,
      iterations: 1,
      backupMemoryKiB: 1024,
      backupIterations: 1,
    );
    await backupSource.initialize();
    await backupSource.createVault('original master password 123');
    await backupSource.addEntry(
      title: 'Recovered login',
      username: 'recovery@example.com',
      password: 'recovered-secret',
      notes: '',
    );
    await backupSource.addEntry(
      title: 'Deleted before backup',
      username: '',
      password: '',
      notes: '',
    );
    final deletedId =
        backupSource.entries.firstWhere(
              (entry) => entry['title'] == 'Deleted before backup',
            )['id']
            as String;
    await backupSource.deleteEntry(deletedId);
    final backup = await backupSource.exportEncryptedBackup(
      'backup recovery password 123',
    );

    final local = VaultService(
      storage: MemoryVaultStorage(),
      biometricStorage: MemoryBiometricKeyStorage(),
      memoryKiB: 1024,
      iterations: 1,
      backupMemoryKiB: 1024,
      backupIterations: 1,
    );
    await local.initialize();
    await local.createVault('forgotten master password 123');
    await local.addEntry(
      title: 'Old local item',
      username: 'old@example.com',
      password: 'old-secret',
      notes: '',
    );
    await local.lock();

    await local.recoverEncryptedBackup(
      backup: backup,
      backupPassword: 'backup recovery password 123',
      newMasterPassword: 'new master password 456',
    );
    expect(local.isUnlocked, isTrue);
    expect(local.entries.single['password'], 'recovered-secret');
    expect(local.deletedEntries.single['title'], 'Deleted before backup');
    await local.lock();
    expect(await local.unlock('forgotten master password 123'), isFalse);
    expect(await local.unlock('new master password 456'), isTrue);
    expect(local.entries.single['password'], 'recovered-secret');
    expect(local.deletedEntries.single['title'], 'Deleted before backup');
    backupSource.dispose();
    local.dispose();
  });

  test('trash restores and permanently deletes encrypted entries', () async {
    final service = VaultService(
      storage: MemoryVaultStorage(),
      memoryKiB: 1024,
      iterations: 1,
    );
    await service.initialize();
    await service.createVault('correct horse battery staple');
    await service.addEntry(
      title: 'Trash test',
      username: 'user',
      password: 'private-password-value',
      notes: '',
    );
    final id = service.entries.single['id'] as String;
    await service.deleteEntry(id);
    expect(service.entries, isEmpty);
    expect(service.deletedEntries.single['id'], id);
    await service.lock();
    expect(await service.unlock('correct horse battery staple'), isTrue);
    expect(service.deletedEntries.single['id'], id);
    await service.restoreEntry(id);
    expect(service.entries.single['id'], id);
    expect(service.deletedEntries, isEmpty);
    await service.deleteEntry(id);
    await service.permanentlyDeleteEntry(id);
    expect(service.deletedEntries, isEmpty);
    service.dispose();
  });
  test('password monitor detects reused weak and common passwords', () async {
    final service = VaultService(
      storage: MemoryVaultStorage(),
      memoryKiB: 1024,
      iterations: 1,
    );
    await service.initialize();
    await service.createVault('correct horse battery staple');
    await service.addEntry(
      title: 'First',
      username: 'a',
      password: 'password123',
      notes: '',
    );
    await service.addEntry(
      title: 'Second',
      username: 'b',
      password: 'password123',
      notes: '',
    );
    expect(service.recentPasswordNotifications, isEmpty);
    final findings = service.scanPasswordMonitor();
    expect(findings.where((f) => f['kind'] == 'Reused password'), hasLength(2));
    expect(findings.where((f) => f['kind'] == 'Weak password'), hasLength(2));
    expect(findings.where((f) => f['kind'] == 'Common password'), hasLength(2));
    expect(findings.toString(), isNot(contains('password123')));
    expect(service.recentPasswordNotifications, hasLength(findings.length));
    await service.lock();
    expect(service.recentPasswordNotifications, isEmpty);
    service.dispose();
  });

  test(
    'portable JSON CSV and ZIP exports import encrypted vault records',
    () async {
      final source = VaultService(
        storage: MemoryVaultStorage(),
        memoryKiB: 1024,
        iterations: 1,
      );
      await source.initialize();
      await source.createVault('correct horse battery staple');
      await source.addEntry(
        title: 'Mail, personal',
        username: 'user@example.com',
        password: 'portable-secret',
        notes: 'line one\nline two',
        fields: const {'website': 'https://example.com/login'},
      );
      await source.addAuthenticatorCode(
        issuer: 'Example',
        account: 'user@example.com',
        secret: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
      );
      final json = source.exportPortableJson();
      final csv = source.exportPortableCsv();
      final zip = await source.exportPortableZip();
      for (final data in [
        ('json', utf8.encode(json)),
        ('csv', utf8.encode(csv)),
        ('zip', zip),
      ]) {
        final target = VaultService(
          storage: MemoryVaultStorage(),
          memoryKiB: 1024,
          iterations: 1,
        );
        await target.initialize();
        await target.createVault('another correct horse battery');
        await target.importPortableData(data.$1, data.$2);
        expect(target.entries, hasLength(1));
        expect(target.entries.single['title'], 'Mail, personal');
        expect(target.entries.single['password'], 'portable-secret');
        expect(
          target.entries.single['fields']['website'],
          'https://example.com/login',
        );
        expect(target.entries.single['notes'], 'line one\nline two');
        expect(target.authenticatorCodes, hasLength(1));
        expect(
          target.authenticatorCodes.single['secret'],
          'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
        );
        target.dispose();
      }
      source.dispose();
    },
  );

  test('Bitwarden-style CSV login row preserves TOTP and website fields', () async {
    final service = VaultService(
      storage: MemoryVaultStorage(),
      memoryKiB: 1024,
      iterations: 1,
    );
    await service.initialize();
    await service.createVault('correct horse battery staple');
    const csv =
        'folder,favorite,type,name,notes,login_uri,login_username,login_password,login_totp\n'
        'Personal,true,login,Example,Note,https://example.com,user@example.com,password123,GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ\n';
    await service.importPortableData('csv', utf8.encode(csv));
    expect(service.entries.single['title'], 'Example');
    expect(service.entries.single['fields']['website'], 'https://example.com');
    expect(service.authenticatorCodes, hasLength(1));
    service.dispose();
  });

  test(
    'portable import rejects malformed data without changing vault',
    () async {
      final service = VaultService(
        storage: MemoryVaultStorage(),
        memoryKiB: 1024,
        iterations: 1,
      );
      await service.initialize();
      await service.createVault('correct horse battery staple');
      await service.addEntry(
        title: 'Existing',
        username: 'user',
        password: 'safe',
        notes: '',
      );
      await expectLater(
        service.importPortableData(
          'json',
          utf8.encode('{"entries":"invalid"}'),
        ),
        throwsA(isA<FormatException>()),
      );
      expect(service.entries, hasLength(1));
      expect(service.entries.single['title'], 'Existing');
      service.dispose();
    },
  );

  test(
    'login website URL is encrypted and preserved across vault reopen',
    () async {
      final storage = MemoryVaultStorage();
      final service = VaultService(
        storage: storage,
        memoryKiB: 1024,
        iterations: 1,
      );
      await service.initialize();
      await service.createVault('correct horse battery staple');
      await service.addEntry(
        title: 'Website login',
        username: 'user@example.com',
        password: 'a-long-private-password',
        notes: '',
        fields: const {
          'username': 'user@example.com',
          'password': 'a-long-private-password',
          'website': 'https://example.com/login',
        },
      );
      expect(storage.value, isNot(contains('https://example.com/login')));
      await service.lock();
      expect(await service.unlock('correct horse battery staple'), isTrue);
      expect(
        service.entries.single['fields']['website'],
        'https://example.com/login',
      );
      service.dispose();
    },
  );
}
