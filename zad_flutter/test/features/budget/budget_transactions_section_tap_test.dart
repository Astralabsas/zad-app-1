// The money page's movements: the filter chips narrow the rows, and «عرض
// الكل» opens the transactions tab when there are more rows than the page
// shows.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/budget/presentation/budget_transactions_section.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

import '../../support/quiet_household.dart';

final DateTime _at = DateTime.utc(2026, 9, 20, 10);

class _Txns extends TransactionsController {
  new(this.rows);
  final List<ZadTransaction> rows;

  @override
  TransactionsView build() => TransactionsView(rows: rows);

  @override
  Future<void> refresh({bool force = false}) async {}
}

ZadTransaction _row(String id, String title, {bool income = false}) =>
    ZadTransaction.fromJson(<String, dynamic>{
      'id': id,
      'user_id': 'u',
      'amount': 10,
      'title': title,
      'created_at': _at.toIso8601String(),
      'wallet': 'card',
      'txn_kind': income ? 'income' : 'expense',
      'is_expense': !income,
    });

late ZadLocalStore _store;

Future<ProviderContainer> _pump(
  WidgetTester tester,
  List<ZadTransaction> rows,
) async {
  tester.view
    ..physicalSize = const Size(1200, 2000)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...quietOrbOverrides,
        localStoreProvider.overrideWithValue(_store),
        supabaseClientProvider.overrideWithValue(quietSupabase),
        transactionsControllerProvider.overrideWith(() => _Txns(rows)),
      ],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: BudgetTransactionsSection(income: 0, spent: 0),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return ProviderScope.containerOf(
    tester.element(find.byType(BudgetTransactionsSection)),
  );
}

void main() {
  late Directory dir;

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_budget_section_test');
    Hive.init(dir.path);
    _store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  final l = lookupZadL10n(const Locale('ar'));

  testWidgets('the expenses chip hides the income row', (tester) async {
    await _pump(tester, [_row('1', 'قهوة'), _row('2', 'مرتب', income: true)]);
    expect(find.text('مرتب'), findsOneWidget);

    await tester.tap(find.text(l.txFilterExpenses));
    await tester.pump();
    expect(find.text('قهوة'), findsOneWidget);
    expect(find.text('مرتب'), findsNothing);
  });

  testWidgets('«عرض الكل» opens the transactions tab past six rows', (
    tester,
  ) async {
    final container = await _pump(tester, [
      for (var i = 1; i <= 7; i++) _row('$i', 'صنف $i'),
    ]);
    expect(container.read(shellNavigationProvider), isNull);

    await tester.tap(find.text(l.commonSeeAll));
    await tester.pump();
    expect(container.read(shellNavigationProvider), ShellTab.transactions);
  });
}
