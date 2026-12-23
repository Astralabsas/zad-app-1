import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/market/application/shown_currency.dart';

class _Budget extends BudgetController {
  @override
  BudgetView build() => BudgetView(
    snapshot: BudgetSnapshot.fromJson(const <String, dynamic>{
      'currency': 'EGP',
    }),
  );
}

String _shown(String language) {
  final container = ProviderContainer(
    overrides: [
      budgetControllerProvider.overrideWith(_Budget.new),
      appLocaleProvider.overrideWithValue(Locale(language)),
    ],
  );
  addTearDown(container.dispose);
  return container.read(shownCurrencyProvider);
}

void main() {
  test('the budget currency is the symbol in Arabic, the code in English', () {
    expect(_shown('ar'), 'ج.م');
    expect(_shown('en'), 'EGP');
  });
}
