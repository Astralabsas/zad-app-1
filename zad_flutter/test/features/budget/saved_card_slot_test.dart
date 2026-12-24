import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/budget/data/saved_this_month.dart';
import 'package:zad/features/budget/presentation/saved_card_slot.dart';

Future<void> _pump(WidgetTester tester, SavedThisMonth? saved) =>
    tester.pumpWidget(
      ProviderScope(
        overrides: [savedThisMonthProvider.overrideWith((ref) => saved)],
        child: const MaterialApp(
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(body: SavedCardSlot()),
        ),
      ),
    );

void main() {
  test('foldSavings is null at zero and sums one currency', () {
    expect(foldSavings(const []), isNull);
    final s = foldSavings([
      {'kind': 'cancelled_sub', 'amount': 55, 'currency': 'SAR'},
      {'kind': 'cheaper_price', 'amount': 10.5, 'currency': 'SAR'},
      {'kind': 'cheaper_price', 'amount': 99, 'currency': 'EGP'},
    ])!;
    expect(s.amount, 65.5);
    expect(s.kinds, ['cancelled_sub', 'cheaper_price']);
  });

  testWidgets('hidden when nothing was saved', (tester) async {
    await _pump(tester, null);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('saved-card')), findsNothing);
  });

  testWidgets('drawn when a verified saving exists', (tester) async {
    await _pump(
      tester,
      const SavedThisMonth(
        amount: 55,
        currency: 'SAR',
        kinds: ['cancelled_sub'],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('saved-card')), findsOneWidget);
    expect(find.textContaining('55'), findsOneWidget);
  });
}
