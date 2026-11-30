import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/companion/application/game_stats_controller.dart';
import 'package:zad/shared/companion/domain/quest_game.dart';
import 'package:zad/shared/companion/domain/zad_game.dart';
import 'package:zad/shared/companion/presentation/pet_quest_game.dart';

import 'games_kit.dart';

const ValueKey<String> _card = ValueKey<String>('game-end-card');

/// Frames until the run ends (no input: Zado walks into the first gap).
Future<void> playOut(WidgetTester tester) async {
  for (var i = 0; i < 4000 && find.byKey(_card).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  testWidgets('the game shows the hint, the HUD, three hearts and no ad', (
    tester,
  ) async {
    final world = GamesWorld();
    final c = await world.containerIn(tester);
    await pumpGame(tester, c, const PetQuestGame(name: 'زادو'));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey<String>('quest-hint')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quest-score')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quest-lives')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quest-left')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quest-right')), findsOneWidget);
    expect(world.ads.watched, 0);
    expect(find.byKey(_card), findsNothing);
  });

  testWidgets('a touch starts the run; losing all lives shows the end card', (
    tester,
  ) async {
    final world = GamesWorld();
    final c = await world.containerIn(tester);
    final game = QuestGame(daySeed: 1);
    await pumpGame(tester, c, PetQuestGame(name: 'زادو', game: game));
    await tester.tap(find.byKey(const ValueKey<String>('quest-field')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const ValueKey<String>('quest-hint')), findsNothing);
    await playOut(tester);
    expect(game.over, isTrue);
    expect(game.lives, 0);
    expect(find.byKey(_card), findsOneWidget);
    expect(tester.takeException(), isNull);
    // The stats record the round under the quest's own id.
    expect(c.read(gameStatsProvider(ZadGame.zadoQuest.id)).best, game.score);
  });

  testWidgets('the end card offers «كمّل» once, behind a tap on the ad', (
    tester,
  ) async {
    final world = GamesWorld();
    final c = await world.containerIn(tester);
    final game = QuestGame(daySeed: 1);
    await pumpGame(
      tester,
      c,
      PetQuestGame(name: 'زادو', game: game, startedForTest: true),
    );
    await playOut(tester);
    expect(world.ads.watched, 0, reason: 'no ad shows by itself');
    expect(c.read(adsAllowedProvider), isTrue);
    await tester.tap(find.byKey(const ValueKey<String>('game-continue')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(world.ads.watched, 1);
    expect(game.over, isFalse);
    expect(game.lives, 1);
    expect(find.byKey(_card), findsNothing);
  });

  testWidgets('kids mode: no ad buttons on the end card', (tester) async {
    final world = GamesWorld(kids: true);
    final c = await world.containerIn(tester);
    await pumpGame(
      tester,
      c,
      PetQuestGame(
        name: 'زادو',
        game: QuestGame(daySeed: 1),
        startedForTest: true,
      ),
    );
    await playOut(tester);
    expect(find.byKey(_card), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('game-continue')), findsNothing);
    expect(find.byKey(const ValueKey<String>('game-double')), findsNothing);
    expect(world.ads.watched, 0);
  });

  testWidgets('a round is reported to the server under the key it knows', (
    tester,
  ) async {
    final world = GamesWorld(kids: true);
    final c = await world.containerIn(tester);
    await pumpGame(
      tester,
      c,
      PetQuestGame(
        name: 'زادو',
        game: QuestGame(daySeed: 1)..score = 400,
        startedForTest: true,
      ),
    );
    await playOut(tester);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(world.client.calls, isNotEmpty);
    expect(world.client.calls.first['p_game'], 'zado_run');
    expect(world.client.calls.first['p_score'], greaterThanOrEqualTo(400));
  });

  testWidgets('reduced motion: runs without particles or errors', (
    tester,
  ) async {
    final world = GamesWorld();
    final c = await world.containerIn(tester);
    await pumpGame(
      tester,
      c,
      PetQuestGame(
        name: 'زادو',
        game: QuestGame(daySeed: 2),
        startedForTest: true,
      ),
    );
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.takeException(), isNull);
  });
}
