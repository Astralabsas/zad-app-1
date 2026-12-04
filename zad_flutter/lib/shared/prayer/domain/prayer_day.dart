/// Prayer times for one day (item 48), computed on the phone from a point:
/// nothing about where the customer is leaves the device.
library;

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:zad/shared/brain/domain/occasion.dart';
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
  };

  /// A copy with the given fields changed.
  PrayerSettings copyWith({
    Map<PrayerSlot, int>? offsets,
    bool? hanafiAsr,
    bool? iftarAlert,
    bool? suhoorAlert,
  }) => PrayerSettings(
    offsets: offsets ?? this.offsets,
    hanafiAsr: hanafiAsr ?? this.hanafiAsr,
    iftarAlert: iftarAlert ?? this.iftarAlert,
    suhoorAlert: suhoorAlert ?? this.suhoorAlert,
  );
}

/// The capital of each market, for a phone that has not shared a location.
const Map<String, GeoPoint> kMarketCapitals = <String, GeoPoint>{
  'EG': GeoPoint(30.0444, 31.2357),
  'SA': GeoPoint(24.7136, 46.6753),
  'AE': GeoPoint(24.4539, 54.3773),
  'KW': GeoPoint(29.3759, 47.9774),
  'QA': GeoPoint(25.2854, 51.5310),
  'TR': GeoPoint(39.9334, 32.8597),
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

CalculationParameters _method(String? country) =>
    switch (country?.toUpperCase()) {
      'EG' => CalculationMethodParameters.egyptian(),
      'SA' => CalculationMethodParameters.ummAlQura(),
      'AE' => CalculationMethodParameters.dubai(),
      'KW' => CalculationMethodParameters.kuwait(),
      'QA' => CalculationMethodParameters.qatar(),
      'TR' => CalculationMethodParameters.turkiye(),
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
  DateTime shift(PrayerSlot s, DateTime t, [int extra = 0]) =>
      t.toUtc().add(Duration(minutes: (settings.offsets[s] ?? 0) + extra));
  return <PrayerSlot, DateTime>{
    PrayerSlot.fajr: shift(PrayerSlot.fajr, times.fajr),
    PrayerSlot.sunrise: shift(PrayerSlot.sunrise, times.sunrise),
    PrayerSlot.dhuhr: shift(PrayerSlot.dhuhr, times.dhuhr),
    PrayerSlot.asr: shift(PrayerSlot.asr, times.asr),
    PrayerSlot.maghrib: shift(PrayerSlot.maghrib, times.maghrib),
    PrayerSlot.isha: shift(PrayerSlot.isha, times.isha, ramadanIsha),
  };
}
