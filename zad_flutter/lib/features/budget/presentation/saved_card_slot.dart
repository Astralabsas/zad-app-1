/// «وفّرلك» on the Today page: drawn only when a verified saving exists.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/budget/data/saved_this_month.dart';
import 'package:zad/features/budget/presentation/zad_saved_card.dart';
import 'package:zad/shared/market/domain/market.dart';

/// The card, or nothing at zero, while loading or on failure.
class SavedCardSlot extends ConsumerWidget {
  /// Creates the slot.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedThisMonthProvider).value;
    if (saved == null) return const SizedBox.shrink();
    final l = context.l10n;
    final reasons = <String>[
      for (final k in saved.kinds)
        switch (k) {
          'cheaper_price' => l.savedReasonCheaperPrice,
          'avoided_waste' => l.savedReasonAvoidedWaste,
          'cancelled_sub' => l.savedReasonCancelledSub,
          'avoided_duplicate' => l.savedReasonAvoidedDuplicate,
          _ => '',
        },
    ].where((s) => s.isNotEmpty).toList();
    return ZadSavedCard(
      tokens: zadLookTokens(ref.watch(zadLookProvider)),
      title: l.savedCardTitle,
      amount: NumberFormat('#,##0', 'en').format(saved.amount),
      currency: currencyLabel(
        saved.currency,
        arabic: Localizations.localeOf(context).languageCode == 'ar',
      ),
      reasons: reasons,
    );
  }
}
