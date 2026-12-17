import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/domain/orb_accessory.dart';
import 'package:zad/shared/orb/domain/orb_occasion.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../../support/quiet_household.dart';

void main() {
  testWidgets('stops ticker and blink timers when animations are disabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: quietOrbOverrides,
        child: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: CompanionOrb(
              look: CompanionLook(persona: CompanionPersona.mishmish),
              occasion: OrbOccasion.none,
              size: 120,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 6));
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stops ticker and blink timers when TickerMode is disabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: quietOrbOverrides,
        child: const TickerMode(
          enabled: false,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: CompanionOrb(
              look: CompanionLook(persona: CompanionPersona.zado),
              occasion: OrbOccasion.none,
              size: 96,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 6));
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('toggling animated off and disposing mid-tap leaves no timers', (
    tester,
  ) async {
    Widget buildOrb({required bool animated}) => ProviderScope(
      overrides: quietOrbOverrides,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: CompanionOrb(
          look: const CompanionLook(persona: CompanionPersona.zado),
          occasion: OrbOccasion.none,
          animated: animated,
          onTap: () {},
        ),
      ),
    );

    await tester.pumpWidget(buildOrb(animated: true));
    await tester.tap(find.byType(CompanionOrb));
    await tester.pump(const Duration(milliseconds: 40));

    await tester.pumpWidget(buildOrb(animated: false));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
    expect(tester.takeException(), isNull);
  });

  testWidgets('plush focused, coverEyes, and seed glasses render cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: quietOrbOverrides,
        child: const Directionality(
          textDirection: TextDirection.rtl,
          child: CompanionOrb(
            state: CompanionState.focused,
            accessory: OrbAccessory.glasses,
            occasion: OrbOccasion.none,
            look: CompanionLook(
              persona: CompanionPersona.mishmish,
              stage: CompanionStage.seed,
            ),
            coverEyes: true,
            animated: false,
            size: 120,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
