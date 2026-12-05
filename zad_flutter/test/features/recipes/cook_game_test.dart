// Cooking mode as a game: the pot fills as ingredients are ticked, a step that
// names minutes gets a timer ring that counts down, a step that does not gets
// none, and the last step finishes after three stars.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/domain/step_scene.dart';
import 'package:zad/features/recipes/presentation/chef_dish_plate.dart';
import 'package:zad/features/recipes/presentation/cook_along.dart';
import 'package:zad/features/recipes/presentation/cook_game_bits.dart';
import 'package:zad/features/recipes/presentation/cook_scene.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

Future<void> _pump(WidgetTester tester, {bool still = true}) async {
  tester.view
    ..physicalSize = const Size(360, 640)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: quietOrbOverrides,
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: still,
            textScaler: const TextScaler.linear(1.3),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: CookAlongView(
            recipeName: 'شكشوكة',
            ingredients: const <String>['بيض', 'طماطم'],
            steps: const <String>['قطّع الطماطم', 'اطبخ ٢ دقيقة', 'قدّم'],
            onFinish: () {},
            onExit: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(loadZadFonts);

  test('minutes are read from the step in either digits', () {
    expect(stepMinutesFor('اطبخ ١٠ دقايق'), 10);
    expect(stepMinutesFor('سيبها 15 دقيقة'), 15);
    expect(stepMinutesFor('قطّع الطماطم'), isNull);
    expect(stepMinutesFor('اطبخ 999 دقيقة'), isNull);
  });

  testWidgets('the pot says how many ingredients are in', (tester) async {
    await _pump(tester);
    expect(
      find.bySemanticsLabel('القدر: نزل 0 من 2 من المقادير'),
      findsOneWidget,
    );
    await tester.tap(find.text('بيض'));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('القدر: نزل 1 من 2 من المقادير'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('stages advance and only the timed step has a ring', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(CookTimerRing), findsNothing);
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('الخطوة 2 من 3'), findsOneWidget);
    expect(find.byType(CookTimerRing), findsOneWidget);
    // Big enough to tap.
    expect(tester.getSize(find.byType(CookTimerRing)).shortestSide, 48 + 48);

    // Under the scene on a small phone: scroll to it.
    await tester.ensureVisible(find.byType(CookTimerRing));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CookTimerRing));
    await tester.pump(const Duration(seconds: 3));
    expect(find.bySemanticsLabel('فاضل 01:57'), findsOneWidget);
    // Stop it: the timer must not outlive the screen.
    await tester.tap(find.byType(CookTimerRing));
    await tester.pump();
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.byType(CookTimerRing), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the finish pops three stars', (tester) async {
    await _pump(tester, still: false);
    await tester.tap(find.text('التالي'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('التالي'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('خلصنا الطبخ'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(CookStars), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(3));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('each step is a scene with Zado and the painted dish', (
    tester,
  ) async {
    await _pump(tester);
    expect(
      tester.widget<CookScene>(find.byType(CookScene)).action,
      CookAction.chop,
    );
    expect(find.byType(CompanionOrb), findsOneWidget);
    expect(find.byType(ChefDishPlate), findsOneWidget);
    expect(find.text('زاد بيقطّع'), findsOneWidget);
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('على النار'), findsOneWidget);
    // The step's words and its timer are still there under the scene.
    expect(find.text('اطبخ ٢ دقيقة'), findsOneWidget);
    expect(find.byType(CookTimerRing), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
