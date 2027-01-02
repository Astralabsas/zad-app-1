/// A `zad_view_analysis` answer for made-up expenses, counted the way the
/// server counts them, for journeys that seed the phone's cache.
library;

import 'package:zad/features/intelligence/domain/analysis_view.dart';

/// Thirty days ending at [today]; [expenses] are (days ago, title, amount).
AnalysisView analysisAnswer(
  DateTime today,
  List<(int, String, double)> expenses,
) {
  String day(int ago) => DateTime.utc(
    today.year,
    today.month,
    today.day - ago,
  ).toIso8601String().substring(0, 10);
  final total = expenses.fold<double>(0, (sum, e) => sum + e.$3);
  // The dearest day, as the server names it.
  final days = <int, double>{};
  for (final (ago, _, amount) in expenses) {
    days[ago] = (days[ago] ?? 0) + amount;
  }
  final top = days.entries.isEmpty
      ? null
      : days.entries.reduce((a, b) => b.value > a.value ? b : a);
  return AnalysisView.tryParse(<String, Object?>{
    'ok': true,
    'period': <String, Object?>{
      'days': 30,
      'step': 1,
      'from': day(29),
      'to': day(0),
      'known_days': 4,
    },
    'points': <Object?>[
      for (var ago = 29; ago >= 0; ago--)
        <String, Object?>{
          'd': day(ago),
          'to': day(ago),
          'spent': expenses
              .where((e) => e.$1 == ago)
              .fold<double>(0, (sum, e) => sum + e.$3),
          'n': expenses.where((e) => e.$1 == ago).length,
          'top': <Object?>[
            for (final e in expenses)
              if (e.$1 == ago) <String, Object?>{'t': e.$2, 'a': e.$3},
          ],
          'items': 0,
          'trips': 0,
          'due': 0,
          'taken': 0,
          'visits': <Object?>[],
          'tasks': 0,
          'zad': 0,
          'zad_said': null,
        },
    ],
    'totals': <String, Object?>{
      'spent': total,
      'txns': expenses.length,
      'avg_day': total / 4,
      'top_day': top == null
          ? null
          : <String, Object?>{'d': day(top.key), 'spent': top.value},
      'items': 0,
      'trips': 0,
      'due': 0,
      'taken': 0,
      'visits': 0,
      'tasks': 0,
      'zad': 0,
      'zad_days': 0,
      'prev': null,
    },
    'categories': <Object?>[
      <String, Object?>{
        'name': 'أخرى',
        'amount': total,
        'prev': null,
        'share_pct': 100,
        'places': <Object?>[],
      },
    ],
    'heat': <String, Object?>{'from': day(55), 'cells': <Object?>[]},
    'findings': <Object?>[],
    'locked': <Object?>[
      <String, Object?>{'id': 'expenses', 'have': expenses.length, 'need': 8},
    ],
  })!;
}
