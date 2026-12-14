// The season's winter cap never goes over a worn head outfit or a skin that
// is already headgear (beret, sugar cap).

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/domain/orb_occasion.dart';

void main() {
  test('the cap fits only a bare head on a skin without headgear', () {
    for (final p in CompanionPersona.values) {
      for (final o in CompanionOutfit.values) {
        expect(
          seasonCapFits(o, p.crest),
          !o.coversHead &&
              p.crest != PersonaCrest.beret &&
              p.crest != PersonaCrest.sugar,
          reason: '${p.id} + ${o.id}',
        );
      }
    }
    expect(seasonCapFits(CompanionOutfit.shemagh, null), isFalse);
    expect(seasonCapFits(CompanionOutfit.none, null), isTrue);
  });
}
