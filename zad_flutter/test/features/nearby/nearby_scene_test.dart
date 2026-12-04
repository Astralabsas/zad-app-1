// The nearby scene (E7): waiting, empty and result states in ar, ar_SA and
// en, RTL-safe, no emoji, and no ad drawn by the scene itself.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/nearby/presentation/nearby_scene.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../../support/quiet_household.dart';

final RegExp _emoji = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);

Future<void> _pump(
  WidgetTester tester,
  NearbyScene scene, {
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
          body: Center(child: SizedBox(width: 280, child: scene)),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

String _line(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(of: find.byType(ZadScene), matching: find.byType(Text)),
    )
    .data!;

void main() {
  testWidgets('waiting', (tester) async {
    await _pump(tester, const NearbyScene(phase: NearbyPhase.waiting));
    expect(find.byType(ZadScene), findsOneWidget);
    expect(find.text('بدوّر على اللي جنبك لحظة…'), findsOneWidget);
    await _pump(
      tester,
      const NearbyScene(phase: NearbyPhase.waiting),
      locale: const Locale('en'),
    );
    expect(find.textContaining('Looking around you'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty: egyptian, then Saudi override, then english', (
    tester,
  ) async {
    await _pump(tester, const NearbyScene(phase: NearbyPhase.empty));
    expect(find.textContaining('مفيش حاجة قريبة'), findsOneWidget);
    await _pump(
      tester,
      const NearbyScene(phase: NearbyPhase.empty),
      locale: const Locale('ar', 'SA'),
    );
    expect(find.textContaining('ما فيه شي قريب'), findsOneWidget);
    await _pump(
      tester,
      const NearbyScene(phase: NearbyPhase.empty),
      locale: const Locale('en'),
    );
    expect(find.textContaining('Nothing near you'), findsOneWidget);
  });

  testWidgets('result: counts in each language', (tester) async {
    await _pump(tester, const NearbyScene(phase: NearbyPhase.result, count: 1));
    expect(find.text('لقيت محل واحد جنبك.'), findsOneWidget);
    await _pump(tester, const NearbyScene(phase: NearbyPhase.result, count: 5));
    expect(find.text('لقيت 5 محلات جنبك.'), findsOneWidget);
    await _pump(
      tester,
      const NearbyScene(phase: NearbyPhase.result, count: 5),
      locale: const Locale('ar', 'SA'),
    );
    expect(find.textContaining('قريبة منك'), findsOneWidget);
    await _pump(
      tester,
      const NearbyScene(phase: NearbyPhase.result, count: 3),
      locale: const Locale('en'),
    );
    expect(find.text('Found 3 shops near you.'), findsOneWidget);
  });

  testWidgets('no emoji, no ad, RTL: the orb leads on the right', (
    tester,
  ) async {
    await _pump(tester, const NearbyScene(phase: NearbyPhase.result, count: 2));
    expect(_emoji.hasMatch(_line(tester)), isFalse);
    expect(find.byKey(const ValueKey<String>('zad-scene-ad')), findsNothing);
    final orb = tester.getCenter(find.byType(CompanionOrb));
    final text = tester.getCenter(find.byType(Text));
    expect(orb.dx, greaterThan(text.dx));
    expect(tester.takeException(), isNull);
  });
}
