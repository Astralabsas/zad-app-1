// The «جولة» button on Home replays the tour; kids mode never sees it.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/home_tour_button.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/onboarding/presentation/discovery.dart';
import 'package:zad/shared/onboarding/presentation/explainer_video.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required bool kids,
    String language = 'ar',
  }) => tester.pumpWidget(
    ProviderScope(
      overrides: [kidsModeActiveProvider.overrideWithValue(kids)],
      child: MaterialApp(
        locale: Locale(language),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: const Scaffold(body: HomeTourButton()),
      ),
    ),
  );

  testWidgets('tap replays the tour', (tester) async {
    var opened = 0;
    ZadScreens.showGuidedTour = (_) async => opened++;
    await pump(tester, kids: false);
    await tester.tap(find.text('جولة'));
    expect(opened, 1);
  });

  testWidgets('kids mode shows nothing', (tester) async {
    await pump(tester, kids: true);
    expect(find.text('جولة'), findsNothing);
    expect(find.text('فيديو عن زاد'), findsNothing);
  });

  testWidgets('the video opens, and a phone that cannot play it says so', (
    tester,
  ) async {
    // No video plugin in tests, so starting it fails like a broken decoder.
    await pump(tester, kids: false);
    await tester.tap(find.text('فيديو عن زاد'));
    await tester.pumpAndSettle();
    expect(find.byType(ExplainerVideoScreen), findsOneWidget);
    expect(find.text('الفيديو مااشتغلش على الموبايل ده'), findsOneWidget);
  });

  for (final language in ['en', 'tr']) {
    testWidgets('$language gets the tour and no Arabic video', (tester) async {
      await pump(tester, kids: false, language: language);
      expect(find.byKey(const ValueKey<String>('home-tour')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('home-video')), findsNothing);
    });
  }

  for (final language in ['ar', 'en']) {
    testWidgets('the quick tour in $language', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [isChildRoleProvider.overrideWithValue(true)],
          child: MaterialApp(
            locale: Locale(language),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => unawaited(showQuickTour(context)),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final l = lookupZadL10n(Locale(language));
      expect(
        find.text(l.tourVideo),
        language == 'ar' ? findsOneWidget : findsNothing,
      );
      expect(
        find.text(l.tourOpen),
        language == 'ar' ? findsNothing : findsOneWidget,
      );
    });
  }

  test('both explainers are bundled, the Gulf gets the Saudi one', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final asset in [kExplainerAsset, kExplainerAssetSa]) {
      final file = await rootBundle.load(asset);
      expect(file.lengthInBytes, inInclusiveRange(500000, 3000000));
    }
    expect(explainerAssetFor(const Locale('ar', 'SA')), kExplainerAssetSa);
    expect(explainerAssetFor(const Locale('ar')), kExplainerAsset);
    expect(explainerAssetFor(const Locale('en')), kExplainerAsset);
  });
}
