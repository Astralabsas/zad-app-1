// The budget gate has one way out, signing out, and still no skip.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/budget/presentation/budget_gate_screen.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';

class _Settings extends SettingsController {
  @override
  SettingsView build() => const SettingsView();
}

class _Session extends SessionController {
  @override
  String? build() => 'user-1';

  @override
  int get pendingWriteCount => 0;

  @override
  Future<void> signOut() async {
    state = null;
  }
}

void main() {
  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsControllerProvider.overrideWith(_Settings.new),
          sessionControllerProvider.overrideWith(_Session.new),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: BudgetGateScreen(),
        ),
      ),
    );
  }

  testWidgets('the sign-out link signs out, after asking', (tester) async {
    await pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BudgetGateScreen)),
    );
    await tester.ensureVisible(find.text('اخرج من الحساب'));
    await tester.tap(find.text('اخرج من الحساب'));
    await tester.pumpAndSettle();
    // Asked first: nothing has happened yet.
    expect(container.read(sessionControllerProvider), 'user-1');
    await tester.tap(find.text('اخرج'));
    await tester.pumpAndSettle();
    expect(container.read(sessionControllerProvider), isNull);
  });

  testWidgets('there is still no skip: the ceiling stays mandatory', (
    tester,
  ) async {
    await pump(tester);
    final labels = <String>[
      for (final b in tester.widgetList<TextButton>(find.byType(TextButton)))
        if (b.child case Text(:final data?)) data,
    ];
    expect(labels, unorderedEquals(<String>['تغيير', 'اخرج من الحساب']));
    final start = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(start.onPressed, isNull, reason: 'no amount, no way past');
  });
}
