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

  testWidgets('shows master password setup for a new vault', (tester) async {
    final service = VaultService(storage: MemoryVaultStorage(), memoryKiB: 1024, iterations: 1);
    await service.initialize();
    await tester.pumpWidget(TwoPasswordApp(service: service));
    await tester.pumpAndSettle();
    expect(find.text('Create encrypted vault'), findsOneWidget);
    expect(find.text('Master password'), findsOneWidget);
  });

  testWidgets('opens password generator after unlocking', (tester) async {
    final service = VaultService(storage: MemoryVaultStorage(), memoryKiB: 1024, iterations: 1);
    await service.initialize();
    await service.createVault('correct horse battery staple');
    // Initialize before mounting so the app does not start on its indeterminate
    // loading indicator while the widget test waits for animations to settle.
    await service.initialize();
    await tester.pumpWidget(TwoPasswordApp(service: service));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Generator'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Generate'), findsOneWidget);
  });
}
