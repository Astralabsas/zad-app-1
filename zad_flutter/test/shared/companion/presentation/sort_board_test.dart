import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/companion/domain/sort_game.dart';
import 'package:zad/shared/companion/presentation/sort_board.dart';

void main() {
  Future<List<SortMove>> pumpArrows(WidgetTester tester) async {
    final moves = <SortMove>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(body: SortArrows(onMove: moves.add)),
      ),
    );
    return moves;
  }

  for (final (move, key) in <(SortMove, String)>[
    (SortMove.left, 'sort-left'),
    (SortMove.up, 'sort-up'),
    (SortMove.down, 'sort-down'),
    (SortMove.right, 'sort-right'),
  ]) {
    testWidgets('the ${move.name} arrow sends a ${move.name} move', (
      tester,
    ) async {
      final moves = await pumpArrows(tester);
      await tester.tap(find.byKey(ValueKey<String>(key)));
      await tester.pump();
      expect(moves, [move]);
    });
  }

  testWidgets('a fast swipe left on the board sends a left move', (
    tester,
  ) async {
    final moves = <SortMove>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: SortBoard(
            game: SortGame.daily('2027-01-02'),
            onMove: moves.add,
          ),
        ),
      ),
    );
    await tester.fling(
      find.byKey(const ValueKey<String>('sort-board')),
      const Offset(-300, 0),
      1000,
    );
    await tester.pump();
    expect(moves, [SortMove.left]);
  });
}
