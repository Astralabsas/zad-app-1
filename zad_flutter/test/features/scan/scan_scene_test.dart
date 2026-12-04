// The scan scene (E7): waiting, empty and result states in ar, ar_SA and en,
// RTL-safe, no emoji, and no ad drawn by the scene itself.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/scan/presentation/scan_scene.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../../support/quiet_household.dart';

final RegExp _emoji = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);

Future<void> _pump(
  WidgetTester tester,
  ScanPhase phase, {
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
            child: SizedBox(width: 280, child: ScanScene(phase: phase)),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

String _line(WidgetTester tester, ScanPhase phase) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(ValueKey<String>('scan-scene-${phase.name}')),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  testWidgets('waiting: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, ScanPhase.waiting);
    expect(find.byType(ZadScene), findsOneWidget);
    expect(find.text('بقرا الفاتورة لحظة…'), findsOneWidget);
    await _pump(tester, ScanPhase.waiting, locale: const Locale('ar', 'SA'));
    expect(find.text('أقرأ الفاتورة، لحظة…'), findsOneWidget);
    await _pump(tester, ScanPhase.waiting, locale: const Locale('en'));
    expect(find.textContaining('Reading your receipt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, ScanPhase.empty);
    expect(find.textContaining('مش واضحة عندي'), findsOneWidget);
    await _pump(tester, ScanPhase.empty, locale: const Locale('ar', 'SA'));
    expect(find.textContaining('مو واضحة عندي'), findsOneWidget);
    await _pump(tester, ScanPhase.empty, locale: const Locale('en'));
    expect(find.textContaining("can't make the paper out"), findsOneWidget);
  });

  testWidgets('result: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, ScanPhase.result);
    expect(find.textContaining('قريتها'), findsOneWidget);
    await _pump(tester, ScanPhase.result, locale: const Locale('ar', 'SA'));
    expect(find.textContaining('قرأتها'), findsOneWidget);
    await _pump(tester, ScanPhase.result, locale: const Locale('en'));
    expect(find.textContaining('Read it'), findsOneWidget);
  });

  testWidgets('no emoji, no ad, RTL: the orb leads on the right', (
    tester,
  ) async {
    for (final phase in ScanPhase.values) {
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
