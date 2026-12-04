// The chef's three-stage trail fits a 360x640 phone at text scale 1.3 and
// says which stage the customer is on (for TalkBack too).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/presentation/chef_journey_strip.dart';

import '../../support/fonts.dart';

Future<void> _pump(WidgetTester tester, int stage, int ready) async {
  tester.view
    ..physicalSize = const Size(360, 640)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ZadTheme.light(),
      locale: const Locale('ar'),
      supportedLocales: ZadL10n.supportedLocales,
      localizationsDelegates: ZadL10n.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.3)),
        child: child!,
      ),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: ChefJourneyStrip(stage: stage, readyNow: ready),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(loadZadFonts);

  for (final stage in <int>[0, 1, 2]) {
    testWidgets('stage $stage fits and is labelled', (tester) async {
      await _pump(tester, stage, stage == 2 ? 3 : 0);
      expect(tester.takeException(), isNull);
      final l = tester.element(find.byType(ChefJourneyStrip)).l10n;
      final names = <String>[
        l.chefJourneyStock,
        l.chefJourneyAsk,
        l.chefJourneyCook,
      ];
      for (final n in names) {
        final r = tester.getRect(find.text(n));
        expect(r.left, greaterThanOrEqualTo(0), reason: n);
        expect(r.right, lessThanOrEqualTo(360), reason: n);
      }
      expect(
        find.bySemanticsLabel(l.chefJourneyStepLabel(stage + 1, names[stage])),
        findsOneWidget,
      );
      expect(
        find.text(l.chefCookNowCount(3)),
        stage == 2 ? findsOne : findsNothing,
      );
    });
  }

  testWidgets('holds still under reduced motion', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _pump(tester, 1, 0);
    // No ticker left running: pumpAndSettle would time out otherwise.
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
