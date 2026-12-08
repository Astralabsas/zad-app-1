import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:zad/features/intelligence/domain/brain_report.dart';
import 'package:zad/shared/subscriptions/domain/subscription.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

ZadTransaction _spend(String id, double amount, DateTime at, {String? cat}) =>
    ZadTransaction.expense(
      id: id,
      userId: 'u',
      amount: amount,
      title: 'بقالة',
      createdAt: at,
      wallet: Wallet.card,
      category: cat,
    );

String _money(double v) => '${v.toStringAsFixed(0)} ج.م';

double _monthSpent(List<ZadTransaction> rows, DateTime today) => rows
    .where((t) => t.createdAt.month == today.month)
    .fold<double>(0, (s, t) => s + t.amount);

void main() {
  final today = DateTime.utc(2026, 9, 20);

  BrainReport build(List<ZadTransaction> rows, {double budget = 1000}) =>
      buildBrainReport(
        transactions: rows,
        recentTransactions: rows,
        now: today,
        subscriptions: <Subscription>[],
        pantryNames: const <String>[],
        categoryBudgets: const <String, double>{'البقالة': 300},
        standardCategories: const <String>['البقالة', 'أخرى'],
        budget: budget,
        // What the server would answer for these rows.
        balance: budget <= 0 ? null : budget - _monthSpent(rows, today),
        spendable: budget <= 0 ? null : budget - _monthSpent(rows, today),
        daysLeft: 11,
        today: today,
        local: (t) => t,
        predictDaysLeft: (_) => null,
        money: _money,
      );

  test('money-only health score, Kotlin thresholds', () {
    expect(
      financialHealthScore(
        budget: 1000,
        totalSpent: 950,
        overBudgetCategories: 1,
        discretionaryMonthlyCost: 0,
      ),
      100 - 30 - 8,
    );
  });

  test('«above safe» uses the one average, and says nothing without it', () {
    final week = <ZadTransaction>[
      for (var i = 0; i < 7; i++)
        _spend('w$i', 100, DateTime.utc(2026, 9, 14 + i)),
    ];
    // 700 left over 11 days is about 64 a day; the week averages 100.
    final r = build(week, budget: 1400);
    expect(r.spendingPower.currentDailyAvg, 100);
    expect(r.insights.first, contains('(100 ج.م) أعلى من الآمن'));

    final few = build(week.sublist(3), budget: 500);
    expect(few.spendingPower.currentDailyAvg, isNull);
    expect(few.insights.join(), isNot(contains('أعلى من الآمن')));
  });

  test('month totals, over-budget category and the export text', () {
    final r = build(<ZadTransaction>[
      _spend('a', 400, DateTime.utc(2026, 9, 3), cat: 'البقالة'),
      _spend('b', 100, DateTime.utc(2026, 8, 10), cat: 'البقالة'),
    ]);
    expect(r.totalSpent, 400);
    expect(r.remaining, 600);
    expect(r.categoryBreakdown.first.isOverBudget, isTrue);
    expect(r.hasEnoughData, isTrue);
    final text = buildExportText(r, today: today, money: _money);
    expect(text, contains('تقرير زاد المالي — 9/2026'));
    expect(text, contains('• البقالة: 400 ج.م من 300 (133%)'));
    expect(text, contains('تجاوزت ميزانية البقالة بـ100 ج.م'));
    expect(text.trimRight(), endsWith('— تقرير من تطبيق زاد'));
  });

  test('days-left insight uses the shared daily average, or is absent', () {
    bool lasts(String i) => i.startsWith('بمعدل إنفاقك الحالي');
    final week = <ZadTransaction>[
      for (final d in <int>[20, 18, 16, 14, 11])
        _spend('$d', 100, DateTime.utc(2026, 9, d)),
    ];
    // 500 over 11..20 September is 50 a day; 500 left lasts 10 days.
    expect(
      build(week).insights.singleWhere(lasts),
      'بمعدل إنفاقك الحالي (50 ج.م/يوم)، الرصيد يكفي 10 يوم',
    );
    expect(build(week.sublist(0, 4)).insights.where(lasts), isEmpty);
  });

  test('no ceiling: remaining unknown, not zero', () {
    final r = build(<ZadTransaction>[], budget: 0);
    expect(r.remaining, isNull);
    expect(r.spendingPower.status, 'غير محدد');
    expect(r.hasEnoughData, isFalse);
  });

  test('Arabic renders into a PDF with the bundled Cairo', () async {
    final font = pw.Font.ttf(
      (await File(
        'assets/fonts/cairo_pdf.ttf',
      ).readAsBytes()).buffer.asByteData(),
    );
    final doc = pw.Document()
      ..addPage(
        pw.Page(
          textDirection: pw.TextDirection.rtl,
          theme: pw.ThemeData.withFont(base: font),
          build: (_) => pw.Text('تقرير زاد الشهري — الصحة المالية: 62/100'),
        ),
      );
    final bytes = await doc.save();
    expect(bytes.length, greaterThan(1000));
  });
}
