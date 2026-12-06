// Every outfit on every character (item 58b): the owner saw clothes ruin a
// skin, so each pair is painted, at the pet's small size and the studio's, and
// the new backgrounds are painted awake.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/companion/presentation/companion_world_scene.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/application/orb_accessory_controller.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/domain/orb_accessory.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

class _NoAccessory extends OrbAccessoryController {
  @override
  OrbAccessory build() => OrbAccessory.none;
}

void main() {
  testWidgets('every character wears every outfit, small and large', (
    tester,
  ) async {
    for (final size in <double>[40, 160]) {
      for (final persona in CompanionPersona.values) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [orbAccessoryProvider.overrideWith(_NoAccessory.new)],
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Wrap(
                children: <Widget>[
                  for (final outfit in CompanionOutfit.values)
                    CompanionOrb(
                      state: CompanionState.idle,
                      look: CompanionLook(
                        persona: persona,
                        outfit: outfit,
                        // The seed shell is the other face position.
                        stage: size < 100
                            ? CompanionStage.seed
                            : CompanionStage.sage,
                      ),
                      size: size,
                      animated: false,
                    ),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: persona.id);
      }
    }
  });

  testWidgets('the painted backgrounds draw, awake and asleep', (tester) async {
    for (final background in CompanionBackground.values) {
      for (final awake in <bool>[true, false]) {
        await tester.pumpWidget(
          CustomPaint(
            size: const Size(430, 226),
            painter: CompanionWorldScene(
              const AlwaysStoppedAnimation<double>(0.6),
              background: background,
              awake: awake,
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: background.id);
      }
    }
  });

  test("only hats hide a character's own mark", () {
    expect(CompanionOutfit.bowTie.coversHead, isFalse);
    expect(CompanionOutfit.roundGlasses.coversHead, isFalse);
    expect(CompanionOutfit.crown.coversHead, isTrue);
    expect(CompanionOutfit.headphones.coversHead, isTrue);
  });
}
