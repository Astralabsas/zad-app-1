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
import 'package:zad/shared/orb/domain/orb_occasion.dart';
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

  test('catalog slots and quick presets stay consistent', () {
    final grouped = <CompanionOutfit>[
      ...CompanionOutfit.headwearItems,
      ...CompanionOutfit.eyewearItems,
      ...CompanionOutfit.bodyOutfitItems,
    ];
    final nonNone = CompanionOutfit.values
        .where((o) => o != CompanionOutfit.none)
        .toList();
    expect(grouped.toSet(), hasLength(grouped.length));
    expect(grouped.toSet(), nonNone.toSet());
    for (final o in CompanionOutfit.values) {
      expect(o.coversHead, o.slot == CompanionOutfitSlot.headwear);
      expect(o.onFace, o.slot == CompanionOutfitSlot.eyewear);
      expect(o.isHeadwear, o.coversHead);
      expect(o.isEyewear, o.onFace);
      expect(o.isBodyOutfit, o.slot == CompanionOutfitSlot.outfit);
    }
    final ids = companionOutfitPresets.map((p) => p.id).toSet();
    expect(ids, hasLength(companionOutfitPresets.length));
  });

  test('skin x headwear/iqal/ice-cap/outfit layer order and z-ordering', () {
    const headAccs = <OrbAccessory>{
      OrbAccessory.bow,
      OrbAccessory.flower,
      OrbAccessory.crown,
    };
    const propSeasons = <OrbOccasionLook>[
      OrbOccasionLook.lantern,
      OrbOccasionLook.balloons,
      OrbOccasionLook.scarf,
    ];

    for (final persona in CompanionPersona.values) {
      for (final outfit in CompanionOutfit.values) {
        for (final acc in OrbAccessory.values) {
          for (final season in OrbOccasionLook.values) {
            final layers = orbLayers(
              crest: persona.crest,
              outfit: outfit,
              accessory: acc,
              season: season,
            );
            final why =
                '${persona.id} x ${outfit.id} x '
                '${acc.prefValue} x ${season.name}';
            expect(layers.toSet(), hasLength(layers.length), reason: why);
            for (var i = 1; i < layers.length; i++) {
              expect(
                layers[i - 1].index,
                lessThan(layers[i].index),
                reason: why,
              );
            }
          }
        }
      }

      for (final hat in CompanionOutfit.headwearItems) {
        final bare = orbLayers(
          crest: persona.crest,
          outfit: hat,
          accessory: OrbAccessory.none,
          season: OrbOccasionLook.none,
        );
        expect(bare, <OrbLayer>[OrbLayer.outfit], reason: '${persona.id}+hat');

        for (final headAcc in headAccs) {
          final blocked = orbLayers(
            crest: persona.crest,
            outfit: hat,
            accessory: headAcc,
            season: OrbOccasionLook.winterCap,
          );
          expect(
            blocked,
            <OrbLayer>[OrbLayer.outfit],
            reason: '${persona.id}+${hat.id}+${headAcc.prefValue}+winterCap',
          );
        }

        for (final prop in propSeasons) {
          final layered = orbLayers(
            crest: persona.crest,
            outfit: hat,
            accessory: OrbAccessory.glasses,
            season: prop,
          );
          expect(
            layered,
            <OrbLayer>[OrbLayer.accessory, OrbLayer.outfit, OrbLayer.season],
            reason: '${persona.id}+${hat.id}+glasses+${prop.name}',
          );
        }
      }

      for (final eyewear in CompanionOutfit.eyewearItems) {
        final doubleGlasses = orbLayers(
          crest: persona.crest,
          outfit: eyewear,
          accessory: OrbAccessory.glasses,
          season: OrbOccasionLook.none,
        );
        expect(
          doubleGlasses,
          <OrbLayer>[OrbLayer.crest, OrbLayer.outfit],
          reason: '${persona.id}+${eyewear.id}+glasses',
        );
      }

      final iceCapLayers = orbLayers(
        crest: persona.crest,
        outfit: CompanionOutfit.bowTie,
        accessory: OrbAccessory.glasses,
        season: OrbOccasionLook.winterCap,
      );
      if (persona.crest.isHeadgear) {
        expect(
          iceCapLayers,
          <OrbLayer>[OrbLayer.crest, OrbLayer.accessory, OrbLayer.outfit],
          reason: '${persona.id} headgear blocks ice-cap',
        );
      } else {
        expect(
          iceCapLayers,
          <OrbLayer>[
            OrbLayer.crest,
            OrbLayer.accessory,
            OrbLayer.outfit,
            OrbLayer.season,
          ],
          reason: '${persona.id} layers crest < glasses < bowTie < ice-cap',
        );
      }
    }
  });

  testWidgets('every skin x headwear, iqal, ice-cap, outfit renders cleanly', (
    tester,
  ) async {
    const stages = <CompanionStage>[
      CompanionStage.seed,
      CompanionStage.companion,
      CompanionStage.sage,
    ];
    for (final stage in stages) {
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
                      state: CompanionState.happy,
                      accessory: outfit.onFace
                          ? OrbAccessory.bow
                          : OrbAccessory.glasses,
                      occasion: const OrbOccasion(OrbOccasionLook.winterCap),
                      look: CompanionLook(
                        persona: persona,
                        stage: stage,
                        outfit: outfit,
                      ),
                      size: 64,
                      animated: false,
                    ),
                ],
              ),
            ),
          ),
        );
        expect(
          tester.takeException(),
          isNull,
          reason: '${persona.id} at ${stage.name}',
        );
      }
    }
  });
}
