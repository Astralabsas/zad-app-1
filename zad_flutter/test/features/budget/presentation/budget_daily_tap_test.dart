// The budget's coverage note is the one tap on the daily cards: it opens the
// close-the-day sheet, and nothing else.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/budget/presentation/budget_daily.dart';
import 'package:zad/features/budget/presentation/coverage_note.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/data/upcoming_outings.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/budget/domain/event_day_budget.dart';
import 'package:zad/shared/day_close/presentation/close_day_sheet.dart';

import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

// 12 days left of a cycle that ends on 7 October: three days have passed.
final DateTime _now = DateTime.utc(2026, 9, 25, 10);

BudgetView _view({double spent = 400, double pending = 0}) => BudgetView(
  pendingSpend: pending,
  snapshot: BudgetSnapshot(
    userId: 'u',
    currency: 'ج.م',
    timeZone: 'Africa/Cairo',
    spent: spent,
    income: 8000,
    committed: 0,
    daysLeft: 12,
    cycleLengthDays: 30,
    threat: BudgetThreat.safe,
    unverifiedCount: 0,
    computedAt: _now,
    available: 1240,
    remaining: 4240,
    limitConfirmed: true,
    cycleStart: DateTime.utc(2026, 9, 8),
    cycleEnd: DateTime.utc(2026, 10, 7),
  ),
);

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await loadZadFonts();
  });

  // Opened here, not inside testWidgets: a Hive write under the fake clock
  // never completes.
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_budget_daily_test');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  testWidgets('an expense the server has not seen yet is not «blind»', (
    tester,
  ) async {
    await pumpTapApp(
      tester,
      Scaffold(
        body: BudgetDaily(view: _view(spent: 0, pending: 150), currency: 'ج.م'),
      ),
      overrides: [
        ...quietHouseholdOverrides,
        localStoreProvider.overrideWithValue(store),
        nowProvider.overrideWithValue(() => _now),
        upcomingOutingsProvider.overrideWith(
          (ref) async => const <OutingAppointment>[],
        ),
      ],
    );
    final note = tester.widget<CoverageNote>(find.byType(CoverageNote));
    expect(note.coverage.isBlind, isFalse);
  });

  testWidgets('the coverage note opens the close-the-day sheet', (
    tester,
  ) async {
    await pumpTapApp(
      tester,
      Scaffold(
        body: BudgetDaily(view: _view(), currency: 'ج.م'),
      ),
      overrides: [
        ...quietHouseholdOverrides,
        localStoreProvider.overrideWithValue(store),
        nowProvider.overrideWithValue(() => _now),
        upcomingOutingsProvider.overrideWith(
          (ref) async => const <OutingAppointment>[],
        ),
      ],
    );
    expect(find.byType(CoverageNote), findsOneWidget);
    expect(find.byType(CloseDaySheet), findsNothing);

    await tester.tap(find.byType(CoverageNote));
    await tester.pumpAndSettle();
    expect(find.byType(CloseDaySheet), findsOneWidget);
  });
}
