/// The zone the account keeps its calendar in.
///
/// Every civil-time question the app asks — which day a dose belongs to, which
/// day a carton expires on, which period a transaction falls in — has to be
/// asked in the **account's market zone**, because that is the zone the server
/// answers in. The device's own zone is never the answer: a customer in Cairo
/// travelling through Dubai still takes their eight o'clock tablet at eight in
/// Cairo, and the server's reminder says so.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/period/market_calendar.dart';
import 'package:zad/shared/budget/data/budget_repository.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/settings/data/settings_repository.dart';

/// The account's market zone, as an IANA name.
///
/// Read in the order that best matches the server:
///
/// 0. the zone the customer chose in settings (`zad_users.timezone`);
/// 1. `marketTimeZone(country)` from the cached settings row — the literal
///    mirror of `zad_market_timezone(u.country)`, which is exactly what
///    `zad_enqueue_missed_doses` feeds into its slot arithmetic;
/// 2. the `timezone` the last budget snapshot came back with, which the server
///    computed the same way and which is present even before the settings row
///    has been fetched;
/// 3. `Africa/Cairo` — the SQL's own fallback for an unknown country, and
///    deliberately not the device's zone.
final accountTimeZoneProvider = Provider<String>((ref) {
  final settings = ref.watch(cachedAccountSettingsProvider);
  // The zone the customer chose (zad_users.timezone) beats their market's.
  final chosen = settings?.timezone;
  if (chosen != null && chosen.isNotEmpty) return chosen;
  final country = settings?.country;
  if (country != null && country.isNotEmpty) return marketTimeZone(country);

  final fromBudget = ref.watch(budgetRepositoryProvider).cached()?.timeZone;
  if (fromBudget != null && fromBudget.isNotEmpty) return fromBudget;

  return 'Africa/Cairo';
});

/// The account's country (ISO alpha-2) from the settings already on the
/// device, or null — never a network read, and never an error: a screen that
/// only tailors its suggestions to the market (the BNPL companies offered)
/// must open without it.
final accountCountryProvider = Provider<String?>((ref) {
  try {
    final country = ref.watch(cachedAccountSettingsProvider)?.country;
    return country == null || country.isEmpty ? null : country;
  } on Object {
    return null;
  }
});

/// What to send a server function as its `p_tz` argument, read fresh on each
/// call.
///
/// Uses the account's explicit `timezone` if set, otherwise `marketTimeZone`
/// for the cached `country` (which falls back to `'Africa/Cairo'`). Never
/// sends the empty string: `zad_budget_state_legacy` is invoker-rights and
/// falls back to `public.zad_account_timezone(p_user)` when `p_tz` is empty,
/// which is revoked from `authenticated` (42501 permission denied).
///
/// Never a zone the server handed back earlier.
///
/// A function rather than a value for the same reason as
/// `signedInUserIdProvider`: the country can be chosen after this provider is
/// built, and a captured value would go on sending the old answer.
final serverTimeZoneArgumentProvider = Provider<String Function()>((ref) {
  final settings = ref.watch(settingsRepositoryProvider);
  return () {
    final s = settings.cached();
    final chosen = s?.timezone?.trim();
    if (chosen != null && chosen.isNotEmpty) return chosen;
    final country = s?.country;
    return isKnownMarket(country)
        ? marketTimeZone(country)
        : marketTimeZone(null);
  };
});

/// The civil day [now] falls on in [zone] (an IANA name), as midnight UTC —
/// the shape `InventoryItem.expiryDate` keeps. «Today» for an expiry is the
/// account's day, not the device's: 1 a.m. in Riyadh is still yesterday on a
/// phone left on Cairo time, and the other way round.
DateTime civilDayIn(DateTime now, String zone) {
  final local = tz.TZDateTime.from(now.toUtc(), tz.getLocation(zone));
  return DateTime.utc(local.year, local.month, local.day);
}
