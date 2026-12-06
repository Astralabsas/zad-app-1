/// What the prayer page counts down to and what rings (item 48): the next
/// prayer on any day of the year, the next Ramadan, and one reminder per
/// chosen prayer for the coming week. Pure: the caller gives the clock and the
/// times.
library;

import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/shared/brain/domain/occasion.dart';
import 'package:zad/shared/prayer/domain/prayer_day.dart';

/// The prayers a reminder can be set for: sunrise is a time, not a prayer.
const List<PrayerSlot> kPrayerAlertSlots = <PrayerSlot>[
  PrayerSlot.fajr,
  PrayerSlot.dhuhr,
  PrayerSlot.asr,
  PrayerSlot.maghrib,
  PrayerSlot.isha,
];

/// The next prayer after [now]: today's, else [tomorrowFajr]. [times] is
/// today's day from `prayerDay`.
({PrayerSlot slot, DateTime at}) nextPrayer({
  required DateTime now,
  required Map<PrayerSlot, DateTime> times,
  required DateTime tomorrowFajr,
}) {
  for (final slot in kPrayerAlertSlots) {
    final at = times[slot]!;
    if (at.isAfter(now)) return (slot: slot, at: at);
  }
  return (slot: PrayerSlot.fajr, at: tomorrowFajr);
}

/// Where the year stands against Ramadan.
@immutable
class RamadanCountdown {
  /// Creates a countdown.
  const new({
    required this.start,
    required this.inProgress,
    required this.dayNumber,
    required this.remaining,
  });

  /// Midnight, in the account's zone, of the first day of the Ramadan this is
  /// about: the one running, else the next.
  final tz.TZDateTime start;

  /// Whether Ramadan is running now.
  final bool inProgress;

  /// Which day of Ramadan it is (1-based); 0 when it is not running.
  final int dayNumber;

  /// Time left until [start]; zero while it runs.
  final Duration remaining;

  /// Whole days left.
  int get days => remaining.inDays;

  /// Hours left over the whole days.
  int get hours => remaining.inHours % 24;
}

/// The countdown for [now] (a time in the account's zone), by the Umm al-Qura
/// dates the app ships; null once those dates run out.
RamadanCountdown? ramadanCountdown(tz.TZDateTime now) {
  final starts = kHijriOccasionDays[OccasionKind.ramadan]!;
  final today = DateTime.utc(now.year, now.month, now.day);
  tz.TZDateTime midnightOf(String iso) {
    final d = DateTime.parse('${iso}T00:00:00Z');
    return tz.TZDateTime(now.location, d.year, d.month, d.day);
  }

  if (isRamadan(now)) {
    final running = starts
        .where((s) => !DateTime.parse('${s}T00:00:00Z').isAfter(today))
        .last;
    final begin = DateTime.parse('${running}T00:00:00Z');
    return RamadanCountdown(
      start: midnightOf(running),
      inProgress: true,
      dayNumber: today.difference(begin).inDays + 1,
      remaining: Duration.zero,
    );
  }
  final next = starts
      .where((s) => DateTime.parse('${s}T00:00:00Z').isAfter(today))
      .firstOrNull;
  if (next == null) return null;
  final start = midnightOf(next);
  return RamadanCountdown(
    start: start,
    inProgress: false,
    dayNumber: 0,
    remaining: start.difference(now),
  );
}

/// One reminder to schedule.
@immutable
class PrayerRing {
  /// Creates a ring.
  const new({required this.key, required this.slot, required this.at});

  /// The stable id key, `prayer|salah|<slot>|<day>`.
  final String key;

  /// The prayer.
  final PrayerSlot slot;

  /// When it rings.
  final DateTime at;

  /// The key for [slot] on day [i] from today.
  static String keyOf(PrayerSlot slot, int i) => 'prayer|salah|${slot.name}|$i';
}

/// A reminder for each chosen prayer in the next [days] days that is still
/// ahead of [now]. [timesOf] gives day `i` from today. On a fasting day the
/// Maghrib reminder is left to the iftar one when that is on, so it does not
/// ring twice.
List<PrayerRing> prayerRings({
  required PrayerSettings settings,
  required tz.TZDateTime now,
  required Map<PrayerSlot, DateTime> Function(int i) timesOf,
  int days = 7,
}) {
  if (settings.prayerAlerts.isEmpty) return const <PrayerRing>[];
  final rings = <PrayerRing>[];
  for (var i = 0; i < days; i++) {
    final day = DateTime(now.year, now.month, now.day + i);
    final times = timesOf(i);
    for (final slot in kPrayerAlertSlots) {
      if (!settings.prayerAlerts.contains(slot)) continue;
      if (slot == PrayerSlot.maghrib &&
          settings.iftarAlert &&
          settings.fastingOn(day)) {
        continue;
      }
      final at = times[slot]!;
      if (at.isAfter(now)) {
        rings.add(
          PrayerRing(key: PrayerRing.keyOf(slot, i), slot: slot, at: at),
        );
      }
    }
  }
  return rings;
}
