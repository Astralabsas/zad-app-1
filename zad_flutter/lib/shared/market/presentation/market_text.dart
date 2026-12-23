/// A market's currency as the screen's language writes it.
library;

import 'package:flutter/widgets.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/market/domain/market.dart';

/// `context.currencyOf(market)`.
extension MarketText on BuildContext {
  /// The Arabic symbol in Arabic, the ISO code otherwise; empty for no market.
  String currencyOf(Market? market) => market == null
      ? ''
      : currencyLabel(
          market.currency,
          arabic: l10n.localeName.startsWith('ar'),
        );
}
