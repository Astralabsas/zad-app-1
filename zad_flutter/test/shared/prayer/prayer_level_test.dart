import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/prayer/domain/prayer_day.dart';

void main() {
  test('prayer level is light by default and round-trips', () {
    expect(const PrayerSettings().fullLevel, isFalse);
    expect(PrayerSettings.fromJson(const <String, dynamic>{}).fullLevel, isFalse);
    final full = const PrayerSettings().copyWith(fullLevel: true);
    expect(PrayerSettings.fromJson(full.toJson()).fullLevel, isTrue);
  });
}
