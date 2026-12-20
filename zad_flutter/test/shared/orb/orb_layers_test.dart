// The orb's layer order (5.10): for every skin, outfit, accessory and season,
// nothing is painted under a thing that would hide it, and the goldens show
// each outfit on every skin as a sheet (rows: skins; columns: bare, crown
// accessory, the season's winter cap). The extras sheet adds the other
// accessories and occasion looks as columns.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/domain/orb_accessory.dart';
import 'package:zad/shared/orb/domain/orb_occasion.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

import '../../support/quiet_household.dart';

/// Pumps every skin in [o] as a row of [cols] and matches [file] as a golden.
Future<void> _goldenSheet(
  WidgetTester tester,
  CompanionOutfit o,
  List<(OrbAccessory, OrbOccasion)> cols,
  String file,
) async {
  await tester.binding.setSurfaceSize(Size(90.0 * cols.length, 90.0 * 12));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: quietOrbOverrides,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: const ValueKey('sheet'),
          child: ColoredBox(
            color: const Color(0xFFEFF3F1),
            child: Column(
              children: [
                for (final p in CompanionPersona.values)
                  Row(
                    children: [
                      for (final (a, s) in cols)
                        SizedBox(
                          width: 90,
                          height: 90,
                          child: CompanionOrb(
                            size: 80,
                            animated: false,
                            accessory: a,
                            occasion: s,
                            look: CompanionLook(persona: p, outfit: o),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await expectLater(
    find.byKey(const ValueKey('sheet')),
    matchesGoldenFile(file),
  );
}

void main() {
  test('layers keep one order and never hide each other', () {
    for (final p in CompanionPersona.values) {
      for (final o in CompanionOutfit.values) {
        for (final a in OrbAccessory.values) {
          for (final s in OrbOccasionLook.values) {
            final l = orbLayers(
              crest: p.crest,
              outfit: o,
              accessory: a,
              season: s,
            );
            final why = '${p.id} ${o.id} ${a.prefValue} ${s.name}';
            expect(
              l.map((x) => x.index).toList(),
              orderedEquals(l.map((x) => x.index).toList()..sort()),
            );
            expect(l.contains(OrbLayer.crest), !o.coversHead, reason: why);
            final head =
                a == OrbAccessory.bow ||
                a == OrbAccessory.flower ||
                a == OrbAccessory.crown;
            final free = !o.coversHead && !p.crest.isHeadgear;
            // A head accessory shows only on a free head.
            expect(
              l.contains(OrbLayer.accessory),
              a != OrbAccessory.none &&
                  (!head || free) &&
                  !(a == OrbAccessory.glasses && o.onFace),
              reason: why,
            );
            // The winter cap needs a free head with no head accessory.
            expect(
              l.contains(OrbLayer.season),
              s != OrbOccasionLook.none &&
                  (s != OrbOccasionLook.winterCap || (free && !head)),
              reason: why,
            );
            expect(l.contains(OrbLayer.outfit), o != CompanionOutfit.none);
          }
        }
      }
    }
  });

  for (final o in CompanionOutfit.values) {
    testWidgets('golden: ${o.id} on every skin', (tester) async {
      const cols = <(OrbAccessory, OrbOccasion)>[
        (OrbAccessory.none, OrbOccasion.none),
        (OrbAccessory.crown, OrbOccasion.none),
        (OrbAccessory.none, OrbOccasion(OrbOccasionLook.winterCap)),
      ];
      await _goldenSheet(tester, o, cols, 'goldens/orb_${o.id}.png');
    });

    testWidgets('golden: ${o.id} extras on every skin', (tester) async {
      const cols = <(OrbAccessory, OrbOccasion)>[
        (OrbAccessory.bow, OrbOccasion.none),
        (OrbAccessory.glasses, OrbOccasion.none),
        (OrbAccessory.flower, OrbOccasion.none),
        (OrbAccessory.none, OrbOccasion(OrbOccasionLook.lantern)),
        (OrbAccessory.none, OrbOccasion(OrbOccasionLook.balloons)),
        (OrbAccessory.none, OrbOccasion(OrbOccasionLook.scarf)),
      ];
      await _goldenSheet(tester, o, cols, 'goldens/orb_${o.id}_extras.png');
    });
  }
}
