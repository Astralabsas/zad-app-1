import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/shared/seasons/season_accent.dart';

double _contrast(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  return (l1 > l2 ? l1 + 0.05 : l2 + 0.05) / (l1 > l2 ? l2 + 0.05 : l1 + 0.05);
}

void main() {
  test('a normal week rotates, and the same week is stable', () {
    final ids = <String>{
      for (var w = 0; w < 4; w++)
        seasonAccent(DateTime(2026, 6, 1 + 7 * w), country: 'SA').id,
    };
    expect(ids.length, 4);
    expect(
      seasonAccent(DateTime(2026, 6, 2)).id,
      seasonAccent(DateTime(2026, 6, 5)).id,
    );
  });

  test('Ramadan, Eids and Saudi National Day override the week', () {
    expect(seasonAccent(DateTime(2027, 2, 10), country: 'SA').id, 'ramadan');
    expect(seasonAccent(DateTime(2027, 3, 10), country: 'AE').id, 'eidFitr');
    expect(seasonAccent(DateTime(2027, 5, 17), country: 'KW').id, 'eidAdha');
    expect(seasonAccent(DateTime(2026, 9, 23), country: 'SA').id, 'saudi');
    expect(
      seasonAccent(DateTime(2026, 9, 23), country: 'EG').id,
      isNot('saudi'),
    );
  });

  test('white text stays readable on every accent, light and dark', () {
    final days = <DateTime>[
      for (var w = 0; w < 4; w++) DateTime(2026, 6, 1 + 7 * w),
      DateTime(2027, 2, 10),
      DateTime(2027, 3, 10),
      DateTime(2027, 5, 17),
      DateTime(2026, 9, 23),
    ];
    for (final d in days) {
      final a = seasonAccent(d, country: 'SA').accent;
      expect(_contrast(const Color(0xFFFFFFFF), a), greaterThanOrEqualTo(4.5));
      final dark = Color.lerp(a, const Color(0xFFFFFFFF), 0.5)!;
      expect(
        _contrast(ZadTheme.darkScheme.surface, dark),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets('the app theme builds with the accent', (tester) async {
    final a = seasonAccent(DateTime(2027, 2, 10), country: 'SA');
    late ThemeData theme;
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(accent: a.accent, tint: a.tint),
        home: Builder(
          builder: (c) {
            theme = Theme.of(c);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(theme.colorScheme.primary, a.accent);
    expect(
      theme.scaffoldBackgroundColor,
      isNot(ZadTheme.light().scaffoldBackgroundColor),
    );
  });
}
