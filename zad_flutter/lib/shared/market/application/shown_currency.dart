/// The budget's currency as the app's language writes it. The server sends the
/// ISO code; what is stored or sent back keeps using that code.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/market/domain/market.dart';

/// «ج.م» in Arabic, `EGP` in other languages, empty before the budget is read.
final Provider<String> shownCurrencyProvider = Provider<String>(
  (ref) => currencyLabel(
    ref.watch(
      budgetControllerProvider.select((v) => v.snapshot?.currency ?? ''),
    ),
    arabic: ref.watch(zadL10nProvider).localeName.startsWith('ar'),
  ),
);
