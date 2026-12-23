// The reports and logs built outside a widget say nothing in Arabic to an
// English or Turkish customer, given data that has no Arabic in it. The PDF's
// glyphs are checked with the library's own font parser.

import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/src/pdf/font/ttf_parser.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/brain/domain/agent_action.dart';
import 'package:zad/features/brain/domain/knowledge_map.dart';
import 'package:zad/features/brain/domain/memory_graph.dart';
import 'package:zad/features/brain/domain/mutation_summary.dart';
import 'package:zad/features/brain/presentation/knowledge_map_screen.dart';
import 'package:zad/features/brain/presentation/staff_screen.dart';
import 'package:zad/features/intelligence/data/monthly_report_pdf.dart';
import 'package:zad/features/intelligence/domain/brain_report.dart';
import 'package:zad/features/intelligence/domain/monthly_analysis.dart';
import 'package:zad/features/intelligence/domain/monthly_report.dart';
import 'package:zad/features/intelligence/presentation/behavior_card.dart';
import 'package:zad/features/intelligence/presentation/executive_dossier_sheet.dart';
import 'package:zad/shared/subscriptions/domain/subscription.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

final RegExp _arabic = RegExp('[\u0600-\u06FF]');

var _n = 0;
ZadTransaction _out(int month, int day, String title, double amount) =>
    ZadTransaction.expense(
      id: 'e${_n++}',
      userId: 'u',
      amount: amount,
      title: title,
      createdAt: DateTime.utc(2026, month, day, 12),
      wallet: Wallet.card,
      category: 'Food',
    );

/// Enough to trip every alert: repeats, costly trips, small buys, a jump on
/// last month.
final List<ZadTransaction> _rows = <ZadTransaction>[
  _out(8, 3, 'Market', 300),
  _out(9, 2, 'Market', 900),
  _out(9, 4, 'Market', 800),
  _out(9, 5, 'Uber', 40),
  _out(9, 6, 'Uber', 40),
  _out(9, 7, 'Uber', 400),
  for (var i = 0; i < 9; i++) _out(9, 10 + i, 'Snack $i', 5),
];

Subscription _sub(String title, double amount) => Subscription(
  id: title,
  userId: 'u',
  title: title,
  amount: amount,
);

String _money(double v) => '${v.round()} EGP';

void main() {
  final today = DateTime.utc(2026, 9, 25);

  for (final code in <String>['en', 'tr']) {
    group(code, () {
      final l = lookupZadL10n(Locale(code));
      void clean(Iterable<String?> texts) {
        for (final t in texts) {
          expect(t ?? '', isNot(matches(_arabic)), reason: t);
        }
      }

      test('monthly analysis', () {
        final a = analyzeMonth(
          transactions: _rows,
          start: DateTime.utc(2026, 9),
          end: DateTime.utc(2026, 10),
          budget: 3000,
        );
        final steps = savingSteps(a, _money, l);
        expect(steps, isNotEmpty);
        clean(<String>[
          ...steps,
          for (final g in FamilyGroup.values) g.label(l),
        ]);
      });

      test('brain report', () {
        final r = buildBrainReport(
          transactions: _rows,
          recentTransactions: _rows,
          now: today,
          subscriptions: <Subscription>[
            _sub('Netflix', 400),
            _sub('Shahid', 300),
          ],
          pantryNames: const <String>['Rice'],
          categoryBudgets: const <String, double>{'Food': 100},
          standardCategories: const <String>['Food'],
          budget: 3000,
          balance: 500,
          spendable: 100,
          daysLeft: 6,
          today: today,
          local: (t) => t,
          predictDaysLeft: (_) => 1,
          money: _money,
          l: l,
        );
        expect(r.insights.length, greaterThan(4));
        clean(<String>[
          buildExportText(r, today: today, money: _money, l: l),
          ...r.insights,
          r.healthLabel,
          r.spendingPower.status,
        ]);
      });

      test('action log labels', () {
        clean(<String>[
          for (final tool in <String>[
            'log_transaction',
            'add_appointment',
            'rate_recipe',
            'answer_same_product',
            'some_future_tool',
          ])
            agentToolLabel(tool, l),
          for (final s in <String>['app_chat', 'daily', 'other'])
            agentSourceLabel(s, l),
          for (final f in UndoFailure.values) f.text(l),
          for (final k in MapDomainKey.values) mapDomainLabel(k, l),
          for (final s in <String>['pantry', 'brain']) staffMember(s, l).role,
          changeLine(('Food', 100, 50), l),
          changeLine(('Food', 100, 0), l),
        ]);
      });

      test('mutation summary', () {
        final changed = summarizeMutation(
          <String, Object?>{'name': 'Milk', 'status': 'active', 'qty': 1},
          <String, Object?>{'name': 'Milk', 'status': 'done', 'qty': 2},
          toLocal: (t) => t,
          l: l,
        );
        final added = summarizeMutation(
          null,
          <String, Object?>{
            'amount': 5,
            'unit': 'kg',
            'note': <String>['a', 'b'],
            'is_active': true,
            'place': 'Home',
          },
          toLocal: (t) => t,
          l: l,
        );
        final removed = summarizeMutation(
          <String, Object?>{'name': 'Milk'},
          null,
          toLocal: (t) => t,
          l: l,
        );
        clean(<String?>[changed.change, added.change, removed.change]);
      });

      test('vault and dossier', () {
        final files = buildObsidianVault(
          MemoryGraph.fromRows(
            entityRows: <Map<String, dynamic>>[
              <String, dynamic>{'id': 'a', 'kind': 'person', 'name': 'Sam'},
              <String, dynamic>{'id': 'b', 'kind': 'place', 'name': 'Park'},
            ],
            mentionRows: const <Map<String, dynamic>>[],
            noteRows: <Map<String, dynamic>>[
              <String, dynamic>{'id': 'n', 'note': 'Likes tea'},
            ],
            linkRows: const <Map<String, dynamic>>[],
          ),
          exportedOn: '2026-09-25',
          lastDay: (_) => '',
          l: l,
        );
        final d = ExecutiveDossier(
          issuedOn: today,
          totalSpent: 100,
          safeDailySpend: 10,
          familyMembers: 2,
          lowStockItems: 1,
          adherencePct: null,
          currency: 'EGP',
        );
        clean(<String>[
          ...files.keys,
          ...files.values,
          d.issuedLine(l),
          d.moneyText(l),
          d.householdText(l),
          d.shareText(l),
        ]);
      });

      test('PDF: the font has its letters and the page builds', () async {
        final font = File(monthlyReportFontAsset).readAsBytesSync();
        final face = TtfParser(font.buffer.asByteData());
        for (final r in '${l.irHabitsHeading}ğşıİçöüĞŞ%'.runes) {
          expect(
            face.charToGlyphIndexMap[r],
            isNotNull,
            reason: String.fromCharCode(r),
          );
        }
        final bytes = await buildMonthlyReportPdf(
          const MonthlyReport(
            summary: 'ملخص', // a model answer in Arabic on an ltr page
            insights: <String>['ok'],
            recommendations: <String>['ok'],
            health: 'ok',
          ),
          font: font.buffer.asByteData(),
          issuedOn: today,
          analysis: analyzeMonth(
            transactions: _rows,
            start: DateTime.utc(2026, 9),
            end: DateTime.utc(2026, 10),
          ),
          currency: 'EGP',
          l: l,
        );
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      });
    });
  }
}
