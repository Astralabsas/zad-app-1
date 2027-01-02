// The bank listening pill: while reading is stopped a tap opens the bank
// reading flow; while it listens a tap does nothing.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/bank_listening_pill.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

final DateTime _now = DateTime.utc(2026, 11, 20, 12);

class _Bank extends BankAccessController {
  new(this.fixed);
  final BankAccessState fixed;

  @override
  BankAccessState build() => fixed;

  @override
  Future<void> refresh() async {}
}

const BankAccessState _off = BankAccessState(granted: false, pending: 0);

final BankAccessState _listening = BankAccessState(
  granted: true,
  pending: 0,
  lastConnectedAt: _now.subtract(const Duration(days: 1)),
  lastCapturedAt: _now.subtract(const Duration(hours: 1)),
  lastSeenAnyAt: _now.subtract(const Duration(minutes: 5)),
  checkedAt: _now,
);

void main() {
  late int opened;

  setUp(() {
    opened = 0;
    ZadScreens.openBankReading = (context, ref) async => opened++;
  });

  Future<void> pump(WidgetTester tester, BankAccessState state) =>
      tester.pumpWidget(
        ProviderScope(
          overrides: [
            bankAccessControllerProvider.overrideWith(() => _Bank(state)),
            nowProvider.overrideWithValue(() => _now),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            home: const Scaffold(body: BankListeningPill()),
          ),
        ),
      );

  testWidgets('when reading is stopped, a tap opens the bank reading flow', (
    tester,
  ) async {
    await pump(tester, _off);
    final l = lookupZadL10n(const Locale('ar'));
    await tester.tap(find.text(l.homeBankStopped));
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('while listening, a tap does not open the flow', (tester) async {
    await pump(tester, _listening);
    final l = lookupZadL10n(const Locale('ar'));
    await tester.tap(find.text(l.homeBankListening));
    await tester.pump();
    expect(opened, 0);
  });
}
