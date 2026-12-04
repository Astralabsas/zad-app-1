// The bank card carries the bank scene for the health it is in.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/bank/presentation/bank_access_card.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';

import '../../support/quiet_household.dart';

class _Access extends BankAccessController {
  new(this.value);

  final BankAccessState value;

  @override
  BankAccessState build() => value;
}

void main() {
  Future<void> pump(WidgetTester tester, BankAccessState state) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          bankAccessControllerProvider.overrideWith(() => _Access(state)),
        ],
        child: const MaterialApp(
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Scaffold(body: BankAccessCard()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('not granted: the not-granted scene', (tester) async {
    await pump(tester, const BankAccessState(granted: false, pending: 0));
    expect(
      find.byKey(const ValueKey<String>('bank-scene-notGranted')),
      findsOneWidget,
    );
  });

  testWidgets('granted but silent: the silent scene', (tester) async {
    await pump(tester, const BankAccessState(granted: true, pending: 0));
    expect(
      find.byKey(const ValueKey<String>('bank-scene-silent')),
      findsOneWidget,
    );
  });

  testWidgets('flowing: the card is hidden, so is the scene', (tester) async {
    await pump(
      tester,
      BankAccessState(
        granted: true,
        pending: 0,
        lastCapturedAt: DateTime(2026, 11, 30),
      ),
    );
    expect(find.byType(BankAccessCard), findsOneWidget);
    expect(find.textContaining('bank-scene'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('bank-scene-flowing')),
      findsNothing,
    );
  });
}
