import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/budget/presentation/budget_available_card.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';

void main() {
  Future<void> pump(WidgetTester tester, BudgetView view) => tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ar'),
      localizationsDelegates: ZadL10n.localizationsDelegates,
      supportedLocales: ZadL10n.supportedLocales,
      home: Scaffold(
        body: BudgetAvailableCard(view: view, currency: 'EGP'),
      ),
    ),
  );
  const noBudget = 'لسه محددتش ميزانيتك';

  testWidgets('no answer yet is not «no budget»', (tester) async {
    await pump(tester, const BudgetView(isRefreshing: true));
    expect(find.text(noBudget), findsNothing);
    expect(find.text('لسه بيحمّل...'), findsOneWidget);

    await pump(tester, const BudgetView());
    expect(find.text(noBudget), findsNothing);
    expect(find.text('مش متاح دلوقتي'), findsOneWidget);
  });

  testWidgets('an answer without a limit says so', (tester) async {
    await pump(
      tester,
      BudgetView(snapshot: BudgetSnapshot.fromJson(const <String, dynamic>{})),
    );
    expect(find.text(noBudget), findsOneWidget);
  });

  testWidgets('leads with the money in hand, the reserved bills under it', (
    tester,
  ) async {
    await pump(
      tester,
      BudgetView(
        snapshot: BudgetSnapshot.fromJson(const <String, dynamic>{
          'remaining': 7000,
          'available': 3000,
          'committed': 4000,
        }),
      ),
    );
    expect(find.text('معاك'), findsOneWidget);
    expect(find.text('7,000'), findsOneWidget);
    expect(
      find.text('محجوز 4,000 EGP · بعد دفعه يفضل 3,000 EGP'),
      findsOneWidget,
    );
  });

  testWidgets('the summary writes money with its currency, a dash alone', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: BudgetSummaryCard(
            income: 1000,
            spent: 0,
            budget: 0,
            currency: 'ج.م',
          ),
        ),
      ),
    );
    expect(find.text('1,000 ج.م'), findsOneWidget);
    expect(find.text('0 ج.م'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });
}
