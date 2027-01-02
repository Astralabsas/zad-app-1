import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/budget/domain/category_budgets.dart';
import 'package:zad/features/budget/presentation/budget_categories.dart';
import 'package:zad/shared/budget/application/category_budgets_controller.dart';
import 'package:zad/shared/budget/data/category_budgets_store.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

class _Budgets extends CategoryBudgetsController {
  @override
  Map<String, double> build() => const <String, double>{};

  @override
  Future<void> set(String category, double amount) async {}
}

class _Remote implements BehaviorAnalysisRemote {
  @override
  Future<BehaviorAnalysis> analyze({
    required String userId,
    required String category,
    required String transactions,
  }) async => const BehaviorAnalysis(
    insight: 'أكلك زاد',
    trend: 'increasing',
    tip: '',
    predictedNext: 0,
  );
}

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  final category = kStandardCategories.first;
  final lines = <CategoryLine>[(category: category, budget: 100, spent: 40)];

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    ProviderScope(
      overrides: [
        categoryBudgetsProvider.overrideWith(_Budgets.new),
        signedInUserIdProvider.overrideWithValue(() => 'u1'),
        behaviorAnalysisRemoteProvider.overrideWithValue(_Remote()),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: BudgetCategories(
            lines: lines,
            currency: 'EGP',
            rows: const <ZadTransaction>[],
          ),
        ),
      ),
    ),
  );

  testWidgets('the set-category button opens the new-budget dialog', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.widgetWithText(TextButton, l.financesSetCategory));
    await tester.pumpAndSettle();
    expect(find.text(l.financesSetCategoryBudget), findsOneWidget);
  });

  testWidgets('tapping a category row opens its edit dialog', (tester) async {
    await pump(tester);
    await tester.tap(find.text(category));
    await tester.pumpAndSettle();
    expect(find.text(l.financesEditCategoryBudget(category)), findsOneWidget);
  });

  testWidgets('the smart analysis button opens that category insight', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byTooltip(l.financesSmartAnalysis));
    await tester.pumpAndSettle();
    expect(find.text(l.financesInsightTitle(category)), findsOneWidget);
    expect(find.text('أكلك زاد'), findsOneWidget);
  });
}
