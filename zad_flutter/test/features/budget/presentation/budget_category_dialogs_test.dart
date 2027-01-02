import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/budget/presentation/budget_category_dialogs.dart';
import 'package:zad/shared/budget/application/category_budgets_controller.dart';
import 'package:zad/shared/budget/data/category_budgets_store.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

class _Budgets extends CategoryBudgetsController {
  new(this.saved);

  final List<(String, double)> saved;

  @override
  Map<String, double> build() => const <String, double>{};

  @override
  Future<void> set(String category, double amount) async =>
      saved.add((category, amount));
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

  // Pumps a page with one button that runs [open], then taps the button.
  Future<List<(String, double)>> pumpOpen(
    WidgetTester tester,
    Future<void> Function(BuildContext, WidgetRef) open,
  ) async {
    final saved = <(String, double)>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoryBudgetsProvider.overrideWith(() => _Budgets(saved)),
          signedInUserIdProvider.overrideWithValue(() => 'u1'),
          behaviorAnalysisRemoteProvider.overrideWithValue(_Remote()),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => open(context, ref),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return saved;
  }

  testWidgets('saving a new category sends the chosen category and amount', (
    tester,
  ) async {
    final saved = await pumpOpen(tester, editBudgetCategory);
    expect(find.text(l.financesSetCategoryBudget), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(kStandardCategories[1]).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '250');
    await tester.tap(find.text(l.commonSave));
    await tester.pumpAndSettle();
    expect(find.text(l.financesSetCategoryBudget), findsNothing);
    expect(saved, <(String, double)>[(kStandardCategories[1], 250)]);
  });

  testWidgets('cancel closes the budget dialog and saves nothing', (
    tester,
  ) async {
    final saved = await pumpOpen(tester, editBudgetCategory);
    await tester.tap(find.text(l.commonCancel));
    await tester.pumpAndSettle();
    expect(find.text(l.financesSetCategoryBudget), findsNothing);
    expect(saved, isEmpty);
  });

  testWidgets('saving an empty amount on an existing category clears it', (
    tester,
  ) async {
    final category = kStandardCategories.first;
    final saved = await pumpOpen(
      tester,
      (context, ref) => editBudgetCategory(context, ref, category: category),
    );
    expect(find.text(l.financesEditCategoryBudget(category)), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    await tester.tap(find.text(l.commonSave));
    await tester.pumpAndSettle();
    expect(saved, <(String, double)>[(category, 0)]);
  });

  testWidgets('close on the smart analysis dialog shows and then closes it', (
    tester,
  ) async {
    final category = kStandardCategories.first;
    await pumpOpen(
      tester,
      (context, ref) =>
          showCategoryInsight(context, ref, category, const <ZadTransaction>[]),
    );
    expect(find.text(l.financesInsightTitle(category)), findsOneWidget);
    expect(find.text('أكلك زاد'), findsOneWidget);
    await tester.tap(find.text(l.commonClose));
    await tester.pumpAndSettle();
    expect(find.text(l.financesInsightTitle(category)), findsNothing);
  });
}
