import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/budget/domain/week_summary.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

final DateTime _now = DateTime(2026, 12, 23, 12);

ZadTransaction _t(
  double amount,
  int daysAgo, {
  String? category,
  String? currency,
  bool income = false,
  bool counts = true,
}) => ZadTransaction.fromJson(<String, dynamic>{
  'id': '$amount-$daysAgo',
  'user_id': 'u',
  'amount': amount,
  'title': 't',
  'created_at': _now.subtract(Duration(days: daysAgo)).toIso8601String(),
  'wallet': 'card',
  'txn_kind': income ? 'income' : 'expense',
  'is_expense': !income,
  'category': category,
  'currency': currency,
  'counts_toward_budget': counts,
});

void main() {
  test('the change against the week before, and the top category', () {
    final w = summarizeWeek(<ZadTransaction>[
      _t(50, 1, category: 'بقالة'),
      _t(30, 2, category: 'مواصلات'),
      _t(100, 9, category: 'مطاعم'),
    ], _now)!;
    expect(w.changePct, -20);
    expect(w.topCategory, 'بقالة');
  });

  test('a first week has no change; an empty week has no card', () {
    expect(summarizeWeek(<ZadTransaction>[_t(50, 1)], _now)!.changePct, isNull);
    expect(summarizeWeek(<ZadTransaction>[_t(50, 9)], _now), isNull);
  });

  test('income, uncounted rows and other currencies are left out', () {
    expect(
      summarizeWeek(
        <ZadTransaction>[
          _t(50, 1, income: true),
          _t(50, 1, counts: false),
          _t(50, 1, currency: 'USD'),
        ],
        _now,
        currency: 'EGP',
      ),
      isNull,
    );
  });
}
