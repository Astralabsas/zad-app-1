// Item 48: the pantry at suhoor, water through the night, the sleep plan and
// the dose check.
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/prayer/data/suhoor_repository.dart';
import 'package:zad/shared/prayer/domain/fasting.dart';
import 'package:zad/shared/prayer/domain/prayer_day.dart';

void main() {
  test('the pantry is split by whole words', () {
    final found = suhoorPantry(<String>[
      'زيتون أسود', 'زيت زيتون', 'القهوة التركي', 'لبن', 'خيار', //
      'شامبو بالخيار', 'صلصة طماطم', 'Turşu', 'Yoğurt', 'رز',
    ]);
    expect(found.easy, <String>['زيتون أسود', 'القهوة التركي', 'Turşu']);
    expect(found.good, <String>['لبن', 'خيار', 'Yoğurt']);
  });

  test('water is spread inside the night', () {
    final maghrib = DateTime.utc(2027, 2, 10, 18);
    final fajr = DateTime.utc(2027, 2, 11, 4);
    expect(waterTimes(maghrib, fajr).map((t) => t.hour), <int>[20, 22, 0, 2]);
  });

  test('sleep plan: two stretches and a capped nap', () {
    final plan = sleepPlan(
      bed: 23 * 60,
      wake: 7 * 60,
      suhoor: 3 * 60 + 45,
      fajr: 4 * 60 + 30,
      busy: 7 * 60,
    );
    expect(plan.first, (from: 23 * 60, to: 3 * 60 + 45));
    expect(plan.second, (from: 4 * 60 + 50, to: 6 * 60));
    expect(plan.nap, 90);
  });

  test('a late sleeper is awake until suhoor', () {
    final plan = sleepPlan(
      bed: 3 * 60,
      wake: 11 * 60,
      suhoor: 2 * 60 + 30,
      fajr: 4 * 60,
    );
    expect(plan.first, isNull);
  });

  test('only a daytime dose counts', () {
    expect(doseWhileFasting(14 * 60, fajr: 270, maghrib: 18 * 60), isTrue);
    expect(doseWhileFasting(22 * 60, fajr: 270, maghrib: 18 * 60), isFalse);
  });

  test('the switch makes any day a fasting day', () {
    final day = DateTime(2027, 7, 15);
    expect(const PrayerSettings().fastingOn(day), isFalse);
    expect(
      PrayerSettings.fromJson(
        const PrayerSettings(fasting: true, waterAlert: true).toJson(),
      ).fastingOn(day),
      isTrue,
    );
  });

  test('suhoor rings at the household time only when it is before Fajr', () {
    tzdata.initializeTimeZones();
    final fajr = tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2027, 2, 10, 5);
    expect(suhoorRing(fajr, 4 * 60).hour, 4);
    expect(suhoorRing(fajr, 6 * 60), fajr.subtract(PrayerSettings.suhoorLead));
    expect(suhoorRing(fajr, null), fajr.subtract(PrayerSettings.suhoorLead));
  });

  test('the fit answer carries names only', () {
    final fit = suhoorFitFrom(<String, dynamic>{
      'ok': true,
      'suggested': '04:00',
      'unknown': 1,
      'options': <Object>[
        <String, Object>{
          'time': '03:00',
          'not_suited': <String>['Badr'],
        },
      ],
    })!;
    expect(fit.suggested, 240);
    expect(fit.notSuited[180], <String>['Badr']);
    expect(suhoorFitFrom(<String, dynamic>{'ok': false}), isNull);
    expect(clockText(245), '04:05');
  });
}
