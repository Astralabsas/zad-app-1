// The support scene (E7): waiting, chatting and ticketSent in ar, ar_SA and
// en, RTL-safe, no emoji, and no ad drawn by the scene itself.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/support/presentation/support_scene.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../../support/quiet_household.dart';

final RegExp _emoji = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);

Future<void> _pump(
  WidgetTester tester,
  SupportPhase phase, {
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
            child: SizedBox(width: 280, child: SupportScene(phase: phase)),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

String _line(WidgetTester tester, SupportPhase phase) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(ValueKey<String>('support-scene-${phase.name}')),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  testWidgets('waiting: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, SupportPhase.waiting);
    expect(find.byType(ZadScene), findsOneWidget);
    expect(find.textContaining('اسألني عن أي حاجة'), findsOneWidget);
    await _pump(tester, SupportPhase.waiting, locale: const Locale('ar', 'SA'));
    expect(find.textContaining('أي شي في زاد'), findsOneWidget);
    await _pump(tester, SupportPhase.waiting, locale: const Locale('en'));
    expect(find.textContaining('Ask me anything'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chatting: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, SupportPhase.chatting);
    expect(find.textContaining('كمّل معايا'), findsOneWidget);
    await _pump(
      tester,
      SupportPhase.chatting,
      locale: const Locale('ar', 'SA'),
    );
    expect(find.textContaining('كمّل معي'), findsOneWidget);
    await _pump(tester, SupportPhase.chatting, locale: const Locale('en'));
    expect(find.textContaining('Keep going'), findsOneWidget);
  });

  testWidgets('ticketSent: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, SupportPhase.ticketSent);
    expect(find.textContaining('هيردوا عليك'), findsOneWidget);
    await _pump(
      tester,
      SupportPhase.ticketSent,
      locale: const Locale('ar', 'SA'),
    );
    expect(find.textContaining('بيردون عليك'), findsOneWidget);
    await _pump(tester, SupportPhase.ticketSent, locale: const Locale('en'));
    expect(find.textContaining('reply by email'), findsOneWidget);
  });

  testWidgets('no emoji, no ad, RTL: the orb leads on the right', (
    tester,
  ) async {
    for (final phase in SupportPhase.values) {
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
