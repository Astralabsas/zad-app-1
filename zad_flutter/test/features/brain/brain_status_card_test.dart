// The customer's status card: connected, the permissions, the allowance as a
// share only, and seven taps for the developer's screen.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/application/brain_health_controller.dart';
import 'package:zad/features/brain/presentation/brain_health_screen.dart';
import 'package:zad/features/brain/presentation/brain_status_card.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';

import '../../support/quiet_household.dart';

class _Health extends BrainHealthController {
  @override
  BrainHealthView build() => const BrainHealthView();

  @override
  Future<bool> refresh() async => false;
}

void main() {
  testWidgets('no counts, and seven taps open the developer screen', (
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
    for (var i = 0; i < kDeveloperTaps - 1; i++) {
      await tester.tap(find.text('حالة زاد'));
    }
    await tester.pump();
    expect(find.byType(BrainHealthScreen), findsNothing);
    await tester.tap(find.text('حالة زاد'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(BrainHealthScreen), findsOneWidget);
  });
}
