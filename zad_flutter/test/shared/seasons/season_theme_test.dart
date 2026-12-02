import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/seasons/season_theme.dart';

void main() {
  const all = SeasonPrefs();

  group('activeSeason', () {
    test('Dec 24 is outside the window', () {
      expect(activeSeason(DateTime(2026, 12, 24), all), isNull);
    });

    test('Dec 25 is christmas', () {
      expect(activeSeason(DateTime(2026, 12, 25), all), ZadSeason.christmas);
    });

    test('Dec 30 is christmas', () {
      expect(activeSeason(DateTime(2026, 12, 30), all), ZadSeason.christmas);
    });

    test('Dec 31 is newYear', () {
      expect(activeSeason(DateTime(2026, 12, 31), all), ZadSeason.newYear);
    });

    test('Jan 7 is newYear', () {
      expect(activeSeason(DateTime(2027, 1, 7), all), ZadSeason.newYear);
    });

    test('Jan 8 is outside the window', () {
      expect(activeSeason(DateTime(2027, 1, 8), all), isNull);
    });

    test('toggle off returns null even inside the window', () {
      const off = SeasonPrefs(enabled: false);
      expect(activeSeason(DateTime(2026, 12, 25), off), isNull);
      expect(activeSeason(DateTime(2027), off), isNull);
    });

    test('only newYear chosen: Dec 26 (christmas) returns null', () {
      const onlyNewYear = SeasonPrefs(chosen: {ZadSeason.newYear});
      expect(activeSeason(DateTime(2026, 12, 26), onlyNewYear), isNull);
      expect(activeSeason(DateTime(2026, 12, 31), onlyNewYear),
          ZadSeason.newYear);
    });

    test('year boundary 2026 to 2027 is continuous', () {
      expect(activeSeason(DateTime(2026, 12, 31), all), ZadSeason.newYear);
      expect(activeSeason(DateTime(2027), all), ZadSeason.newYear);
      expect(activeSeason(DateTime(2027, 1, 7), all), ZadSeason.newYear);
    });
  });
}
