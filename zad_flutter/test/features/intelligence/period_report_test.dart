import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/intelligence/domain/period_report.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

ZadTransaction _spent(
  String id,
  double amount,
  DateTime at, {
  String? forPerson,
}) => ZadTransaction.expense(
  id: id,
  userId: 'u',
  amount: amount,
  title: id,
  createdAt: at,
  wallet: Wallet.values.first,
  category: 'مقاضي',
  forPerson: forPerson,
);

void main() {
  final today = DateTime.utc(2026, 12, 5);
  final rows = <ZadTransaction>[
    _spent('a', 100, DateTime.utc(2026, 12, 5, 9)),
    _spent('b', 50, DateTime.utc(2026, 11, 29, 9), forPerson: 'سلمى'),
    _spent('old', 300, DateTime.utc(2026, 11, 28, 9)),
    _spent('future', 999, DateTime.utc(2026, 12, 6, 9)),
  ];
  PeriodReport report({String? person}) => PeriodReport.of(
    rows,
    today: today,
    local: (t) => t,
    days: 7,
    person: person,
  );

  test('counts the last seven days and compares with the seven before', () {
    final r = report();
    expect(r.count, 2);
    expect(r.total, 150);
    expect(r.previousTotal, 300);
    expect(r.changePct, -50);
    expect(r.daily, hasLength(7));
    expect(r.share(r.categories.single.$2), 100);
  });

  test('two readings are not enough to conclude anything', () {
    expect(report().enough, isFalse);
  });

  test('a person sees only what was spent for them', () {
    expect(reportPeople(rows), <String>['سلمى']);
    final r = report(person: 'سلمى');
    expect(r.total, 50);
    expect(r.changePct, isNull);
  });
}
