// The app's copy of the wardrobe (companion_offers.dart) against the
// migration that seeds zad_companion_items: same ids, kinds, unlocks, prices.
// A price or an unlock changed on one side only would show the customer one
// thing and charge another.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/companion/domain/companion_offers.dart';

void main() {
  final sql = <String>[
    '20261012030000_companion',
    '20261231000000_companion_store',
  ].map((n) => File('../supabase/migrations/$n.sql').readAsStringSync()).join();
  final row = RegExp(
    r"\('(\w+)',\s*'(\w+)',\s*'[^']*',\s*'(\w+)',\s*(\w+),\s*('?\w+'?),\s*(\w+),\s*('?\w+'?),\s*([\d.]+|null),\s*\d+\)",
  );
  final server = <String, List<String>>{
    for (final m in row.allMatches(sql))
      m.group(1)!: <String>[
        m.group(2)!,
        m.group(3)!,
        m.group(4)!,
        m.group(5)!.replaceAll("'", ''),
        m.group(6)!,
        m.group(8)!,
      ],
  };

  test('the migrations seed 29 items', () {
    expect(server, hasLength(29));
  });

  test('the second shelf is for seeds only: nothing to buy on Play', () {
    final added = companionOffers.where(
      (o) =>
          File('../supabase/migrations/20261231000000_companion_store.sql')
              .readAsStringSync()
              .contains("('${o.id}',"),
    );
    expect(added, hasLength(10));
    for (final o in added) {
      expect(o.unlock, OfferUnlock.seeds, reason: o.id);
      expect(o.usdPrice, isNull, reason: o.id);
    }
  });

  test('every offer matches its row in zad_companion_items', () {
    expect(companionOffers.map((o) => o.id).toSet(), server.keys.toSet());
    for (final o in companionOffers) {
      final r = server[o.id]!;
      expect(r[0], o.kind.name, reason: '${o.id} kind');
      expect(r[1], o.unlock.name, reason: '${o.id} unlock');
      expect(
        r[2],
        o.unlockValue?.toString() ?? 'null',
        reason: '${o.id} unlock value',
      );
      expect(r[3], o.season ?? 'null', reason: '${o.id} season');
      expect(r[4], o.seedPrice?.toString() ?? 'null', reason: '${o.id} seeds');
      expect(r[5], o.usdPrice?.toString() ?? 'null', reason: '${o.id} usd');
    }
  });

  test('every offer is something the orb can draw', () {
    for (final o in companionOffers) {
      switch (o.kind) {
        case OfferKind.persona:
          expect(CompanionPersona.byId(o.id).id, o.id);
        case OfferKind.outfit:
          expect(CompanionOutfit.byId(o.id).id, o.id);
        case OfferKind.background:
          expect(CompanionBackground.byId(o.id).id, o.id);
      }
    }
  });
}
