/// Prayer times for one day (item 48), computed on the phone from a point:
/// nothing about where the customer is leaves the device.
library;

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:zad/shared/brain/domain/occasion.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';

/// The rows the day shows, in order. Imsak is the start of Fajr: no market
/// here has a separate official time we could cite.
enum PrayerSlot {
  /// Dawn: the fast begins.
  fajr,

  /// Sunrise.
  sunrise,

  /// Noon.
  dhuhr,

  /// Afternoon.
  asr,

  /// Sunset: iftar.
  maghrib,

  /// Night.
  isha,
}

/// What the customer chose.
@immutable
class PrayerSettings {
  /// Creates settings; the defaults are the market's method and no alerts.
  const new({
    this.offsets = const <PrayerSlot, int>{},
    this.hanafiAsr = false,
    this.iftarAlert = false,
    this.suhoorAlert = false,
    this.waterAlert = false,
    this.fasting = false,
    this.prayerAlerts = const <PrayerSlot>{},
    this.fullLevel = false,
  });

  /// Reads [toJson]'s shape; anything unreadable is a default.
  factory fromJson(Map<String, dynamic> json) => PrayerSettings(
    offsets: <PrayerSlot, int>{
      for (final s in PrayerSlot.values)
        if ((json['offsets'] as Map?)?[s.name] case final num n)
          s: n.toInt().clamp(-maxOffset, maxOffset),
    },
    hanafiAsr: json['hanafi_asr'] == true,
    iftarAlert: json['iftar_alert'] == true,
    suhoorAlert: json['suhoor_alert'] == true,
    waterAlert: json['water_alert'] == true,
    fasting: json['fasting'] == true,
    prayerAlerts: <PrayerSlot>{
      for (final s in PrayerSlot.values)
        if (s != PrayerSlot.sunrise &&
            ((json['prayer_alerts'] as List?)?.contains(s.name) ?? false))
          s,
    },
    fullLevel: json['full_level'] == true,
  );

  /// The largest manual correction, in minutes.
  static const int maxOffset = 30;

  /// Minutes added to each time, to match the customer's mosque.
  final Map<PrayerSlot, int> offsets;

  /// Whether Asr follows the Hanafi shadow length.
  final bool hanafiAsr;

  /// A notification at Maghrib.
  final bool iftarAlert;

  /// A notification [suhoorLead] before Fajr.
  final bool suhoorAlert;

  /// Water reminders in the nights of a fast.
  final bool waterAlert;

  /// «I am fasting»: a fast outside Ramadan.
  final bool fasting;

  /// The prayers the customer wants a reminder for, all year (none until
  /// chosen).
  final Set<PrayerSlot> prayerAlerts;

  /// Prayer alert level (4.20): false = a silent notice at the prayer time;
  /// true = a sound at the time plus a silent notice 10 minutes before
  /// (Fajr stays quiet).
  final bool fullLevel;

  /// Whether [day] is treated as a fasting day.
  bool fastingOn(DateTime day) => fasting || isRamadan(day);

  /// How long before Fajr the suhoor reminder rings.
  static const Duration suhoorLead = Duration(minutes: 45);

  /// For the device store.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'offsets': <String, int>{
      for (final e in offsets.entries) e.key.name: e.value,
    },
    'hanafi_asr': hanafiAsr,
    'iftar_alert': iftarAlert,
    'suhoor_alert': suhoorAlert,
    'water_alert': waterAlert,
    'fasting': fasting,
    'prayer_alerts': <String>[for (final s in prayerAlerts) s.name],
    'full_level': fullLevel,
  };

  /// A copy with the given fields changed.
  PrayerSettings copyWith({
    Map<PrayerSlot, int>? offsets,
    bool? hanafiAsr,
    bool? iftarAlert,
    bool? suhoorAlert,
    bool? waterAlert,
    bool? fasting,
    Set<PrayerSlot>? prayerAlerts,
    bool? fullLevel,
  }) => PrayerSettings(
    offsets: offsets ?? this.offsets,
    hanafiAsr: hanafiAsr ?? this.hanafiAsr,
    iftarAlert: iftarAlert ?? this.iftarAlert,
    suhoorAlert: suhoorAlert ?? this.suhoorAlert,
    waterAlert: waterAlert ?? this.waterAlert,
    fasting: fasting ?? this.fasting,
    prayerAlerts: prayerAlerts ?? this.prayerAlerts,
    fullLevel: fullLevel ?? this.fullLevel,
  );
}

/// The capital of each market, for a phone that has not shared a location.
/// Read from the market table (`kMarkets`).
final Map<String, GeoPoint> kMarketCapitals = <String, GeoPoint>{
  for (final m in kMarkets)
    if (m.capital case final c?) m.country: GeoPoint(c.$1, c.$2),
};

/// Whether [day] falls in Ramadan, by the Umm al-Qura dates the app ships.
bool isRamadan(DateTime day) {
  final date = DateTime.utc(day.year, day.month, day.day);
  DateTime utc(String iso) => DateTime.parse('${iso}T00:00:00Z');
  final eids = kHijriOccasionDays[OccasionKind.eidFitr]!.map(utc).toList();
  for (final start in kHijriOccasionDays[OccasionKind.ramadan]!.map(utc)) {
    final end = eids.where((e) => e.isAfter(start)).firstOrNull;
    if (end != null && !date.isBefore(start) && date.isBefore(end)) {
      return true;
    }
  }
  return false;
}

/// Minutes each Gulf market's official timetable differs from its method,
/// added before the customer's own corrections. Taken from the official
/// figures for the capitals on one December day (2026-12-05): not checked in
/// other seasons. AE has no Dhuhr correction on purpose: the figure given,
/// 12:12, is before solar noon in Abu Dhabi, so it was not adopted.
const Map<String, Map<PrayerSlot, int>> _marketMinutes =
    <String, Map<PrayerSlot, int>>{
      'SA': <PrayerSlot, int>{PrayerSlot.fajr: 3, PrayerSlot.sunrise: 1},
      'AE': <PrayerSlot, int>{
        PrayerSlot.fajr: -3,
        PrayerSlot.sunrise: -3,
        PrayerSlot.asr: -1,
        PrayerSlot.isha: 1,
      },
      'KW': <PrayerSlot, int>{
        PrayerSlot.fajr: -2,
        PrayerSlot.sunrise: -2,
        PrayerSlot.asr: 4,
        PrayerSlot.maghrib: 2,
        PrayerSlot.isha: 1,
      },
      'QA': <PrayerSlot, int>{
        PrayerSlot.fajr: 4,
        PrayerSlot.sunrise: 1,
        PrayerSlot.dhuhr: 1,
        PrayerSlot.asr: 3,
      },
    };

CalculationParameters _method(String? country) =>
    switch (marketFor(country)?.prayerMethod) {
      'egyptian' => CalculationMethodParameters.egyptian(),
      'ummAlQura' => CalculationMethodParameters.ummAlQura(),
      'dubai' => CalculationMethodParameters.dubai(),
      'kuwait' => CalculationMethodParameters.kuwait(),
      'qatar' => CalculationMethodParameters.qatar(),
      'turkiye' => CalculationMethodParameters.turkiye(),
      _ => CalculationMethodParameters.muslimWorldLeague(),
    };

/// The day's times as UTC instants, with the customer's corrections.
Map<PrayerSlot, DateTime> prayerDay({
  required DateTime day,
  required GeoPoint at,
  required String? country,
  PrayerSettings settings = const PrayerSettings(),
}) {
  final params = _method(country)
    ..madhab = settings.hanafiAsr ? Madhab.hanafi : Madhab.shafi;
  final times = PrayerTimes(
    date: DateTime(day.year, day.month, day.day),
    coordinates: Coordinates(at.lat, at.lon),
    calculationParameters: params,
  );
  // Umm al-Qura delays Isha by 30 more minutes in Ramadan.
  final ramadanIsha = country?.toUpperCase() == 'SA' && isRamadan(day) ? 30 : 0;
  final market = _marketMinutes[country?.toUpperCase()];
  DateTime shift(PrayerSlot s, DateTime t, [int extra = 0]) => t.toUtc().add(
    Duration(minutes: (market?[s] ?? 0) + (settings.offsets[s] ?? 0) + extra),
  );
  return <PrayerSlot, DateTime>{
    PrayerSlot.fajr: shift(PrayerSlot.fajr, times.fajr),
    PrayerSlot.sunrise: shift(PrayerSlot.sunrise, times.sunrise),
    PrayerSlot.dhuhr: shift(PrayerSlot.dhuhr, times.dhuhr),
    PrayerSlot.asr: shift(PrayerSlot.asr, times.asr),
    PrayerSlot.maghrib: shift(PrayerSlot.maghrib, times.maghrib),
    PrayerSlot.isha: shift(PrayerSlot.isha, times.isha, ramadanIsha),
  };
}
