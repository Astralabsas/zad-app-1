/// The one way a currency is written on the screen: [currencyLabel] in the
/// app's language («ر.س» in Arabic, the ISO code elsewhere).
///
/// Display only. What is stored, sent to the server or compared stays the
/// account's own code (`snapshot.currency`).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/market/domain/market.dart';

/// The account's currency as the app's language writes it, or empty.
final displayCurrencyProvider = Provider<String>(
  (ref) => currencyLabel(
    ref.watch(
      budgetControllerProvider.select((v) => v.snapshot?.currency ?? ''),
    ),
    arabic: ref.watch(appLocaleProvider).languageCode == 'ar',
  ),
);

/// Any other currency a row carries (an offer's, a trip's), for the screen.
extension ZadCurrencyContext on BuildContext {
  /// [currency] as this screen's language writes it; empty for none.
  String currencyText(String? currency) =>
      currencyLabel(currency ?? '', arabic: l10n.localeName.startsWith('ar'));
}
