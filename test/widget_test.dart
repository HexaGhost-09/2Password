import 'package:flutter_test/flutter_test.dart';
import 'package:two_password/main.dart';
import 'package:two_password/vault_service.dart';

void main() {
  test('vault encrypts, locks, and restores saved entries', () async {
    final storage = MemoryVaultStorage();
    final first = VaultService(storage: storage);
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

    final second = VaultService(storage: storage);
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
    final service = VaultService(storage: MemoryVaultStorage());
    await service.initialize();
    await tester.pumpWidget(TwoPasswordApp(service: service));
    await tester.pumpAndSettle();
    expect(find.text('Create encrypted vault'), findsOneWidget);
    expect(find.text('Master password'), findsOneWidget);
  });

  testWidgets('opens the password generator after vault unlock', (tester) async {
    final service = VaultService(storage: MemoryVaultStorage());
    await service.initialize();
    await service.createVault('correct horse battery staple');
    await tester.pumpWidget(TwoPasswordApp(service: service));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Generator'));
    await tester.pumpAndSettle();
    expect(find.text('Generate'), findsOneWidget);
  });
}
