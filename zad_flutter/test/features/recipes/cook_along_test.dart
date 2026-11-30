// The cook-along: one step card at a time, a big «التالي», ingredient chips
// that tick, the finish calling back after the confetti, and leaving.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/presentation/cook_along.dart';

void main() {
  var finished = 0;
  var exited = 0;

  Future<void> pump(WidgetTester tester, {bool still = true}) async {
    finished = 0;
    exited = 0;
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: child!,
          ),
          home: Scaffold(
            body: CookAlongView(
              recipeName: 'شكشوكة',
              ingredients: const <String>['بيض', 'طماطم'],
              steps: const <String>['قطّع الطماطم', 'قلّب البيض', 'قدّم'],
              onFinish: () => finished++,
              onExit: () => exited++,
            ),
          ),
        ),
      ),
    );
    if (still) await tester.pumpAndSettle();
  }

  testWidgets('walks the steps with التالي and السابق', (tester) async {
    await pump(tester);
    expect(find.text('الخطوة 1 من 3'), findsOneWidget);
    expect(find.text('قطّع الطماطم'), findsOneWidget);
    expect(find.text('السابق'), findsNothing);

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('الخطوة 2 من 3'), findsOneWidget);
    expect(find.text('قلّب البيض'), findsOneWidget);

    await tester.tap(find.text('السابق'));
    await tester.pumpAndSettle();
    expect(find.text('الخطوة 1 من 3'), findsOneWidget);
    expect(finished, 0);
  });

  testWidgets('the last step finishes once and the chips tick', (tester) async {
    await pump(tester);
    await tester.tap(find.text('بيض'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await tester.tap(find.text('بيض'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('خلصنا الطبخ'), findsOneWidget);
    await tester.tap(find.text('خلصنا الطبخ'));
    await tester.pumpAndSettle();
    expect(finished, 1);
  });

  testWidgets('with motion the finish waits for the confetti', (tester) async {
    await pump(tester, still: false);
    await tester.tap(find.text('التالي'));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.text('التالي'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('الخطوة 3 من 3'), findsOneWidget);
    await tester.tap(find.text('خلصنا الطبخ'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(finished, 0);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(finished, 0);
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump();
    expect(finished, 1);
  });

  testWidgets('the close button leaves the mode', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('خروج من الطبخ'));
    expect(exited, 1);
  });

  test('a step picks its little scene from its words', () {
    expect(cookMotionFor('قطّع البصل'), CookMotion.chop);
    expect(cookMotionFor('قلّب الخليط'), CookMotion.stir);
    expect(cookMotionFor('ادخلها الفرن'), CookMotion.bake);
    expect(cookMotionFor('سيبها على النار'), CookMotion.simmer);
  });
}
