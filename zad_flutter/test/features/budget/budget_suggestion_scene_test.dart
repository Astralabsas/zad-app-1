// The budget suggestion scene (E7): idle, applied, dismissed in ar, ar_SA,
// en, RTL-safe, no emoji, and no ad drawn by the scene itself.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/budget/presentation/budget_suggestion_scene.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../../support/quiet_household.dart';

final RegExp _emoji = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);

Future<void> _pump(
  WidgetTester tester,
  BudgetSuggestionPhase phase, {
  Locale locale = const Locale('ar'),
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: quietOrbOverrides,
      child: MaterialApp(
        locale: locale,
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: BudgetSuggestionScene(phase: phase),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

String _line(WidgetTester tester, BudgetSuggestionPhase phase) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(
          ValueKey<String>('budget-suggestion-scene-${phase.name}'),
        ),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  testWidgets('idle: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, BudgetSuggestionPhase.idle);
    expect(find.textContaining('حسبتلك ميزانية'), findsOneWidget);
    await _pump(
      tester,
      BudgetSuggestionPhase.idle,
      locale: const Locale('ar', 'SA'),
    );
    expect(find.textContaining('حسبت لك ميزانية'), findsOneWidget);
    await _pump(tester, BudgetSuggestionPhase.idle, locale: const Locale('en'));
    expect(
      find.textContaining('closer to what you really spend'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('applied: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, BudgetSuggestionPhase.applied);
    expect(find.textContaining('اتطبّقت'), findsOneWidget);
    await _pump(
      tester,
      BudgetSuggestionPhase.applied,
      locale: const Locale('ar', 'SA'),
    );
    expect(find.textContaining('انطبقت'), findsOneWidget);
    await _pump(
      tester,
      BudgetSuggestionPhase.applied,
      locale: const Locale('en'),
    );
    expect(find.textContaining('Applied'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dismissed: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, BudgetSuggestionPhase.dismissed);
    expect(find.textContaining('سيبناها'), findsOneWidget);
    await _pump(
      tester,
      BudgetSuggestionPhase.dismissed,
      locale: const Locale('ar', 'SA'),
    );
    expect(find.textContaining('خليناها'), findsOneWidget);
    await _pump(
      tester,
      BudgetSuggestionPhase.dismissed,
      locale: const Locale('en'),
    );
    expect(find.textContaining('left it as it is'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no emoji, no ad, RTL: the orb leads on the right', (
    tester,
  ) async {
    for (final phase in BudgetSuggestionPhase.values) {
      await _pump(tester, phase);
      expect(_emoji.hasMatch(_line(tester, phase)), isFalse);
    }
    expect(find.byKey(const ValueKey<String>('zad-scene-ad')), findsNothing);
    final orb = tester.getCenter(find.byType(CompanionOrb));
    final text = tester.getCenter(find.byType(Text));
    expect(orb.dx, greaterThan(text.dx));
    expect(tester.takeException(), isNull);
  });
}
