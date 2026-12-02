// The home scene and its Zado: every part of the day paints, a tap makes him
// jump, and with motion off everything holds still.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/home_world_scene.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import '../../support/quiet_household.dart';

Widget _app({required Widget home, bool still = false}) => ProviderScope(
  overrides: [...quietOrbOverrides],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: ZadL10n.supportedLocales,
    localizationsDelegates: ZadL10n.localizationsDelegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: child!,
    ),
    home: Scaffold(body: home),
  ),
);

Widget _world(HomeDayPhase phase) => ZadWorldScaffold(
  world: ZadWorld.home,
  title: 'T',
  scene: (loop) => HomeWorldScene(loop, phase: phase),
  zado: ZadWorldZado(left: 30, top: 58, state: phase.pose),
  onZadoTap: () {},
  slivers: const <Widget>[],
);

void main() {
  // The test config turns the loops off; each test here asks for its own.
  tearDown(() => ZadIdleMotion.loops = false);

  for (final phase in HomeDayPhase.values) {
    testWidgets('${phase.name}: paints, and a tap jumps', (tester) async {
      ZadIdleMotion.loops = true;
      await tester.pumpWidget(_app(home: _world(phase)));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byType(CompanionOrb));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 90));
        expect(tester.takeException(), isNull);
      }
      expect(
        tester.widget<CompanionOrb>(find.byType(CompanionOrb)).jumpTrigger,
        1,
      );
      // A whole round of what he does by himself.
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 210));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final reduced in <bool>[true, false]) {
    testWidgets(reduced ? 'reduced motion: still' : 'idle loops off: still', (
      tester,
    ) async {
      ZadIdleMotion.loops = reduced;
      await tester.pumpWidget(
        _app(home: _world(HomeDayPhase.noon), still: reduced),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(
        tester.widget<CompanionOrb>(find.byType(CompanionOrb)).animated,
        isFalse,
      );
      await tester.tap(find.byType(CompanionOrb));
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('screenshot: the five skies', (tester) async {
    tester.view
      ..physicalSize = const Size(860, 2360)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        still: true,
        home: Column(
          children: <Widget>[
            for (final phase in HomeDayPhase.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SizedBox(
                  width: 430,
                  height: 230,
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: CustomPaint(
                          painter: HomeWorldScene(
                            const AlwaysStoppedAnimation<double>(0.62),
                            phase: phase,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 30,
                        top: 58,
                        child: CompanionOrb(
                          look: const CompanionLook(),
                          state: phase.pose,
                          size: 150,
                          animated: false,
                          waving: phase == HomeDayPhase.noon ? 0.2 : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../build/screens/home_scenes.png'),
    );
  }, skip: Platform.environment['ZAD_SCREENS'] != '1');
}
