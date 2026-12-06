import 'package:flutter_test/flutter_test.dart';
import 'package:two_password/main.dart';

void main() {
  testWidgets('shows demo vault and safety notice', (tester) async {
    await tester.pumpWidget(const TwoPasswordApp());
    expect(find.text('2Password'), findsOneWidget);
    expect(find.text('Demo vault'), findsOneWidget);
    expect(find.textContaining('Never enter real passwords'), findsOneWidget);
  });

  testWidgets('opens password generator', (tester) async {
    await tester.pumpWidget(const TwoPasswordApp());
    await tester.tap(find.text('Generator'));
    await tester.pumpAndSettle();
    expect(find.text('Generate'), findsOneWidget);
  });
}
