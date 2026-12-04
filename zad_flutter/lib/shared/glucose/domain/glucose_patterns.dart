/// بند ٥٠: what the last month shows — counts and averages only. Pure Dart.
///
/// An observation, never a cause or a diagnosis, and nothing at all under a
/// minimum number of readings. No default limits: high and low are only ever
/// the patient's own.
library;

import 'package:zad/shared/glucose/domain/glucose.dart';

/// The window the patterns and the report look at.
const int kPatternDays = 30;

/// Fewer readings than this in the window and nothing is said.
const int kMinPatternReadings = 14;

/// A part of the day is only described with this many readings in it.
const int kMinSlotReadings = 5;

/// How many out-of-limit readings make something repeated.
const int kMinRepeats = 3;

/// Parts of the day, by the hour of the reading.
enum DaySlot {
  /// 00:00–04:59.
  night,

  /// 05:00–10:59.
  morning,

  /// 11:00–16:59.
  midday,

  /// 17:00–23:59.
  evening;

  /// The slot of a local hour.
  static DaySlot of(int hour) => hour < 5
      ? night
      : hour < 11
      ? morning
      : hour < 17
      ? midday
      : evening;
}

/// One part of the day, in the patient's unit.
class SlotStat {
  /// Creates it.
  const new({
    required this.slot,
    required this.count,
    required this.average,
    required this.high,
    required this.low,
  });

  /// Which part.
  final DaySlot slot;

  /// Readings in it.
  final int count;

  /// Their average.
  final double average;

  /// At or over the patient's high limit.
  final int high;

  /// At or under the patient's low limit.
  final int low;
}

/// Out-of-limit readings against the usual sleep window.
class SleepStat {
  /// Creates it.
  const new({required this.outInSleep, required this.outAll});

  /// Out-of-limit readings taken inside the window.
  final int outInSleep;

  /// All out-of-limit readings.
  final int outAll;
}

/// The month's picture.
class GlucosePatterns {
  /// Creates it.
  const new({required this.count, this.slots = const <SlotStat>[], this.sleep});

  /// Readings in the window.
  final int count;

  /// Parts of the day with enough readings.
  final List<SlotStat> slots;

  /// Only when opted in and there is enough to compare.
  final SleepStat? sleep;

  /// Whether anything may be said.
  bool get enough => count >= kMinPatternReadings;
}

/// The readings of the last [kPatternDays] days, newest first.
List<GlucoseReading> monthReadings(GlucoseData data, DateTime now) {
  final since = now.subtract(const Duration(days: kPatternDays));
  return data.readings
      .where((r) => r.at.isAfter(since) && !r.at.isAfter(now))
      .toList()
    ..sort((a, b) => b.at.compareTo(a.at));
}

/// The doses of the same window, newest first.
List<InsulinDose> monthDoses(GlucoseData data, DateTime now) {
  final since = now.subtract(const Duration(days: kPatternDays));
  return data.doses
      .where((d) => d.at.isAfter(since) && !d.at.isAfter(now))
      .toList()
    ..sort((a, b) => b.at.compareTo(a.at));
}

bool _inWindow(int minute, int bed, int wake) => bed <= wake
    ? minute >= bed && minute < wake
    : minute >= bed || minute < wake;

/// The month's patterns.
GlucosePatterns patternsOf(GlucoseData data, DateTime now) {
  final readings = monthReadings(data, now);
  final unit = data.settings.unit;
  if (unit == null || readings.length < kMinPatternReadings) {
    return GlucosePatterns(count: unit == null ? 0 : readings.length);
  }
  GlucoseDanger? side(GlucoseReading r) =>
      dangerOf(r.value, r.unit, data.settings);

  final slots = <SlotStat>[];
  for (final slot in DaySlot.values) {
    final inSlot = readings
        .where((r) => DaySlot.of(r.at.toLocal().hour) == slot)
        .toList();
    if (inSlot.length < kMinSlotReadings) continue;
    final sum = inSlot.fold<double>(
      0,
      (a, r) => a + convertGlucose(r.value, r.unit, unit),
    );
    slots.add(
      SlotStat(
        slot: slot,
        count: inSlot.length,
        average: sum / inSlot.length,
        high: inSlot.where((r) => side(r) == GlucoseDanger.high).length,
        low: inSlot.where((r) => side(r) == GlucoseDanger.low).length,
      ),
    );
  }

  SleepStat? sleep;
  final bed = data.sleepBed;
  final wake = data.sleepWake;
  if (data.settings.sleepInPatterns && bed != null && wake != null) {
    bool asleep(GlucoseReading r) {
      final t = r.at.toLocal();
      return _inWindow(t.hour * 60 + t.minute, bed, wake);
    }

    final out = readings.where((r) => side(r) != null).toList();
    if (out.length >= kMinRepeats &&
        readings.where(asleep).length >= kMinSlotReadings) {
      sleep = SleepStat(
        outInSleep: out.where(asleep).length,
        outAll: out.length,
      );
    }
  }
  return GlucosePatterns(count: readings.length, slots: slots, sleep: sleep);
}

/// What is logged for one insulin of the prescription. A dose not logged is
/// not a dose not taken, so nothing here says «missed».
class DoseRegularity {
  /// Creates it.
  const new({
    required this.name,
    required this.perDay,
    required this.doses,
    required this.days,
  });

  /// As on the prescription.
  final String name;

  /// Times a day the prescription lists; 0 when none were entered.
  final int perDay;

  /// Doses logged in the window.
  final int doses;

  /// Days with at least one logged dose.
  final int days;
}

/// One line per insulin of the prescription.
List<DoseRegularity> regularityOf(GlucoseData data, DateTime now) {
  final doses = monthDoses(data, now);
  return <DoseRegularity>[
    for (final r in data.regimens)
      () {
        final own = doses.where((d) => d.regimenId == r.id).toList();
        return DoseRegularity(
          name: r.name,
          perDay: r.times.length,
          doses: own.length,
          days: own.map((d) => dayOnly(d.at.toLocal())).toSet().length,
        );
      }(),
  ];
}

/// What a care reminder is about.
enum CareKind {
  /// The periodic HbA1c test.
  hba1c,

  /// The appointment with the doctor.
  checkup,
}

/// One reminder on the phone.
class CareReminder {
  /// Creates it.
  const new({required this.kind, required this.due, required this.at});

  /// What for.
  final CareKind kind;

  /// The day it is about.
  final DateTime due;

  /// When it rings.
  final DateTime at;
}

/// The last HbA1c plus the patient's interval; null until a test is entered.
DateTime? hba1cDueOn(GlucoseSettings s) {
  final last = s.lastHba1c;
  if (last == null) return null;
  final month = last.month + s.hba1cEveryMonths;
  final end = DateTime(last.year, month + 1, 0).day;
  return DateTime(last.year, month, last.day < end ? last.day : end);
}

/// The reminders still ahead: a week before and on the day for HbA1c, the day
/// before and on the day for the appointment. None while tracking is off, and
/// none for a date that was never entered.
List<CareReminder> careReminders(GlucoseSettings s, DateTime now) {
  if (!s.enabled) return const <CareReminder>[];
  final out = <CareReminder>[];
  void add(CareKind kind, DateTime? due, int before) {
    if (due == null) return;
    for (final days in <int>[before, 0]) {
      final at = DateTime(due.year, due.month, due.day - days, 10);
      if (at.isAfter(now)) {
        out.add(CareReminder(kind: kind, due: due, at: at));
      }
    }
  }

  add(CareKind.hba1c, hba1cDueOn(s), 7);
  add(CareKind.checkup, s.nextCheckup, 1);
  return out;
}
