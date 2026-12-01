// The affiliate suggestion scene (E7): consent and browsing in ar, ar_SA,
// en, RTL-safe, no emoji, and no ad drawn by the scene itself.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/affiliate/presentation/affiliate_suggestion_scene.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../../support/quiet_household.dart';

final RegExp _emoji = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);

Future<void> _pump(
  WidgetTester tester,
  AffiliateSuggestionPhase phase, {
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
              child: AffiliateSuggestionScene(phase: phase),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

String _line(WidgetTester tester, AffiliateSuggestionPhase phase) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(
          ValueKey<String>('affiliate-suggestion-scene-${phase.name}'),
        ),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  testWidgets('consent: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, AffiliateSuggestionPhase.consent);
    expect(find.textContaining('أقترح عليك بدايل'), findsOneWidget);
    await _pump(
      tester,
      AffiliateSuggestionPhase.consent,
      locale: const Locale('ar', 'SA'),
    );
    expect(find.textContaining('بدائل للأشياء'), findsOneWidget);
    await _pump(
      tester,
      AffiliateSuggestionPhase.consent,
      locale: const Locale('en'),
    );
    expect(find.textContaining('suggest alternatives'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('browsing: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, AffiliateSuggestionPhase.browsing);
    expect(find.textContaining('دي بدايل'), findsOneWidget);
    await _pump(
      tester,
      AffiliateSuggestionPhase.browsing,
      locale: const Locale('ar', 'SA'),
    );
    expect(find.textContaining('هذي بدائل'), findsOneWidget);
    await _pump(
      tester,
      AffiliateSuggestionPhase.browsing,
      locale: const Locale('en'),
    );
    expect(find.textContaining('Pick what suits you'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no emoji, no ad, RTL: the orb leads on the right', (
    tester,
  ) async {
    for (final phase in AffiliateSuggestionPhase.values) {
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
