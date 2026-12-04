/// The seasonal look: the customer's choice (kept on the device) and the
/// season that is active today in the account's zone.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/market/application/network_country.dart';
import 'package:zad/shared/seasons/season_theme.dart';

/// The choice, kept in the `device` box (a sign-out does not clear it).
/// Stored as `on|christmas,newYear` (or `off|…`), with `|no-country` added
/// when the country's occasions are switched off.
class SeasonPrefsController extends Notifier<SeasonPrefs> {
  static const String _key = 'season_prefs';

  @override
  SeasonPrefs build() => decode(ref.read(localStoreProvider).device.get(_key));

  /// The master switch.
  void setEnabled({required bool enabled}) => _save(
    SeasonPrefs(
      enabled: enabled,
      chosen: state.chosen,
      countryOccasions: state.countryOccasions,
    ),
  );

  /// Shows or hides the occasions of the country the customer is in.
  void setCountryOccasions({required bool on}) => _save(
    SeasonPrefs(
      enabled: state.enabled,
      chosen: state.chosen,
      countryOccasions: on,
    ),
  );

  /// Adds or removes one occasion.
  void setChosen(ZadSeason season, {required bool on}) {
    final next = <ZadSeason>{...state.chosen};
    if (on) {
      next.add(season);
    } else {
      next.remove(season);
    }
    _save(
      SeasonPrefs(
        enabled: state.enabled,
        chosen: next,
        countryOccasions: state.countryOccasions,
      ),
    );
  }

  void _save(SeasonPrefs next) {
    state = next;
    unawaited(ref.read(localStoreProvider).device.put(_key, encode(next)));
  }

  /// Text form of [p].
  @visibleForTesting
  static String encode(SeasonPrefs p) =>
      '${p.enabled ? 'on' : 'off'}|${p.chosen.map((s) => s.name).join(',')}'
      '${p.countryOccasions ? '' : '|no-country'}';

  /// Reads [raw]; anything missing or unreadable is the default (all on).
  @visibleForTesting
  static SeasonPrefs decode(Object? raw) {
    if (raw is! String) return const SeasonPrefs();
    final parts = raw.split('|');
    if (parts.length != 2 && parts.length != 3) return const SeasonPrefs();
    final chosen = <ZadSeason>{
      for (final n in parts[1].split(','))
        for (final s in ZadSeason.values)
          if (s.name == n) s,
    };
    return SeasonPrefs(
      enabled: parts[0] != 'off',
      chosen: chosen,
      countryOccasions: parts.length == 2,
    );
  }
}

/// The customer's choice.
final seasonPrefsProvider =
    NotifierProvider<SeasonPrefsController, SeasonPrefs>(
      SeasonPrefsController.new,
    );

/// The season dressing the app today, or null. A country's occasions follow
/// the country the campaigns follow: the mobile network's (a traveller to
/// Turkey sees Turkey's), else the account's market on Wi-Fi without a SIM.
final activeSeasonProvider = Provider<ZadSeason?>((ref) {
  final local = tz.TZDateTime.from(
    ref.watch(nowProvider)().toUtc(),
    tz.getLocation(ref.watch(accountTimeZoneProvider)),
  );
  return activeSeason(
    DateTime(local.year, local.month, local.day),
    ref.watch(seasonPrefsProvider),
    country:
        ref.watch(networkCountryProvider).value ??
        ref.watch(accountCountryProvider),
  );
});
