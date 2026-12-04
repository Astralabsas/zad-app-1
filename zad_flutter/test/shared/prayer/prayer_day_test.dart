// Item 48: the day's times. These check our own rules (method by market,
// corrections, Ramadan); the minutes themselves still need comparing with
// each country's official timetable.
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/prayer/domain/prayer_day.dart';

void main() {
  final cairo = kMarketCapitals['EG']!;
  final riyadh = kMarketCapitals['SA']!;

  test('six times, in order, on the asked day', () {
    for (final entry in kMarketCapitals.entries) {
      final t = prayerDay(
        day: DateTime(2027, 1, 8),
        at: entry.value,
        country: entry.key,
      ).values.toList();
      expect(t, hasLength(6), reason: entry.key);
      for (var i = 1; i < t.length; i++) {
        expect(t[i].isAfter(t[i - 1]), isTrue, reason: '${entry.key} $i');
      }
      expect(t[2].day, 8);
    }
  });

  test('a correction moves only its own time', () {
    final day = DateTime(2027, 1, 8);
    final base = prayerDay(day: day, at: cairo, country: 'EG');
    final moved = prayerDay(
      day: day,
      at: cairo,
      country: 'EG',
      settings: const PrayerSettings(
        offsets: <PrayerSlot, int>{PrayerSlot.maghrib: 3},
      ),
    );
    expect(
      moved[PrayerSlot.maghrib]!.difference(base[PrayerSlot.maghrib]!),
      const Duration(minutes: 3),
    );
    expect(moved[PrayerSlot.fajr], base[PrayerSlot.fajr]);
  });

  test('Ramadan runs from its first day up to the Eid', () {
    expect(isRamadan(DateTime(2027, 2, 7)), isFalse);
    expect(isRamadan(DateTime(2027, 2, 8)), isTrue);
    expect(isRamadan(DateTime(2027, 3, 8)), isTrue);
    expect(isRamadan(DateTime(2027, 3, 9)), isFalse);
    expect(isRamadan(DateTime(2030, 12, 31)), isTrue);
  });

  test('Isha in Saudi is 90 minutes after Maghrib, 120 in Ramadan', () {
    Duration gap(DateTime d) {
      final t = prayerDay(day: d, at: riyadh, country: 'SA');
      return t[PrayerSlot.isha]!.difference(t[PrayerSlot.maghrib]!);
    }

    expect(gap(DateTime(2027, 1, 8)).inMinutes, closeTo(90, 1));
    expect(gap(DateTime(2027, 2, 20)).inMinutes, closeTo(120, 1));
  });

  test('settings survive the device store and clamp wild values', () {
    const s = PrayerSettings(
      offsets: <PrayerSlot, int>{PrayerSlot.fajr: -2},
      hanafiAsr: true,
      suhoorAlert: true,
    );
    expect(PrayerSettings.fromJson(s.toJson()).toJson(), s.toJson());
    final wild = PrayerSettings.fromJson(const <String, dynamic>{
      'offsets': <String, int>{'fajr': 999},
    });
    expect(wild.offsets[PrayerSlot.fajr], PrayerSettings.maxOffset);
  });

  // The official figures for 2026-12-05, in each capital's local time.
  // AE Dhuhr is left out (see _marketMinutes).
  test('capital times match the official figures', () {
    const official = <String, (int, int, List<String?>)>{
      'SA': (3, 0, ['05:03', '06:24', '11:44', '14:44', '17:04', '18:34']),
      'AE': (4, 0, ['05:27', '06:46', null, '15:16', '17:37', '18:56']),
      'KW': (3, 0, ['05:02', '06:26', '11:39', '14:34', '16:51', '18:12']),
      'QA': (3, 0, ['04:48', '06:06', '11:25', '14:27', '16:44', '18:14']),
      'EG': (2, 1, ['05:04', '06:35', '11:46', '14:36', '16:55', '18:16']),
    };
    for (final MapEntry(key: country, value: (zone, slack, expected))
        in official.entries) {
      final times = prayerDay(
        day: DateTime(2026, 12, 5),
        at: kMarketCapitals[country]!,
        country: country,
      ).values.toList();
      for (var i = 0; i < expected.length; i++) {
        final text = expected[i];
        if (text == null) continue;
        final local = times[i].add(Duration(hours: zone));
        final parts = text.split(':').map(int.parse).toList();
        final off = local.hour * 60 + local.minute - (parts[0] * 60 + parts[1]);
        expect(off.abs(), lessThanOrEqualTo(slack), reason: '$country $i');
      }
    }
  });
}
