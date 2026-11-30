import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/companion/domain/quest_game.dart';

QuestGame fresh({int seed = 5, int level = 0}) =>
    QuestGame(daySeed: seed, startLevel: level);

/// Runs [seconds] of play in frame-sized steps.
void run(QuestGame g, double seconds, {void Function(double t)? each}) {
  var t = 0.0;
  while (t < seconds && !g.over) {
    g.step(1 / 60);
    t += 1 / 60;
    each?.call(t);
  }
}

void main() {
  group('level generator', () {
    test('the same (level, day) gives the same level', () {
      for (var l = 0; l < 6; l++) {
        expect(
          generateQuestLevel(l, 99).signature,
          generateQuestLevel(l, 99).signature,
        );
      }
      expect(
        generateQuestLevel(2, 1).signature,
        isNot(generateQuestLevel(2, 2).signature),
      );
      expect(questDaySeed('2026-11-15'), questDaySeed('2026-11-15'));
      expect(questDaySeed('2026-11-15'), isNot(questDaySeed('2026-11-16')));
    });

    test('every level is completable: gaps fit the jump, platforms land', () {
      for (var seed = 0; seed < 40; seed++) {
        for (var l = 0; l < 20; l++) {
          final lv = generateQuestLevel(l, seed * 131);
          expect(lv.isCompletable(), isTrue, reason: 'seed $seed level $l');
          expect(lv.platforms.length, lv.tuning.platformCount);
          for (var i = 1; i < lv.platforms.length; i++) {
            final a = lv.platforms[i - 1];
            final b = lv.platforms[i];
            expect(b.x, greaterThan(a.right));
            expect(b.top, inInclusiveRange(QuestGame.minTop, QuestGame.maxTop));
          }
        }
      }
    });

    test('a bot that jumps at every edge clears every gap, levels 0 to 14', () {
      for (var l = 0; l < 15; l++) {
        for (var seed = 0; seed < 12; seed++) {
          final g = fresh(seed: seed, level: l);
          g.level.enemies.clear();
          g.level.spikes.clear();
          var t = 0.0;
          while (t < 120 && g.levelsCleared == 0 && !g.over) {
            final lv = g.level;
            final p = lv.platforms.lastWhere(
              (p) => p.x <= g.x,
              orElse: () => lv.platforms.first,
            );
            if (g.grounded && g.x + g.speedNow * 0.06 + 6 > p.right) {
              g.pressJump();
            }
            g.jumpHeld = !g.grounded || g.jumpHeld;
            g.step(1 / 60);
            if (g.grounded) g.releaseJump();
            t += 1 / 60;
          }
          expect(g.levelsCleared, 1, reason: 'seed $seed level $l');
          expect(g.lives, 3, reason: 'seed $seed level $l');
        }
      }
    });

    test('the reach check is not vacuous: a huge gap fails it', () {
      final lv = generateQuestLevel(0, 3);
      final bad = QuestLevel(
        index: 0,
        platforms: <QuestPlatform>[
          const QuestPlatform(x: 0, w: 100, top: 60),
          const QuestPlatform(x: 400, w: 100, top: 60),
        ],
        spikes: const <QuestSpike>[],
        enemies: <QuestEnemy>[],
        coins: <QuestCoin>[],
        flagX: 450,
        tuning: lv.tuning,
      );
      expect(bad.isCompletable(), isFalse);
      expect(QuestGame.maxGap(500), 0); // above the apex
    });

    test('hazards sit only on wide platforms, never on the flag one', () {
      for (var seed = 0; seed < 30; seed++) {
        final lv = generateQuestLevel(4, seed);
        for (final e in lv.enemies) {
          expect(lv.platforms[e.platform].w, greaterThanOrEqualTo(100));
          expect(e.platform, lessThan(lv.platforms.length - 1));
        }
        for (final s in lv.spikes) {
          final p = lv.platforms.firstWhere(
            (p) => s.x >= p.x && s.x + QuestSpike.width <= p.right,
          );
          expect(p.w, greaterThanOrEqualTo(100));
          expect(p, isNot(lv.platforms.last));
        }
      }
    });

    test('difficulty ramps one way', () {
      for (var l = 0; l < 14; l++) {
        final a = questTuning(l);
        final b = questTuning(l + 1);
        expect(b.gapFraction, greaterThanOrEqualTo(a.gapFraction));
        expect(b.minPlatform, lessThanOrEqualTo(a.minPlatform));
        expect(b.maxPlatform, lessThanOrEqualTo(a.maxPlatform));
        expect(b.enemySpeed, greaterThanOrEqualTo(a.enemySpeed));
        expect(b.hazardChance, greaterThanOrEqualTo(a.hazardChance));
        expect(b.platformCount, greaterThanOrEqualTo(a.platformCount));
        expect(b.runSpeed, greaterThanOrEqualTo(a.runSpeed));
      }
      expect(questTuning(3).gapFraction, lessThan(questTuning(10).gapFraction));
      expect(
        questTuning(100).gapFraction,
        questTuning(12).gapFraction,
        reason: 'the ramp stops',
      );
      double meanGap(int level) {
        var sum = 0.0;
        var n = 0;
        for (var seed = 0; seed < 40; seed++) {
          final lv = generateQuestLevel(level, seed);
          for (var i = 1; i < lv.platforms.length; i++) {
            sum += lv.platforms[i].x - lv.platforms[i - 1].right;
            n++;
          }
        }
        return sum / n;
      }

      expect(meanGap(10), greaterThan(meanGap(0)));
    });

    test('level 0 has no enemies, later levels do', () {
      var early = 0;
      var later = 0;
      for (var seed = 0; seed < 30; seed++) {
        early += generateQuestLevel(0, seed).enemies.length;
        later += generateQuestLevel(6, seed).enemies.length;
      }
      expect(early, 0);
      expect(later, greaterThan(0));
    });
  });

  group('physics', () {
    test('runs on its own; the hold slows and speeds him', () {
      final a = fresh()..step(0.5);
      final b = fresh()
        ..dir = 1
        ..step(0.5);
      final c = fresh()
        ..dir = -1
        ..step(0.5);
      expect(a.x, greaterThan(30));
      expect(b.x, greaterThan(a.x));
      expect(c.x, lessThan(a.x));
      expect(c.x, greaterThan(30), reason: 'never backwards');
    });

    test('a fixed step: one big dt equals many small ones', () {
      final a = fresh()..step(0.3);
      final b = fresh();
      for (var i = 0; i < 30; i++) {
        b.step(0.01);
      }
      expect(a.x, closeTo(b.x, 1.5));
    });

    test('jump leaves the ground, then lands on the same platform', () {
      final g = fresh()
        ..step(0.1)
        ..pressJump()
        ..step(0.02);
      expect(g.grounded, isFalse);
      final top = g.level.platforms.first.top;
      var apex = 0.0;
      run(g, 1.2, each: (_) => apex = apex < g.y ? g.y : apex);
      expect(apex - top, closeTo(620 * 620 / 3600, 8));
      expect(g.grounded, isTrue);
      expect(g.y, top);
    });

    test('a short tap jumps lower than a hold', () {
      double apexOf({required bool hold}) {
        final g = fresh()
          ..step(0.1)
          ..pressJump()
          ..step(0.02);
        if (!hold) g.releaseJump();
        var apex = 0.0;
        run(g, 1, each: (_) => apex = apex < g.y ? g.y : apex);
        return apex;
      }

      expect(apexOf(hold: false), lessThan(apexOf(hold: true) - 20));
    });

    test('coyote time: a jump just after the edge still works', () {
      final g = fresh();
      final edge = g.level.platforms.first.right;
      while (g.x < edge + 4) {
        g.step(1 / 60);
      }
      expect(g.grounded, isFalse);
      g
        ..pressJump()
        ..step(1 / 60);
      expect(g.events, contains(QuestEvent.jump));
    });

    test('no coyote: much later the jump is lost', () {
      final g = fresh();
      final edge = g.level.platforms.first.right;
      while (g.x < edge + 4) {
        g.step(1 / 60);
      }
      g
        ..step(0.2)
        ..pressJump()
        ..step(1 / 60);
      expect(g.events, isNot(contains(QuestEvent.jump)));
    });

    test('jump buffering: a press before landing jumps on touchdown', () {
      final g = fresh()
        ..step(0.1)
        ..pressJump()
        ..step(0.02)
        ..releaseJump();
      while (g.vy > 0) {
        g.step(1 / 120);
      }
      while (g.y - g.level.platforms.first.top > 12) {
        g.step(1 / 120);
      }
      g.pressJump();
      var jumped = false;
      for (var i = 0; i < 40 && !jumped; i++) {
        g.step(1 / 120);
        jumped = g.events.contains(QuestEvent.jump);
      }
      expect(jumped, isTrue);
    });

    test('the platform side is a wall below its surface', () {
      final lv = generateQuestLevel(0, 1);
      final g = fresh(seed: 1);
      final p = lv.platforms[1];
      g
        ..x = p.x - 30
        ..y = p.top - 20
        ..grounded = false
        ..vy = 0
        ..step(0.1);
      expect(g.x + QuestGame.zadoW / 2, lessThanOrEqualTo(p.x + 0.01));
    });
  });

  group('rules', () {
    test('running into the first gap costs a life', () {
      final g = fresh();
      run(g, 6);
      expect(g.lives, lessThan(3));
    });

    test('three falls end the run; resume gives one life back', () {
      final g = fresh();
      run(g, 60);
      expect(g.over, isTrue);
      expect(g.lives, 0);
      g.resume();
      expect(g.over, isFalse);
      expect(g.lives, 1);
      expect(g.mercy, greaterThan(0));
    });

    test('a spike hurts, then mercy protects', () {
      final lv = generateQuestLevel(0, 2);
      final s = lv.spikes.first;
      final g = fresh(seed: 2);
      final p = lv.platforms.lastWhere((p) => p.x <= s.x);
      g
        ..x = s.x + QuestSpike.width / 2
        ..y = p.top
        ..mercy = 0
        ..step(0.02);
      expect(g.lives, 2);
      expect(g.events, contains(QuestEvent.hurt));
      expect(g.mercy, greaterThan(1));
    });

    test('jumping over a spike is safe', () {
      final lv = generateQuestLevel(0, 2);
      final s = lv.spikes.first;
      final g = fresh(seed: 2)
        ..x = s.x + QuestSpike.width / 2
        ..y = s.base + 40
        ..vy = 0
        ..grounded = false
        ..mercy = 0
        ..step(0.01);
      expect(g.lives, 3);
    });

    test('stomp from above beats the enemy; a side hit hurts', () {
      expect(QuestGame.stomps(vy: -200, feet: 40, enemyTop: 40), isTrue);
      expect(QuestGame.stomps(vy: 100, feet: 40, enemyTop: 40), isFalse);
      expect(QuestGame.stomps(vy: -200, feet: 5, enemyTop: 40), isFalse);

      QuestGame withEnemy({required double lift, required double vy}) {
        final g = fresh(seed: 7, level: 5);
        final e = g.level.enemies.first;
        g
          ..x = e.x + QuestEnemy.width / 2
          ..y = e.base + lift
          ..vy = vy
          ..grounded = false
          ..mercy = 0
          ..step(0.009);
        return g;
      }

      final stomped = withEnemy(lift: 18, vy: -150);
      expect(stomped.level.enemies.first.alive, isFalse);
      expect(stomped.score, QuestGame.stompPoints);
      expect(stomped.lives, 3);
      expect(stomped.vy, greaterThan(0));

      final hit = withEnemy(lift: 0, vy: 0);
      expect(hit.level.enemies.first.alive, isTrue);
      expect(hit.lives, 2);
    });

    test('enemies patrol inside their platform', () {
      final g = fresh(seed: 7, level: 5);
      final e = g.level.enemies.first;
      for (var i = 0; i < 600; i++) {
        g
          ..x = 0
          ..y = 60
          ..mercy = 100
          ..step(1 / 60);
        expect(e.x, inInclusiveRange(e.minX, e.maxX));
      }
    });

    test('coins add score once', () {
      final g = fresh(seed: 3);
      final c = g.level.coins.first;
      g
        ..x = c.x
        ..y = c.y - 14
        ..vy = 0
        ..grounded = false
        ..step(0.01);
      expect(g.coinCount, 1);
      expect(g.score, QuestGame.coinPoints);
      g.step(0.01);
      expect(g.coinCount, 1);
    });

    test('the flag scores, counts the level and loads a harder one', () {
      final g = fresh(seed: 3);
      final before = g.level;
      g
        ..x = before.flagX
        ..y = before.platforms.last.top
        ..step(0.01);
      expect(g.levelsCleared, 1);
      expect(g.levelIndex, 1);
      expect(
        g.score,
        QuestGame.flagPoints + g.coinCount * QuestGame.coinPoints,
      );
      expect(g.x, lessThan(100));
      expect(g.lives, 3);
      expect(
        g.level.tuning.gapFraction,
        greaterThan(before.tuning.gapFraction),
      );
    });

    test('a finished run cannot be stepped or jumped', () {
      final g = fresh();
      run(g, 60);
      final x = g.x;
      g
        ..pressJump()
        ..step(1);
      expect(g.x, x);
    });

    test('same inputs, same run', () {
      QuestGame play() {
        final g = fresh(seed: 11);
        for (var i = 0; i < 600; i++) {
          if (i % 50 == 0) g.pressJump();
          if (i % 50 == 20) g.releaseJump();
          g.step(1 / 60);
        }
        return g;
      }

      final a = play();
      final b = play();
      expect(a.x, b.x);
      expect(a.score, b.score);
      expect(a.lives, b.lives);
    });
  });
}
