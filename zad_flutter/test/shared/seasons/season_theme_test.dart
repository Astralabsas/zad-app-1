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

  group('country occasions', () {
    ZadSeason? on(int y, int m, int d, String? c) =>
        activeSeason(DateTime(y, m, d), all, country: c);

    test('confirmed national days, only in their country', () {
      expect(on(2027, 2, 22, 'SA'), ZadSeason.saudi);
      expect(on(2027, 3, 11, 'SA'), ZadSeason.saudi);
      expect(on(2027, 9, 23, 'sa'), ZadSeason.saudi);
      expect(on(2026, 12, 3, 'AE'), ZadSeason.emirates);
      expect(on(2027, 2, 26, 'KW'), ZadSeason.kuwait);
      expect(on(2026, 12, 18, 'QA'), ZadSeason.qatar);
      expect(on(2027, 9, 23, 'KW'), isNull);
      expect(on(2027, 9, 23, null), isNull);
    });

    test('Turkey: national every year, religious in 2027 only', () {
      expect(on(2028, 10, 29, 'TR'), ZadSeason.turkeyNational);
      expect(on(2027, 3, 9, 'TR'), ZadSeason.turkeyReligious);
      expect(on(2027, 5, 19, 'TR'), ZadSeason.turkeyReligious);
      expect(on(2028, 5, 19, 'TR'), ZadSeason.turkeyNational);
      expect(on(2027, 12, 24, 'TR'), ZadSeason.turkeyReligious);
      expect(on(2028, 3, 9, 'TR'), isNull);
    });

    test('unconfirmed countries and rows show nothing', () {
      for (final c in <String>['EG', 'BH', 'OM']) {
        expect(on(2027, 10, 6, c), isNull);
        expect(on(2027, 3, 9, c), isNull);
      }
      expect(on(2027, 3, 9, 'SA'), isNull); // Eid is provisional outside TR.
      expect(on(2027, 11, 3, 'AE'), isNull); // Flag Day unconfirmed.
    });

    test('the year-end look stays, and each switch is honoured', () {
      expect(on(2027, 1, 1, 'TR'), ZadSeason.newYear);
      expect(
        activeSeason(
          DateTime(2027, 9, 23),
          const SeasonPrefs(countryOccasions: false),
          country: 'SA',
        ),
        isNull,
      );
      expect(
        activeSeason(
          DateTime(2027, 9, 23),
          const SeasonPrefs(enabled: false),
          country: 'SA',
        ),
        isNull,
      );
    });
  });
}
