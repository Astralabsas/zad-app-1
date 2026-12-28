// The customer's status card: connected, the permissions, the allowance as a
// share only, and no way into the developer's screen.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/application/brain_health_controller.dart';
import 'package:zad/features/brain/presentation/brain_health_screen.dart';
import 'package:zad/features/brain/presentation/brain_status_card.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/domain/attempts_balance.dart';

import '../../support/quiet_household.dart';

class _Health extends BrainHealthController {
  @override
  BrainHealthView build() => const BrainHealthView();

  @override
  Future<bool> refresh() async => false;
}

void main() {
  testWidgets('no counts, and the title opens nothing however often tapped', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bankAccessControllerProvider.overrideWith(QuietBank.new),
          brainHealthControllerProvider.overrideWith(_Health.new),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(body: BrainStatusCard()),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('قراية رسايل البنك'), findsOneWidget);
    expect(find.text('اسمح'), findsOneWidget);
    expect(find.textContaining('توكن'), findsNothing);
    for (var i = 0; i < 10; i++) {
      await tester.tap(find.text('حالة زاد'));
    }
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(BrainHealthScreen), findsNothing);
  });

  testWidgets('reads today allowance from attemptsBalanceProvider', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bankAccessControllerProvider.overrideWith(QuietBank.new),
          brainHealthControllerProvider.overrideWith(_Health.new),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          attemptsBalanceProvider.overrideWith(
            (_) async => const AttemptsBalance(
              tier: 'free',
              left: 0,
              perCycle: 30,
              nextRefillAt: null,
              adsEnabled: true,
            ),
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(body: BrainStatusCard()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 1);
    // When it comes back, as the chat says it; a cycle is not a day.
    expect(find.text(zadL10nArabic.attNow), findsOneWidget);
  });
}
