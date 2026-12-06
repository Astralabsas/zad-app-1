// Item 48 all year: the countdown to Ramadan, the next prayer, and the
// reminders chosen per prayer.
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/shared/prayer/domain/prayer_day.dart';
import 'package:zad/shared/prayer/domain/prayer_schedule.dart';

void main() {
  tz_data.initializeTimeZones();
  final cairo = tz.getLocation('Africa/Cairo');
  final point = kMarketCapitals['EG']!;

  test('before Ramadan: days and hours to its first midnight', () {
    // Ramadan 2027 starts 2027-02-08.
    final c = ramadanCountdown(tz.TZDateTime(cairo, 2027, 2, 5, 18))!;
    expect(c.inProgress, isFalse);
    expect(c.days, 2);
    expect(c.hours, 6);
    expect(c.start, tz.TZDateTime(cairo, 2027, 2, 8));
  });

  test('while Ramadan runs: the day number, no countdown', () {
    final first = ramadanCountdown(tz.TZDateTime(cairo, 2027, 2, 8, 10))!;
    expect((first.inProgress, first.dayNumber), (true, 1));
    final last = ramadanCountdown(tz.TZDateTime(cairo, 2027, 3, 8, 23))!;
    expect((last.inProgress, last.dayNumber), (true, 29));
    expect(last.remaining, Duration.zero);
  });

  test('the day after Ramadan ends counts to the next one', () {
    // Eid 2027-03-09; the next Ramadan is 2028-01-28.
    final c = ramadanCountdown(tz.TZDateTime(cairo, 2027, 3, 9, 8))!;
    expect(c.inProgress, isFalse);
    expect(c.start, tz.TZDateTime(cairo, 2028, 1, 28));
    expect(c.days, greaterThan(300));
  });

  test('across the year end', () {
    final c = ramadanCountdown(tz.TZDateTime(cairo, 2029, 12, 31, 12))!;
    expect(c.start, tz.TZDateTime(cairo, 2030, 1, 5));
    expect((c.days, c.hours), (4, 12));
    // Two Ramadans in 2030: after the first, the second is next.
    final d = ramadanCountdown(tz.TZDateTime(cairo, 2030, 6))!;
    expect(d.start, tz.TZDateTime(cairo, 2030, 12, 26));
  });

  test('no date left in the table, no countdown', () {
    expect(ramadanCountdown(tz.TZDateTime(cairo, 2032)), isNull);
  });

  Map<PrayerSlot, DateTime> timesOf(int i, {PrayerSettings? s}) => prayerDay(
    day: DateTime(2026, 12, 6 + i),
    at: point,
    country: 'EG',
    settings: s ?? const PrayerSettings(),
  );

  test("next prayer: the one ahead, else tomorrow's Fajr", () {
    final times = timesOf(0);
    final noon = times[PrayerSlot.dhuhr]!.subtract(const Duration(hours: 1));
    expect(
      nextPrayer(
        now: noon,
        times: times,
        tomorrowFajr: timesOf(1)[PrayerSlot.fajr]!,
      ).slot,
      PrayerSlot.dhuhr,
    );
    // Between Fajr and Dhuhr the sunrise row is not a prayer.
    final dawn = times[PrayerSlot.fajr]!.add(const Duration(minutes: 1));
    expect(
      nextPrayer(
        now: dawn,
        times: times,
        tomorrowFajr: timesOf(1)[PrayerSlot.fajr]!,
      ).slot,
      PrayerSlot.dhuhr,
    );
    final late = times[PrayerSlot.isha]!.add(const Duration(minutes: 1));
    final n = nextPrayer(
      now: late,
      times: times,
      tomorrowFajr: timesOf(1)[PrayerSlot.fajr]!,
    );
    expect((n.slot, n.at), (PrayerSlot.fajr, timesOf(1)[PrayerSlot.fajr]));
  });

  test('settings keep the chosen prayers, never sunrise', () {
    final s = PrayerSettings.fromJson(const <String, dynamic>{
      'prayer_alerts': <String>['fajr', 'sunrise', 'isha', 'nope'],
    });
    expect(s.prayerAlerts, <PrayerSlot>{PrayerSlot.fajr, PrayerSlot.isha});
    expect(PrayerSettings.fromJson(s.toJson()).prayerAlerts, s.prayerAlerts);
    expect(
      PrayerSettings.fromJson(const <String, dynamic>{}).prayerAlerts,
      isEmpty,
    );
  });

  test('no choice, no rings; a choice rings once a day for a week', () {
    final now = tz.TZDateTime(cairo, 2026, 12, 6, 4);
    expect(
      prayerRings(settings: const PrayerSettings(), now: now, timesOf: timesOf),
      isEmpty,
    );
    const s = PrayerSettings(
      prayerAlerts: <PrayerSlot>{PrayerSlot.fajr, PrayerSlot.asr},
    );
    final rings = prayerRings(settings: s, now: now, timesOf: timesOf);
    expect(rings, hasLength(14));
    expect(rings.map((r) => r.key).toSet(), hasLength(14));
    expect(rings.first.key, 'prayer|salah|fajr|0');
    expect(rings.every((r) => r.at.isAfter(now)), isTrue);
  });

  test('prayers already gone today are left out', () {
    final times = timesOf(0);
    final now = tz.TZDateTime.from(
      times[PrayerSlot.dhuhr]!.add(const Duration(minutes: 1)),
      cairo,
    );
    const s = PrayerSettings(
      prayerAlerts: <PrayerSlot>{PrayerSlot.fajr, PrayerSlot.isha},
    );
    final keys = prayerRings(
      settings: s,
      now: now,
      timesOf: timesOf,
    ).map((r) => r.key).toList();
    expect(keys, isNot(contains('prayer|salah|fajr|0')));
    expect(keys, contains('prayer|salah|isha|0'));
    expect(keys, contains('prayer|salah|fajr|1'));
  });

  test('on a fast with the iftar alert, Maghrib does not ring twice', () {
    final now = tz.TZDateTime(cairo, 2026, 12, 6, 4);
    const both = PrayerSettings(
      prayerAlerts: <PrayerSlot>{PrayerSlot.maghrib},
      iftarAlert: true,
      fasting: true,
    );
    expect(prayerRings(settings: both, now: now, timesOf: timesOf), isEmpty);
    final notFasting = both.copyWith(fasting: false);
    expect(
      prayerRings(settings: notFasting, now: now, timesOf: timesOf),
      hasLength(7),
    );
  });
}
