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
}
