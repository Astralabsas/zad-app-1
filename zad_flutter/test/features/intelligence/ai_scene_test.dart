// The AI scene (E7): waiting, empty and result states in ar, ar_SA and en,
// RTL-safe, no emoji, and no ad drawn by the scene itself.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/presentation/ai_scene.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../../support/quiet_household.dart';

final RegExp _emoji = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);

Future<void> _pump(
  WidgetTester tester,
  AiScene scene, {
  Locale locale = const Locale('ar'),
  double width = 280,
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
            child: SizedBox(width: width, child: scene),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

String _line(WidgetTester tester, String phase) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(ValueKey<String>('ai-scene-$phase')),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  testWidgets('waiting: egyptian, Saudi override, english', (tester) async {
    await _pump(tester, const AiScene(phase: AiPhase.waiting));
    expect(find.byType(ZadScene), findsOneWidget);
    expect(find.textContaining('بحلّل حركاتك'), findsOneWidget);
    await _pump(
      tester,
      const AiScene(phase: AiPhase.waiting),
      locale: const Locale('ar', 'SA'),
    );
    expect(find.textContaining('أحلل حركاتك'), findsOneWidget);
    await _pump(
      tester,
      const AiScene(phase: AiPhase.waiting),
      locale: const Locale('en'),
    );
    expect(find.textContaining('writing the report'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty: shows the count in all three locales', (tester) async {
    for (final locale in const <Locale>[
      Locale('ar'),
      Locale('ar', 'SA'),
      Locale('en'),
    ]) {
      await _pump(
        tester,
        const AiScene(phase: AiPhase.empty, count: 2),
        locale: locale,
      );
      expect(_line(tester, 'empty'), contains('2'));
      expect(_line(tester, 'empty'), contains('3'));
    }
  });

  testWidgets('result: Arabic, Saudi override, english', (tester) async {
    await _pump(tester, const AiScene(phase: AiPhase.result));
    expect(find.textContaining('التقرير جاهز'), findsOneWidget);
    await _pump(
      tester,
      const AiScene(phase: AiPhase.result),
      locale: const Locale('ar', 'SA'),
    );
    expect(find.textContaining('هذا أهم ما لقيته'), findsOneWidget);
    await _pump(
      tester,
      const AiScene(phase: AiPhase.result),
      locale: const Locale('en'),
    );
    expect(find.textContaining('report is ready'), findsOneWidget);
  });

  testWidgets('no emoji, no ad, RTL: the orb leads on the right', (
    tester,
  ) async {
    await _pump(tester, const AiScene(phase: AiPhase.result));
    expect(_emoji.hasMatch(_line(tester, 'result')), isFalse);
    expect(find.byKey(const ValueKey<String>('zad-scene-ad')), findsNothing);
    final orb = tester.getCenter(find.byType(CompanionOrb));
    final text = tester.getCenter(find.byType(Text));
    expect(orb.dx, greaterThan(text.dx));
    expect(tester.takeException(), isNull);
  });
}
