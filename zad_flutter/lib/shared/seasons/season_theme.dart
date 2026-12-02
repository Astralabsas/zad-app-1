// Pure Dart: no Flutter imports, no providers.
//
// The caller passes a civil date already expressed in the account's market
// time zone. This file never reads DateTime.now().

/// The seasonal moods Zad can dress the app in.
enum ZadSeason {
  /// Dec 25 to Dec 30.
  christmas,

  /// Dec 31 to Jan 7.
  newYear,
}

/// The user's choice: a master switch and which seasons they want.
class SeasonPrefs {
  /// Everything on by default; the settings toggle turns it off.
  const new({
    this.enabled = true,
    this.chosen = const {ZadSeason.christmas, ZadSeason.newYear},
  });

  /// Master switch.
  final bool enabled;

  /// The seasons the user wants to see.
  final Set<ZadSeason> chosen;
}

/// Returns the season active on [civilNow] (only year, month and day are
/// used), or null when seasons are disabled, the date is outside the window
/// (Dec 25 through Jan 7 inclusive), or the season is not in `prefs.chosen`.
ZadSeason? activeSeason(DateTime civilNow, SeasonPrefs prefs) {
  if (!prefs.enabled) return null;

  final ZadSeason? season;
  if (civilNow.month == DateTime.december && civilNow.day >= 25) {
    season = civilNow.day <= 30 ? ZadSeason.christmas : ZadSeason.newYear;
  } else if (civilNow.month == DateTime.january && civilNow.day <= 7) {
    season = ZadSeason.newYear;
  } else {
    season = null;
  }

  if (season == null || !prefs.chosen.contains(season)) return null;
  return season;
}
