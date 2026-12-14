/// What Zad's orb wears for an occasion — the pet plan's «لبس المناسبات»
/// (owner-approved 2026-10-11), first step: drawn by the orb's own painter,
/// keyed off the same campaign the Home banner shows, so the orb and the
/// banner never celebrate different things.
///
/// Every look sits where the family accessories (bow, glasses, flower,
/// crown) do not: a lantern or balloons held at the side, a scarf at the
/// neck. A customer's chosen accessory is never replaced by a season.
library;

import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/domain/orb_accessory.dart';

/// The kind of look.
enum OrbOccasionLook {
  /// Nothing for the season.
  none,

  /// A fanous held at the side, swaying with the breath — Ramadan.
  lantern,

  /// Three balloons on strings, bobbing — the two Eids.
  balloons,

  /// A scarf at the neck in the occasion's own colours — national days and
  /// the new year.
  scarf,

  /// A knitted winter cap with a pom-pom — the festive winter season and
  /// the new year. Neutral on purpose: no religious symbol, so it fits every
  /// market. Worn only while no family accessory sits on the head.
  winterCap,
}

/// Which look an occasion (`app_campaigns.event_key`) gets, by the keys on
/// the live table. Commercial days (White Friday), the plain seasons (autumn,
/// back to school) and Halloween get nothing: the orb dresses for a
/// celebration, not for every banner.
OrbOccasionLook orbLookFor(String? eventKey) => switch (eventKey) {
  'ramadan' => OrbOccasionLook.lantern,
  'eid_al_fitr' || 'eid_al_adha' => OrbOccasionLook.balloons,
  'saudi_national_day' ||
  'saudi_founding_day' ||
  'egypt_october_6' ||
  'egypt_july_23' ||
  'uae_union_day' => OrbOccasionLook.scarf,
  'new_year' ||
  'festive_season' ||
  'winter' ||
  'coptic_christmas' => OrbOccasionLook.winterCap,
  _ => OrbOccasionLook.none,
};

/// A look with the occasion's colours.
@immutable
class OrbOccasion {
  /// Creates one.
  const new(this.look, {this.primary, this.secondary});

  /// Nothing worn.
  static const OrbOccasion none = OrbOccasion(OrbOccasionLook.none);

  /// The kind.
  final OrbOccasionLook look;

  /// The occasion's first colour (`theme_primary`); the look's own when null.
  final Color? primary;

  /// Its second colour (`theme_secondary`).
  final Color? secondary;

  @override
  bool operator ==(Object other) =>
      other is OrbOccasion &&
      other.look == look &&
      other.primary == primary &&
      other.secondary == secondary;

  @override
  int get hashCode => Object.hash(look, primary, secondary);
}

/// Whether the season's winter cap may be drawn: not over a worn head outfit
/// (hat, shemagh and agal, crown...) nor over a character whose own skin is
/// headgear. The cap is the only season look that sits on the head.
bool seasonCapFits(CompanionOutfit outfit, PersonaCrest? crest) =>
    !outfit.coversHead && !(crest?.isHeadgear ?? false);

/// What the orb paints on top of its body, in paint order.
enum OrbLayer {
  /// The character's own crest.
  crest,

  /// The family accessory.
  accessory,

  /// The worn outfit.
  outfit,

  /// The season's look.
  season,
}

/// The layers drawn, bottom to top. One rule for every skin, outfit,
/// accessory and season: the head holds one thing, and the order of who wins
/// is outfit, then the family accessory, then the season's cap; a skin's own
/// crest gives way to an outfit that covers the head. Nothing is painted
/// under a thing that would hide it.
List<OrbLayer> orbLayers({
  required PersonaCrest? crest,
  required CompanionOutfit outfit,
  required OrbAccessory accessory,
  required OrbOccasionLook season,
}) {
  final onHead =
      accessory == OrbAccessory.bow ||
      accessory == OrbAccessory.flower ||
      accessory == OrbAccessory.crown;
  final headFree = seasonCapFits(outfit, crest);
  return <OrbLayer>[
    if (crest != null && !outfit.coversHead) OrbLayer.crest,
    if (accessory != OrbAccessory.none &&
        (!onHead || headFree) &&
        !(accessory == OrbAccessory.glasses && outfit.onFace))
      OrbLayer.accessory,
    if (outfit != CompanionOutfit.none) OrbLayer.outfit,
    if (season != OrbOccasionLook.none &&
        (season != OrbOccasionLook.winterCap || (headFree && !onHead)))
      OrbLayer.season,
  ];
}
