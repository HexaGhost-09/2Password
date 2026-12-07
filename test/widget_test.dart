import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/main.dart';
import 'package:app/vault_service.dart';

void main() {
  test('vault encrypts, locks, and restores saved entries', () async {
    final storage = MemoryVaultStorage();
    final first = VaultService(storage: storage, memoryKiB: 1024, iterations: 1);
    await first.initialize();
    expect(first.hasVault, isFalse);
    await first.createVault('correct horse battery staple');
    await first.addEntry(title: 'Example', username: 'user@example.com',
      password: 'not-a-real-password', notes: 'test record');
    expect(first.entries, hasLength(1));
    expect(storage.value, isNot(contains('not-a-real-password')));
    await first.lock();
    expect(first.isUnlocked, isFalse);

    final second = VaultService(storage: storage, memoryKiB: 1024, iterations: 1);
    await second.initialize();
    expect(second.hasVault, isTrue);
    expect(await second.unlock('wrong password'), isFalse);
    expect(await second.unlock('correct horse battery staple'), isTrue);
    expect(second.entries.single['title'], 'Example');
    expect(second.entries.single['password'], 'not-a-real-password');
    first.dispose();
    second.dispose();
  });

  test('edits entries and preserves categories across lock and unlock', () async {
    final storage = MemoryVaultStorage();
    final service = VaultService(storage: storage, memoryKiB: 1024, iterations: 1);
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
  });

  testWidgets('shows master password setup for a new vault', (tester) async {
    final service = VaultService(storage: MemoryVaultStorage(), memoryKiB: 1024, iterations: 1);
    await service.initialize();
    await tester.pumpWidget(TwoPasswordApp(service: service));
    await tester.pumpAndSettle();
    expect(find.text('Create encrypted vault'), findsOneWidget);
    expect(find.text('Master password'), findsOneWidget);
  });

  testWidgets('generator exposes all character groups and generates selected types', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: GeneratorPanel())));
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
    final generated =
        tester.widget<SelectableText>(find.byType(SelectableText).first).data!;
    expect(generated, isNotEmpty);
    expect(generated, generated.toUpperCase());
    expect(generated, hasLength(20));
  });

  testWidgets('locks an unlocked vault after five background minutes on resume', (tester) async {
    var fakeNow = DateTime(2026, 12, 7, 12);
    final service = VaultService(
      storage: MemoryVaultStorage(), memoryKiB: 1024, iterations: 1);
    await service.initialize();
    await service.createVault('correct horse battery staple');
    await tester.pumpWidget(TwoPasswordApp(
      service: service,
      clock: () => fakeNow,
    ));
    await tester.pump();
    expect(service.isUnlocked, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    // Advance wall-clock time without pumping a five-minute fake timer loop.
    fakeNow = fakeNow.add(const Duration(minutes: 5));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(service.isUnlocked, isFalse);
  });
}
