// Home's server ranking: cards in server order, each under its «ليه» line,
// each kind once, unknown kinds and a refused answer drawing nothing.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/home/presentation/today_page.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/worlds/domain/today_view.dart';

void main() {
  test('parses cards, tolerates ok:false and junk', () {
    expect(parseTodayView(<String, Object?>{'ok': false}), isEmpty);
    expect(parseTodayView(null), isEmpty);
    final cards = parseTodayView(<String, Object?>{
      'ok': true,
      'cards': <Object?>[
        <String, Object?>{'kind': 'expiring', 'why': 'a'},
        <String, Object?>{'kind': 'mystery', 'why': 'b'},
        <String, Object?>{'kind': 'expiring', 'why': 'dup'},
        <String, Object?>{'kind': 'affiliate', 'why': 'c'},
        'junk',
      ],
    });
    expect(rankedKinds(cards).map((c) => c.kind), <String>[
      'expiring',
      'affiliate',
    ]);
  });

  testWidgets('server order, why lines, nothing twice', (tester) async {
    final cards = rankedKinds(
      parseTodayView(<String, Object?>{
        'ok': true,
        'cards': <Object?>[
          <String, Object?>{'kind': 'expiring', 'why': 'milk ends tomorrow'},
          <String, Object?>{'kind': 'affiliate', 'why': 'out of rice'},
          <String, Object?>{'kind': 'expiring', 'why': 'dup'},
        ],
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          amazonStoreAvailableProvider.overrideWithValue(true),
          isChildRoleProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: TodayRanked(
              cards: cards,
              widgetFor: (c) => Text('w-${c.kind}'),
            ),
          ),
        ),
      ),
    );
    final order = <Finder>[
      find.text('milk ends tomorrow'),
      find.text('w-expiring'),
      find.text('out of rice'),
      find.text('w-affiliate'),
    ];
    for (final f in order) {
      expect(f, findsOneWidget);
    }
    final ys = order.map((f) => tester.getTopLeft(f).dy).toList();
    expect(ys, orderedEquals(<double>[...ys]..sort()));
    expect(find.text('dup'), findsNothing);
  });
}
