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

  /// Saudi national occasions.
  saudi,

  /// The UAE's Union Day.
  emirates,

  /// Kuwait's National and Liberation days.
  kuwait,

  /// Qatar's National Day.
  qatar,

  /// Turkey's fixed national days.
  turkeyNational,

  /// Turkey's religious days, as Diyanet's calendar dates them.
  turkeyReligious,

  /// The month of Ramadan.
  ramadan,

  /// Eid al-Fitr.
  eidFitr,

  /// Eid al-Adha.
  eidAdha,

  /// Coptic Christmas.
  copticChristmas;

  /// The year-end looks the customer picks one by one; the rest are a
  /// country's own occasions, under one switch
  /// ([SeasonPrefs.countryOccasions]).
  static const List<ZadSeason> yearEnd = <ZadSeason>[christmas, newYear];
}

/// Fixed-date national days (`MM-DD`, every year), officially confirmed
/// ones only (HOLIDAY_DATES_PROPOSAL, owner-approved 2026-12-03). Egypt,
/// Bahrain and Oman wait for a confirmed source.
const Map<String, (ZadSeason, Set<String>)> _nationalDays =
    <String, (ZadSeason, Set<String>)>{
      'SA': (ZadSeason.saudi, <String>{'02-22', '03-11', '09-23'}),
      'AE': (ZadSeason.emirates, <String>{'12-02', '12-03'}),
      'KW': (ZadSeason.kuwait, <String>{'02-25', '02-26'}),
      'QA': (ZadSeason.qatar, <String>{'12-18'}),
      // 28 October from noon, shown for the whole day.
      'TR': (
        ZadSeason.turkeyNational,
        <String>{'04-23', '05-01', '05-19', '07-15', '08-30', '10-28', '10-29'},
      ),
    };

/// Turkey's religious days for 2027 only (Diyanet). They move every year: a
/// year that is not listed shows nothing.
const Set<String> _turkeyReligiousDays = <String>{
  '2027-01-04', // Miraç Kandili
  '2027-01-22', // Berat Kandili
  '2027-03-05', // Kadir Gecesi
  '2027-03-08', '2027-03-09', '2027-03-10', '2027-03-11', // Ramazan Bayramı
  '2027-05-15', '2027-05-16', '2027-05-17', //
  '2027-05-18', '2027-05-19', // Kurban Bayramı
  '2027-06-06', // Hijri new year
  '2027-06-15', // Aşure
  '2027-08-13', // Mevlid Kandili
  '2027-12-02', // Regaib Kandili
  '2027-12-24', // Miraç Kandili
};

/// Countries whose rows below are written but not shown: Egypt waits for the
/// official announcement (owner, 2026-12-03). Unlocking is removing it here.
const Set<String> kLockedOccasionCountries = <String>{'EG'};

/// APPROXIMATE, the moon sighting can move them a day: Eid 2027, the windows
/// of `seasonal_event_windows` (migration 20261204190000). Turkey's own Eid
/// days are Diyanet's, above.
const Set<String> _eidCountries = <String>{'SA', 'AE', 'KW', 'QA', 'EG'};
const Set<String> _eidFitrDays = <String>{
  '2027-03-09',
  '2027-03-10',
  '2027-03-11',
};
const Set<String> _eidAdhaDays = <String>{
  '2027-05-16',
  '2027-05-17',
  '2027-05-18',
  '2027-05-19',
};

/// Ramadan 2027 (the same table's window). Turkey's start is Diyanet's; the
/// Gulf's is APPROXIMATE (owner approved 8 February, 2026-12-04).
const Set<String> _ramadanCountries = <String>{
  'TR', 'SA', 'AE', 'KW', 'QA', 'EG', //
};
const String _ramadanFrom = '2027-02-08';
const String _ramadanTo = '2027-03-08';

/// [country]'s own occasion on [civilNow], or null.
ZadSeason? countryOccasion(
  DateTime civilNow,
  String? country, {
  Set<String> locked = kLockedOccasionCountries,
}) {
  final code = country?.toUpperCase();
  final md =
      '${civilNow.month.toString().padLeft(2, '0')}-'
      '${civilNow.day.toString().padLeft(2, '0')}';
  if (code == null || locked.contains(code)) return null;
  final date = '${civilNow.year}-$md';
  if (code == 'TR' && _turkeyReligiousDays.contains(date)) {
    return ZadSeason.turkeyReligious;
  }
  final national = _nationalDays[code];
  if (national != null && national.$2.contains(md)) return national.$1;
  if (_eidCountries.contains(code)) {
    if (_eidFitrDays.contains(date)) return ZadSeason.eidFitr;
    if (_eidAdhaDays.contains(date)) return ZadSeason.eidAdha;
  }
  if (_ramadanCountries.contains(code) &&
      date.compareTo(_ramadanFrom) >= 0 &&
      date.compareTo(_ramadanTo) <= 0) {
    return ZadSeason.ramadan;
  }
  // The `coptic_christmas` campaign's window, every year.
  const coptic = <String>{'01-05', '01-06', '01-07'};
  return code == 'EG' && coptic.contains(md) ? ZadSeason.copticChristmas : null;
}

/// The user's choice: a master switch and which seasons they want.
class SeasonPrefs {
  /// Everything on by default; the settings toggle turns it off.
  const new({
    this.enabled = true,
    this.chosen = const {ZadSeason.christmas, ZadSeason.newYear},
    this.countryOccasions = true,
  });

  /// Master switch.
  final bool enabled;

  /// The year-end seasons the user wants to see.
  final Set<ZadSeason> chosen;

  /// Whether the occasions of the country they are in are shown.
  final bool countryOccasions;
}

/// Returns the season active on [civilNow] (only year, month and day are
/// used): a chosen year-end season (Dec 25 through Jan 7 inclusive), else an
/// occasion of [country] when `prefs.countryOccasions`; null when neither or
/// when seasons are disabled. Coptic Christmas falls inside the year-end days
/// and wins over them.
ZadSeason? activeSeason(
  DateTime civilNow,
  SeasonPrefs prefs, {
  String? country,
  Set<String> locked = kLockedOccasionCountries,
}) {
  if (!prefs.enabled) return null;
  final own = prefs.countryOccasions
      ? countryOccasion(civilNow, country, locked: locked)
      : null;
  if (own == ZadSeason.copticChristmas) return own;

  final ZadSeason? season;
  if (civilNow.month == DateTime.december && civilNow.day >= 25) {
    season = civilNow.day <= 30 ? ZadSeason.christmas : ZadSeason.newYear;
  } else if (civilNow.month == DateTime.january && civilNow.day <= 7) {
    season = ZadSeason.newYear;
  } else {
    season = null;
  }

  if (season != null && prefs.chosen.contains(season)) return season;
  return own;
}
