/// The accent the UI wears today: a weekly rotation of tasteful palettes
/// derived from the app's own colours, overridden by Ramadan, the two Eids and
/// Saudi National Day. Pure: [seasonAccent] never reads the clock.
library;

import 'package:flutter/painting.dart';
import 'package:zad/core/design/tokens/zad_palette.dart';
import 'package:zad/shared/seasons/season_theme.dart';
import 'package:zad/shared/seasons/season_wash.dart';

/// One accent set.
class SeasonAccent {
  /// Creates it.
  const new({required this.id, required this.accent, required this.tint});

  /// `base` (the look as it always was), `week1`..`week3`, or an occasion's
  /// [ZadSeason] name.
  final String id;

  /// The primary colour on the light theme; white text stays readable on it.
  final Color accent;

  /// A hint of colour for the page background.
  final Color tint;

  /// True when it changes nothing.
  bool get isBase => id == 'base';
}

// Week 0 is the current emerald, untouched; the rest lean it toward the
// palette's mustard, terracotta and lighter emerald.
final List<Color> _weekly = <Color>[
  ZadPalette.forestEmerald,
  ZadPalette.forestEmeraldLight,
  Color.lerp(ZadPalette.forestEmerald, ZadPalette.mustardDark, 0.3)!,
  Color.lerp(ZadPalette.forestEmerald, ZadPalette.terracottaDark, 0.25)!,
];

const Set<ZadSeason> _occasions = <ZadSeason>{
  ZadSeason.ramadan,
  ZadSeason.eidFitr,
  ZadSeason.eidAdha,
  ZadSeason.saudi,
};

/// The accent for [now] (a civil date in the user's zone) in [country].
SeasonAccent seasonAccent(DateTime now, {String country = ''}) {
  final occasion = countryOccasion(now, country);
  if (occasion != null && _occasions.contains(occasion)) {
    final (a, b) = seasonColors(occasion);
    return SeasonAccent(id: occasion.name, accent: a, tint: b);
  }
  // Whole weeks since a Monday; UTC so a daylight-saving shift cannot skip one.
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(2024)).inDays;
  final week = (days ~/ 7) % _weekly.length;
  return SeasonAccent(
    id: week == 0 ? 'base' : 'week$week',
    accent: _weekly[week],
    tint: _weekly[week],
  );
}
