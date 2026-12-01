// E9: the occasion in every world — the particles and pines over the scene,
// Zado dressed for it, nothing on a plain day, and stillness on request.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/application/home_campaign.dart';
import 'package:zad/features/home/presentation/campaign_banner.dart';
import 'package:zad/features/home/presentation/pines_decor.dart';
import 'package:zad/shared/campaigns/application/market_season.dart';
import 'package:zad/shared/campaigns/domain/campaign.dart';
import 'package:zad/shared/orb/domain/orb_occasion.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import '../../support/quiet_household.dart';

ActiveCampaign _christmas() => ActiveCampaign(
  campaign: Campaign.fromJson(<String, dynamic>{
    'id': 'c',
    'event_key': 'coptic_christmas',
    'from_md': '01-05',
    'to_md': '01-07',
    'theme_primary': '#0F3D3E',
    'theme_secondary': '#1E3A8A',
    'particles': 'snow',
    'decor': 'pines',
    'banner_title': 't',
    'banner_body': 'b',
    'cta_text': 'c',
    'cta_prompt': 'p',
  })!,
  start: DateTime.utc(2027, 1, 5),
  end: DateTime.utc(2027, 1, 7),
  intensity: CampaignIntensity.peak,
);

class _Quiet extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {}
  @override
  bool shouldRepaint(_Quiet old) => false;
}

Widget _app(ActiveCampaign? active, {bool still = false, VoidCallback? onTap}) {
  final overrides = <Override>[
    ...quietOrbOverrides,
    homeCampaignProvider.overrideWithValue(active),
    marketSeasonProvider.overrideWithValue(active),
  ];
  return ProviderScope(
    overrides: overrides,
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
        body: ZadWorldScaffold(
          world: ZadWorld.inv,
          title: 'TITLE',
          scene: (loop) => _Quiet(),
          onZadoTap: onTap,
          slivers: const <Widget>[],
        ),
      ),
    ),
  );
}

/// What the companion's painter was told to dress him in.
OrbOccasionLook _worn(WidgetTester tester) {
  final orb = find.byWidgetPredicate(
    (w) => w is CustomPaint && '${w.painter.runtimeType}'.contains('Orb'),
  );
  final painter = tester.widget<CustomPaint>(orb.first).painter!;
  return ((painter as dynamic).occasion as OrbOccasion).look;
}

void main() {
  testWidgets('a plain day: no layer and nothing worn', (tester) async {
    await tester.pumpWidget(_app(null));
    await tester.pump();
    expect(find.byType(CampaignParticlesLayer), findsNothing);
    expect(find.byType(PinesDecor), findsNothing);
    expect(_worn(tester), OrbOccasionLook.none);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a pines campaign: quiet snow, pines and a dressed Zado', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(_app(_christmas(), onTap: () => taps++));
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      find.byKey(const ValueKey<String>('world-season-coptic_christmas')),
      findsOne,
    );
    final layer = tester.widget<CampaignParticlesLayer>(
      find.byType(CampaignParticlesLayer),
    );
    expect(layer.kind, CampaignParticles.snow);
    expect(layer.intensity, CampaignIntensity.medium);
    expect(layer.still, isFalse);
    expect(find.byType(PinesDecor), findsOne);
    expect(_worn(tester), OrbOccasionLook.winterCap);
    // The layer takes no tap from the companion under it.
    await tester.tap(find.byType(CompanionOrb));
    expect(taps, 1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('remove-animations freezes the snow and the lights', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_christmas(), still: true));
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester
          .widget<CampaignParticlesLayer>(find.byType(CampaignParticlesLayer))
          .still,
      isTrue,
    );
    expect(tester.widget<PinesDecor>(find.byType(PinesDecor)).still, isTrue);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(const SizedBox());
  });
}
