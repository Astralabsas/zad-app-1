/// «اتسجّل، فاضل X كاش» — the owner's rule: every cash spend says what is
/// left. The figure is the server's ledger (`zad_cash_balance`: withdrawals
/// add, cash spending subtracts), plus the cash rows still waiting in the
/// queue.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

/// What the rows not yet sent do to the cash in hand.
double unsentCashDelta(Iterable<ZadTransaction> rows) {
  var delta = 0.0;
  for (final t in rows) {
    if (!t.isPending) continue;
    if (t.transferTo == Wallet.cash) {
      delta += t.amount;
    } else if (t.transferTo == null && t.isExpense && t.wallet == Wallet.cash) {
      delta -= t.amount;
    }
  }
  return delta;
}

/// The server's cash figure for the signed-in customer, or null.
final Provider<Future<double?> Function()> serverCashProvider =
    Provider<Future<double?> Function()>(
      (ref) => () async {
        final answer = await ref
            .read(supabaseClientProvider)
            .rpc<dynamic>(
              'zad_cash_balance',
              params: <String, dynamic>{
                'p_user': ref.read(signedInUserIdProvider)(),
              },
            );
        return (answer as num?)?.toDouble();
      },
    );

/// The cash left once `spend` is paid. Ask **before** recording it, so it is
/// counted once. Null when the ledger cannot be read (offline): nothing is
/// said rather than a guess.
final Provider<Future<double?> Function(double spend)> cashLeftProvider =
    Provider<Future<double?> Function(double spend)>(
      (ref) => (spend) async {
        try {
          final unsent = unsentCashDelta(
            ref.read(transactionsRepositoryProvider).allCached(),
          );
          final server = await ref
              .read(serverCashProvider)()
              .timeout(const Duration(seconds: 3));
          return server == null ? null : server + unsent - spend;
        } on Object {
          return null;
        }
      },
    );

/// [value] with no grouping separators and at most two decimals.
String cashFigure(double value) {
  final rounded = (value * 100).round() / 100;
  return rounded == rounded.roundToDouble()
      ? rounded.toStringAsFixed(0)
      : rounded.toStringAsFixed(2);
}
