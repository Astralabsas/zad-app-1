// The same cases as supabase/functions/zad-brain/dailySpend_test.ts.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/transactions/domain/daily_spend.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

final DateTime _now = DateTime.utc(2026, 12, 7, 21);

ZadTransaction _row(
  int daysAgo,
  double amount, {
  String? kind = 'expense',
  bool isExpense = true,
}) => ZadTransaction.fromJson(<String, dynamic>{
  'id': '$daysAgo-$amount-$kind-$isExpense',
  'user_id': 'u',
  'amount': amount,
  'title': 't',
  'created_at': _now.subtract(Duration(days: daysAgo)).toIso8601String(),
  'txn_kind': kind,
  'is_expense': isExpense,
});

final List<ZadTransaction> _week = <ZadTransaction>[
  for (final d in <int>[0, 2, 4, 6, 9]) _row(d, 100),
];

double? _average(List<ZadTransaction> rows) =>
    averageDailySpend(rows, now: _now);

void main() {
  test('divides by the days actually covered', () {
    expect(_average(_week), 50);
  });

  test('income and transfers are not spending', () {
    expect(
      _average(<ZadTransaction>[
        ..._week,
        _row(1, 20000, kind: 'income', isExpense: false),
        _row(1, 900, kind: 'transfer'),
        _row(1, 700, kind: null, isExpense: false),
      ]),
      50,
    );
  });

  test('older than thirty days is left out', () {
    expect(_average(<ZadTransaction>[..._week, _row(45, 9999)]), 50);
  });

  test('too little data means no number', () {
    expect(_average(_week.sublist(0, 4)), isNull);
    expect(
      _average(<ZadTransaction>[
        for (final d in <int>[0, 0, 1, 1, 2]) _row(d, 100),
      ]),
      isNull,
    );
  });
}
