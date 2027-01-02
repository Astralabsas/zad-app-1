import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/day_close/data/day_close_remote.dart';
import 'package:zad/shared/day_close/presentation/close_day_sheet.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

import '../../../support/quiet_household.dart';
import '../../companion/companion_fakes.dart';

class _Remote implements DayCloseRemote {
  final List<DayCloseOutcome> closes = <DayCloseOutcome>[];

  @override
  Future<DayCloseResult> close(DayCloseOutcome outcome) async {
    closes.add(outcome);
    return (ok: true, already: false, xp: 20, reason: null);
  }

  @override
  Future<bool?> closedOn(String day) async => false;
}

void main() {
  late Directory dir;
  late _Remote remote;
  late Box<String> device;

  setUpAll(() async {
    tzdata.initializeTimeZones();
    dir = await Directory.systemTemp.createTemp('zad_close_sheet');
    Hive.init(dir.path);
    device = await Hive.openBox<String>('device');
  });

  tearDownAll(() => dir.delete(recursive: true).ignore());

  setUp(() {
    remote = _Remote();
  });

  // Opens the sheet as the home does; [result] gets its answer.
  Future<void> open(
    WidgetTester tester,
    void Function(CloseDayNext?) result,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(
            ZadLocalStore(
              outbox: device,
              transactions: device,
              documents: device,
              chat: device,
              inventory: device,
              shopping: device,
              pharmacy: device,
              subscriptions: device,
              device: device,
            ),
          ),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          localRemindersProvider.overrideWith(QuietReminders.new),
          sessionControllerProvider.overrideWith(SignedIn.new),
          dayCloseRemoteProvider.overrideWithValue(remote),
          nowProvider.overrideWithValue(() => DateTime.utc(2026, 12, 5, 12)),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async => result(
                  await showModalBottomSheet<CloseDayNext>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => const CloseDaySheet(),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('all good closes the day and the sheet with no follow-up', (
    tester,
  ) async {
    CloseDayNext? answer = CloseDayNext.bank;
    await open(tester, (a) => answer = a);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(remote.closes, [DayCloseOutcome.allGood]);
    expect(find.byType(CloseDaySheet), findsNothing);
    expect(answer, isNull);
  });

  testWidgets('cash closes the day and asks for a cash expense', (
    tester,
  ) async {
    CloseDayNext? answer;
    await open(tester, (a) => answer = a);
    await tester.tap(find.byType(OutlinedButton).at(0));
    await tester.pumpAndSettle();
    expect(remote.closes, [DayCloseOutcome.cash]);
    expect(answer, CloseDayNext.cashExpense);
  });

  testWidgets('something missing closes the day and asks for an expense', (
    tester,
  ) async {
    CloseDayNext? answer;
    await open(tester, (a) => answer = a);
    await tester.tap(find.byType(OutlinedButton).at(1));
    await tester.pumpAndSettle();
    expect(remote.closes, [DayCloseOutcome.missing]);
    expect(answer, CloseDayNext.expense);
  });

  testWidgets('the bank link leaves the sheet for a bank reading', (
    tester,
  ) async {
    CloseDayNext? answer;
    await open(tester, (a) => answer = a);
    await tester.tap(
      find.descendant(
        of: find.byType(CloseDaySheet),
        matching: find.byType(TextButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(remote.closes, isEmpty);
    expect(answer, CloseDayNext.bank);
  });
}
