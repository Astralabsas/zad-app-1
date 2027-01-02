// The brain is one dark world: the map's filter chips on top of the sphere,
// an honest empty state when there is nothing to draw, every card of the old
// hub still there, and a chip narrowing the map to an area and what it
// touches.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/brain/application/knowledge_map_controller.dart';
import 'package:zad/features/brain/domain/knowledge_map.dart';
import 'package:zad/features/brain/presentation/brain_hub_screen.dart';
import 'package:zad/features/brain/presentation/brain_map_stage.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/brain/domain/daily_brief.dart';
import 'package:zad/shared/brain/presentation/daily_brief_lines.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Map extends KnowledgeMapController {
  new(this.inputs);

  final MapInputs inputs;

  @override
  KnowledgeMapView build() =>
      KnowledgeMapView(map: buildKnowledgeMap(inputs), currency: 'EGP');

  @override
  Future<void> refresh() async {}
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    MapInputs inputs, {
    bool keepSize = false,
  }) async {
    if (!keepSize) {
      tester.view
        ..physicalSize = const Size(1080, 2400)
        ..devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adsAllowedProvider.overrideWithValue(false),
          ...quietOrbOverrides,
          bankAccessControllerProvider.overrideWith(QuietBank.new),
          dailyBriefProvider.overrideWithValue(const <BriefItem>[]),
          knowledgeMapControllerProvider.overrideWith(() => _Map(inputs)),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const BrainHubScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  const inputs = MapInputs(
    limit: 5000,
    committed: 1200,
    available: 3300,
    subscriptions: <MapLine>[MapLine('نتفليكس', 200, detail: '200/شهر')],
    lowPantry: <MapStock>[MapStock('لبن', '1 علبة')],
  );

  testWidgets('renders the title, the state line and the map', (tester) async {
    await pump(tester, inputs);

    expect(find.text('عقل زاد'), findsOneWidget);
    expect(find.text('متصل ويتعلم'), findsOneWidget);
    // One node per area, and no filter bar repeating them.
    expect(find.text('المخزن'), findsOneWidget);
    expect(find.byKey(brainNodeKey(MapDomainKey.pantry)), findsOneWidget);
    expect(find.text('الكل'), findsNothing);
    // No technical indicators for the customer.
    expect(find.text('مؤشر الثبات'), findsNothing);
    expect(find.text('قرارات النهارده'), findsNothing);
    // «حالة زاد» is the page's footer now; the order test finds it there.
  });

  testWidgets('says so when there is nothing to draw yet', (tester) async {
    await pump(tester, const MapInputs());

    expect(find.text('زاد لسه بيتعلم عنك'), findsOneWidget);
    expect(find.text('الكل'), findsNothing);
    // Nothing drawn, so the eyebrow counts nothing, not the budget hub.
    expect(find.text('لسه مفيش عناصر'), findsOneWidget);
    expect(find.text('1 عنصر متصل'), findsNothing);
  });

  testWidgets('today and the month first, two groups, the status last', (
    tester,
  ) async {
    // Tall enough to lay the whole page out at once.
    tester.view
      ..physicalSize = const Size(412, 4000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester, inputs, keepSize: true);

    var above = 0.0;
    for (final title in <String>[
      'موجز زاد النهارده',
      'تحليل زاد',
      'شغل زاد',
      'اللي زاد عمله ليك',
      'زاد صح كام مرة',
      'فريق زاد',
      'زاد يعرفك قد إيه',
      'زاد عارف عني إيه',
      'أرقام بيتك',
      'معمل زاد',
      'حالة زاد',
    ]) {
      expect(find.text(title), findsOneWidget);
      final at = tester.getTopLeft(find.text(title)).dy;
      expect(at, greaterThan(above), reason: '$title is out of its order');
      above = at;
    }
    // The doors that repeated the app are gone: the family has its own tab,
    // and the page opens on the map (the full map is inside the memory).
    expect(find.text('بيتك وعيلتك'), findsNothing);
    expect(find.text('خريطة زاد'), findsNothing);
  });

  // For the owner's review only: `ZAD_SCREENS=1 flutter test --update-goldens
  // test/features/brain/brain_world_test.dart` writes
  // build/screens/world_brain.png. Skipped in a normal run.
  testWidgets('screenshot: the dark brain world', (tester) async {
    await loadZadFonts();
    tester.view
      ..physicalSize = const Size(860, 1864)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await pump(tester, inputs, keepSize: true);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../build/screens/world_brain.png'),
    );
  }, skip: Platform.environment['ZAD_SCREENS'] != '1');
}
