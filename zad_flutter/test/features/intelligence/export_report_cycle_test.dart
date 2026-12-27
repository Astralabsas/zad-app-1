// The exported report counts the server's budget cycle and its money, as the
// brain screen does — not the calendar month.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/intelligence/presentation/export_report_button.dart';

import '../../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();
  setUpAll(tz_data.initializeTimeZones);
  setUp(() async {
    // Clock 2026-09-20, cycle 2026-08-25 to 09-25.
    await harness.open();
    for (final (id, day, amount) in <(String, String, int)>[
      ('before', '2026-08-20', 7),
      ('august', '2026-08-28', 100),
      ('september', '2026-09-10', 50),
    ]) {
      await harness.transactions.put(
        id,
        jsonEncode(<String, dynamic>{
          'id': id,
          'user_id': 'user-1',
          'amount': amount,
          'title': 'كارفور',
          'created_at': '${day}T12:00:00Z',
          'wallet': 'card',
          'txn_kind': 'expense',
          'is_expense': true,
        }),
      );
    }
  });

  Future<void> export(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = harness.container('user-1');
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          home: const Scaffold(body: ExportReportButton()),
        ),
      ),
    );
    await tester.tap(find.byType(ExportReportButton));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('a cycle from the 25th counts both sides of the 1st', (
    tester,
  ) async {
    await export(tester);
    expect(find.textContaining('— 8/2026'), findsOneWidget);
    expect(find.textContaining('• المصروف: 150'), findsOneWidget);
    // 1,000 left in the fixture, nothing in its `spent`.
    expect(find.textContaining('• الميزانية: 1,000'), findsOneWidget);
    // The phone may hold only part of the last cycle: no comparison with it.
    expect(find.textContaining('% عن نفس الفترة الشهر الماضي'), findsNothing);
  });

  testWidgets('no server cycle: the calendar month', (tester) async {
    final state =
        jsonDecode(harness.documents.get('budget_state')!)
              as Map<String, dynamic>
          ..remove('cycle_start')
          ..remove('cycle_end');
    await tester.runAsync(
      () => harness.documents.put('budget_state', jsonEncode(state)),
    );
    await export(tester);
    expect(find.textContaining('— 9/2026'), findsOneWidget);
    expect(find.textContaining('• المصروف: 50'), findsOneWidget);
  });
}
