// «اتسجّل، فاضل X كاش»: the ledger's figure, the rows still queued, then the
// spend being recorded.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/transactions/data/cash_left.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

void main() {
  ZadTransaction spend(String id, Wallet wallet) => ZadTransaction.expense(
    id: id,
    userId: 'u',
    amount: 40,
    title: 't',
    createdAt: DateTime.utc(2026, 12, 4),
    wallet: wallet,
  );

  test('only unsent cash rows move the figure', () {
    expect(
      unsentCashDelta(<ZadTransaction>[
        spend('a', Wallet.cash).markPending(pending: true),
        spend('b', Wallet.card).markPending(pending: true),
        spend('c', Wallet.cash),
      ]),
      -40,
    );
    expect(cashFigure(751.25), '751.25');
    expect(cashFigure(100), '100');
  });

  test('an unreadable ledger says nothing', () async {
    final container = ProviderContainer(
      overrides: [
        serverCashProvider.overrideWithValue(
          () => Future<double?>.error(StateError('offline')),
        ),
      ],
    );
    addTearDown(container.dispose);
    expect(await container.read(cashLeftProvider)(50), isNull);
  });
}
