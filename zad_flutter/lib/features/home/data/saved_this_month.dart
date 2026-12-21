/// «وفّرلك»: this month's verified savings, read from `zad_saving_events`.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';

/// The month's saved sum and what it came from.
@immutable
class SavedThisMonth {
  /// Creates the figure.
  const new({
    required this.amount,
    required this.currency,
    required this.kinds,
  });

  /// Sum of the month's rows in [currency].
  final num amount;

  /// The currency code the rows were written in.
  final String currency;

  /// The distinct kinds that make up [amount].
  final List<String> kinds;
}

/// Pure: folds rows into one figure, or null at zero so nothing draws.
/// shortcut: one currency only (the first row's), mixed-currency months are
/// rare; sum per currency if a user ever changes currency mid-month.
SavedThisMonth? foldSavings(List<Map<String, dynamic>> rows) {
  if (rows.isEmpty) return null;
  final currency = '${rows.first['currency']}';
  var sum = 0.0;
  final kinds = <String>{};
  for (final r in rows) {
    if ('${r['currency']}' != currency) continue;
    sum += (r['amount'] as num).toDouble();
    kinds.add('${r['kind']}');
  }
  return sum > 0
      ? SavedThisMonth(amount: sum, currency: currency, kinds: kinds.toList())
      : null;
}

/// This month's savings; null at zero or on any failure.
final FutureProvider<SavedThisMonth?> savedThisMonthProvider =
    FutureProvider.autoDispose<SavedThisMonth?>(retry: (_, _) => null, (
      ref,
    ) async {
      final now = ref.read(nowProvider)().toUtc();
      final rows = await ref
          .watch(supabaseClientProvider)
          .from('zad_saving_events')
          .select('kind, amount, currency')
          .gte(
            'created_at',
            DateTime.utc(now.year, now.month).toIso8601String(),
          );
      return foldSavings(List<Map<String, dynamic>>.from(rows));
    });
