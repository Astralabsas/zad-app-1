import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/onboarding/presentation/splash_moment.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

double _opacity(WidgetTester t, String key) =>
    t.widget<Opacity>(find.byKey(ValueKey<String>(key))).opacity;

CompanionOrb _zado(WidgetTester t) =>
    t.widget<CompanionOrb>(find.byType(CompanionOrb));

Future<void> _pump(
  WidgetTester tester,
  VoidCallback onDone, {
  bool reduced = false,
}) => tester.pumpWidget(
  MaterialApp(
    theme: ZadTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: ZadL10n.localizationsDelegates,
    supportedLocales: ZadL10n.supportedLocales,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: SplashMoment(onDone: onDone),
    ),
  ),
);

void main() {
  testWidgets('the parts arrive in order and it ends after about 3s', (
    tester,
  ) async {
    var done = 0;
    await _pump(tester, () => done++);

    // Zado is there from the first frame, in the native splash's pose.
    expect(_zado(tester).waving, 0);
    expect(
      find.ancestor(
        of: find.byType(CompanionOrb),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
    expect(_opacity(tester, 'splash_word'), 0);
    await tester.pump(); // the controller's first tick
    await tester.pump(const Duration(milliseconds: 700));
    expect(_zado(tester).waving, greaterThan(0));
    expect(_opacity(tester, 'splash_word'), 0);

    await tester.pump(const Duration(milliseconds: 800)); // 1.5s
    expect(_opacity(tester, 'splash_word'), greaterThan(0));
    expect(_opacity(tester, 'splash_slogan'), 0);

    await tester.pump(const Duration(milliseconds: 700)); // 2.1s
    expect(_opacity(tester, 'splash_slogan'), greaterThan(0));
    expect(_opacity(tester, 'splash_privacy'), 0);

    await tester.pump(const Duration(milliseconds: 600)); // 2.7s
    expect(_opacity(tester, 'splash_privacy'), greaterThan(0));
    expect(find.text('زاد'), findsOneWidget);
    expect(find.text('تدبير ذكي لبيت هادئ'), findsOneWidget);
    expect(find.text('خصوصية بياناتك أولوية، دائماً'), findsOneWidget);
    expect(done, 0);

    await tester.pump(const Duration(milliseconds: 400));
    expect(done, 1);
  });

  testWidgets('a tap skips, and onDone fires only once', (tester) async {
    var done = 0;
    await _pump(tester, () => done++);
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byType(SplashMoment));
    await tester.pump();
    expect(done, 1);

    await tester.pump(const Duration(seconds: 4));
    expect(done, 1);
  });

  testWidgets('reduced motion shows the final frame, then ends after ~1s', (
    tester,
  ) async {
    var done = 0;
    await _pump(tester, () => done++, reduced: true);

    expect(_opacity(tester, 'splash_privacy'), 1);
    expect(_opacity(tester, 'splash_word'), 1);
    expect(_zado(tester).waving, 0);
    expect(_zado(tester).animated, isFalse);
    await tester.pump(const Duration(milliseconds: 900));
    expect(done, 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(done, 1);
  });
}
