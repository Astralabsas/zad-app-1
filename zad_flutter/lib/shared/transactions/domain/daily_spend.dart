/// The one definition of «average daily spend», mirroring the server's
/// `supabase/functions/zad-brain/dailySpend.ts` — change both together.
library;

import 'package:zad/shared/transactions/domain/transaction.dart';

/// How far back spending counts, today included.
const int kSpendWindowDays = 30;
const int _minExpenses = 5;
// Under a week of history, one day's shopping would read as a daily rate.
const int _minSpanDays = 7;

int _utcDay(DateTime at) =>
    (at.millisecondsSinceEpoch / Duration.millisecondsPerDay).floor();

/// Expenses only, over the days they actually cover: from the oldest one
/// inside the window to [now], both included. Days are UTC days, as on the
/// server. Null when there is not enough to go on — fewer than five expenses
/// or less than a week — so callers show nothing rather than a number.
double? averageDailySpend(
  Iterable<ZadTransaction> rows, {
  required DateTime now,
}) {
  final today = _utcDay(now);
  var total = 0.0;
  var count = 0;
  var oldest = today;
  for (final t in rows) {
    final day = _utcDay(t.createdAt);
    final age = today - day;
    if (t.kind != TxnKind.expense ||
        !t.isExpense ||
        !(t.amount > 0) ||
        age < 0 ||
        age >= kSpendWindowDays) {
      continue;
    }
    total += t.amount;
    count++;
    if (day < oldest) oldest = day;
  }
  final span = today - oldest + 1;
  if (count < _minExpenses || span < _minSpanDays) return null;
  return total / span;
}
