// The market scene (E7): picking and picked in ar, ar_SA and
// en, RTL-safe, no emoji, and no ad drawn by the scene itself.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/market/presentation/market_scene.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../../support/quiet_household.dart';

final RegExp _emoji = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);

Future<void> _pump(
  WidgetTester tester,
  MarketPhase phase, {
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
            child: SizedBox(width: 280, child: MarketScene(phase: phase)),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

String _line(WidgetTester tester, MarketPhase phase) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(ValueKey<String>('market-scene-${phase.name}')),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  testWidgets('picking: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, MarketPhase.picking);
    expect(find.byType(ZadScene), findsOneWidget);
    expect(find.textContaining('اختار بلدك'), findsOneWidget);
    await _pump(tester, MarketPhase.picking, locale: const Locale('ar', 'SA'));
    expect(find.textContaining('اختر بلدك'), findsOneWidget);
    await _pump(tester, MarketPhase.picking, locale: const Locale('en'));
    expect(find.textContaining('Pick your country'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('picked: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, MarketPhase.picked);
    expect(find.textContaining('دوس متابعة'), findsOneWidget);
    await _pump(tester, MarketPhase.picked, locale: const Locale('ar', 'SA'));
    expect(find.textContaining('اضغط متابعة'), findsOneWidget);
    await _pump(tester, MarketPhase.picked, locale: const Locale('en'));
    expect(find.textContaining('Tap continue'), findsOneWidget);
  });

  testWidgets('no emoji, no ad, RTL: the orb leads on the right', (
    tester,
  ) async {
    for (final phase in MarketPhase.values) {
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
