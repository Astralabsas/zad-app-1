/// The simulation behind «مغامرة زادو»: a side-scrolling platformer with no
/// Flutter in it, so every rule is a unit test. Zado runs on his own across a
/// level of platforms, gaps, spikes and walking enemies; a tap jumps (hold for
/// higher), left/right hold slows or speeds him, a stomp from above beats an
/// enemy, coins are score only, the flag opens the next (harder) level.
/// Three lives per run.
///
/// World units: x grows to the right, y is measured up from the level's floor
/// line (platform tops sit between [QuestGame.minTop] and [QuestGame.maxTop]).
/// Nothing here grants seeds: the server does, after the round
/// (ZAD_COMPANION.md).
library;

import 'dart:math' as math;

/// How hard a level is: the knobs the generator reads.
class QuestTuning {
  /// Creates one.
  const new({
    required this.gapFraction,
    required this.minPlatform,
    required this.maxPlatform,
    required this.enemySpeed,
    required this.hazardChance,
    required this.platformCount,
    required this.runSpeed,
  });

  /// How much of the longest possible jump a gap may use (0..1).
  final double gapFraction;

  /// Narrowest platform.
  final double minPlatform;

  /// Widest platform.
  final double maxPlatform;

  /// Walking speed of enemies.
  final double enemySpeed;

  /// Chance that a wide platform carries a spike or an enemy.
  final double hazardChance;

  /// Platforms in the level, flag platform included.
  final int platformCount;

  /// Zado's own pace.
  final double runSpeed;
}

/// The ramp: every number moves one way as [level] grows, and stops moving
/// at level 12 so the game stays playable.
QuestTuning questTuning(int level) {
  final l = math.min(math.max(level, 0), 12);
  return QuestTuning(
    gapFraction: 0.45 + l * 0.03,
    minPlatform: 150 - l * 7.0,
    maxPlatform: 230 - l * 7.0,
    enemySpeed: 28 + l * 4.0,
    hazardChance: 0.35 + l * 0.03,
    platformCount: 12 + l,
    runSpeed: 104 + l * 2.5,
  );
}

/// A solid platform: stand on its top, a pillar below it.
class QuestPlatform {
  /// Creates one.
  const new({required this.x, required this.w, required this.top});

  /// Left edge.
  final double x;

  /// Width.
  final double w;

  /// Height of the walking surface.
  final double top;

  /// Right edge.
  double get right => x + w;
}

/// A spike strip on a platform (hurts from the side and from above).
class QuestSpike {
  /// Creates one at [x] (left edge) on the surface at [base].
  const new({required this.x, required this.base});

  /// Left edge.
  final double x;

  /// The surface it stands on.
  final double base;

  /// Width.
  static const double width = 22;

  /// Height.
  static const double height = 14;
}

/// A walker that patrols its platform.
class QuestEnemy {
  /// Creates one on platform [platform], left edge [x].
  new({
    required this.platform,
    required this.x,
    required this.speed,
    required this.base,
    required this.minX,
    required this.maxX,
  });

  /// Index of its platform.
  final int platform;

  /// Left edge.
  double x;

  /// Pace.
  final double speed;

  /// The surface it walks on.
  final double base;

  /// Patrol limits (left edge).
  final double minX;

  /// Patrol limits (left edge).
  final double maxX;

  /// +1 right, -1 left.
  int dir = -1;

  /// Not stomped yet.
  bool alive = true;

  /// Width.
  static const double width = 24;

  /// Height.
  static const double height = 20;
}

/// A coin (a seed in the art).
class QuestCoin {
  /// Creates one centred at ([x], [y]).
  new({required this.x, required this.y});

  /// Centre.
  final double x;

  /// Centre.
  final double y;

  /// Already picked up.
  bool taken = false;
}

/// One generated level.
class QuestLevel {
  /// Creates one.
  new({
    required this.index,
    required this.platforms,
    required this.spikes,
    required this.enemies,
    required this.coins,
    required this.flagX,
    required this.tuning,
  });

  /// 0 for the first.
  final int index;

  /// Left to right.
  final List<QuestPlatform> platforms;

  /// The spikes.
  final List<QuestSpike> spikes;

  /// The walkers.
  final List<QuestEnemy> enemies;

  /// The coins.
  final List<QuestCoin> coins;

  /// Where the flag stands (x).
  final double flagX;

  /// The tuning it was made with.
  final QuestTuning tuning;

  /// A short text of the layout, for comparing two levels.
  String get signature {
    final shape = platforms
        .map(
          (p) => [p.x, p.w, p.top].map((n) => n.toStringAsFixed(1)).join(':'),
        )
        .join('|');
    return '$shape#${spikes.length}#${enemies.length}#${coins.length}';
  }

  /// Every jump between neighbouring platforms is within what Zado can do:
  /// the gap is at most [margin] of the longest jump for that height step, and
  /// a platform is never so much higher than the last that the jump's apex
  /// cannot reach it.
  bool isCompletable({double margin = 0.85}) {
    for (var i = 1; i < platforms.length; i++) {
      final a = platforms[i - 1];
      final b = platforms[i];
      final gap = b.x - a.right;
      final reach = QuestGame.maxGap(b.top - a.top, speed: tuning.runSpeed);
      if (gap > reach * margin) return false;
      if (b.w < 56) return false;
    }
    return true;
  }
}

/// Today's seed from the market day, `2026-11-15`.
int questDaySeed(String day) =>
    day.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0x3fffffff);

/// Makes level [levelIndex] of the day [daySeed]: the same two numbers always
/// give the same level.
QuestLevel generateQuestLevel(int levelIndex, int daySeed) {
  final t = questTuning(levelIndex);
  final rng = math.Random(daySeed * 7919 + levelIndex * 104729 + 17);
  final platforms = <QuestPlatform>[const QuestPlatform(x: 0, w: 240, top: 60)];
  final spikes = <QuestSpike>[];
  final enemies = <QuestEnemy>[];
  final coins = <QuestCoin>[];
  for (var i = 1; i < t.platformCount; i++) {
    final prev = platforms.last;
    final last = i == t.platformCount - 1;
    final wantTop = prev.top + (rng.nextDouble() * 2 - 0.8) * 34;
    final top = wantTop.clamp(QuestGame.minTop, QuestGame.maxTop);
    final dy = top - prev.top;
    final gapMax = QuestGame.maxGap(dy, speed: t.runSpeed) * t.gapFraction;
    const gapMin = 26.0;
    final gap = math.min(gapMax, gapMin + rng.nextDouble() * (gapMax - gapMin));
    final w = last
        ? 180.0
        : t.minPlatform + rng.nextDouble() * (t.maxPlatform - t.minPlatform);
    final p = QuestPlatform(x: prev.right + gap, w: w, top: top);
    platforms.add(p);
    final index = platforms.length - 1;
    // Coins over the gap, where the jump passes.
    if (rng.nextDouble() < 0.7) {
      coins.add(
        QuestCoin(x: prev.right + gap / 2, y: math.max(prev.top, top) + 46),
      );
    }
    if (last || w < 100 || rng.nextDouble() >= t.hazardChance) {
      if (w >= 60 && rng.nextDouble() < 0.6) {
        final n = 1 + rng.nextInt(3);
        for (var c = 0; c < n; c++) {
          coins.add(
            QuestCoin(x: p.x + w / 2 + (c - (n - 1) / 2) * 26, y: top + 24),
          );
        }
      }
      continue;
    }
    if (levelIndex >= 1 && rng.nextDouble() < 0.55) {
      const lo = 6.0;
      final hi = w - QuestEnemy.width - 6;
      enemies.add(
        QuestEnemy(
          platform: index,
          x: p.x + lo + rng.nextDouble() * (hi - lo),
          speed: t.enemySpeed,
          base: top,
          minX: p.x + lo,
          maxX: p.x + hi,
        ),
      );
      coins.add(QuestCoin(x: p.x + w / 2, y: top + 62));
    } else {
      final sx =
          p.x + w / 2 - QuestSpike.width / 2 + (rng.nextDouble() - 0.5) * 16;
      spikes.add(QuestSpike(x: sx, base: top));
      coins.add(QuestCoin(x: sx + QuestSpike.width / 2, y: top + 58));
    }
  }
  final end = platforms.last;
  return QuestLevel(
    index: levelIndex,
    platforms: platforms,
    spikes: spikes,
    enemies: enemies,
    coins: coins,
    flagX: end.x + end.w - 50,
    tuning: t,
  );
}

/// What happened in a step, for the sound and the puffs.
enum QuestEvent {
  /// Left the ground by a jump.
  jump,

  /// Touched ground after the air.
  land,

  /// A coin was picked up.
  coin,

  /// An enemy was stomped.
  stomp,

  /// A life was lost to a spike or an enemy.
  hurt,

  /// A life was lost to a pit.
  fall,

  /// The flag was reached.
  flag,
}

/// One run.
class QuestGame {
  /// Starts a run on level [startLevel] of the day [daySeed].
  new({required this.daySeed, int startLevel = 0}) {
    _load(startLevel);
  }

  /// The day's seed (`questDaySeed`).
  final int daySeed;

  /// Lives at the start.
  static const int startLives = 3;

  /// Fixed physics step, seconds.
  static const double fixedDt = 1 / 120;

  /// Gravity, units per second squared.
  static const double gravity = 1800;

  /// Take-off speed of a jump.
  static const double jumpSpeed = 620;

  /// Gravity is this much stronger on the way up once the jump is let go.
  static const double cutGravity = 2.6;

  /// Seconds after leaving an edge that a jump still works.
  static const double coyoteTime = 0.1;

  /// Seconds a jump pressed before landing is remembered.
  static const double bufferTime = 0.12;

  /// Zado's hit box.
  static const double zadoW = 20;

  /// Zado's hit box height.
  static const double zadoH = 28;

  /// Platforms' lowest and highest surface.
  static const double minTop = 30;

  /// Platforms' lowest and highest surface.
  static const double maxTop = 150;

  /// Below this he fell.
  static const double pitY = -60;

  /// Seconds of safety after a hurt.
  static const double hurtMercy = 1.5;

  /// Bounce after a stomp.
  static const double stompBounce = 420;

  /// Points.
  static const int coinPoints = 20;

  /// Points.
  static const int stompPoints = 50;

  /// Points for the flag, plus [flagPerLevel] per level index.
  static const int flagPoints = 100;

  /// Points.
  static const int flagPerLevel = 50;

  /// How near a coin's centre must come to Zado's centre.
  static const double pickupReach = 18;

  /// The longest horizontal jump from one surface to one [dy] higher (or
  /// lower, when negative) at [speed], with the jump held. 0 when the apex is
  /// below the target.
  static double maxGap(double dy, {double speed = 104}) {
    final disc = jumpSpeed * jumpSpeed - 2 * gravity * dy;
    if (disc < 0) return 0;
    final t = (jumpSpeed + math.sqrt(disc)) / gravity;
    return speed * t;
  }

  late QuestLevel _level;

  /// The level being played.
  QuestLevel get level => _level;

  /// Centre across.
  double x = 30;

  /// Feet height.
  double y = 60;

  /// Vertical speed, up is positive.
  double vy = 0;

  /// Standing on a platform.
  bool grounded = true;

  /// Lives left.
  int lives = startLives;

  /// Score.
  int score = 0;

  /// Coins picked up in the run.
  int coinCount = 0;

  /// Enemies stomped in the run.
  int stompCount = 0;

  /// Levels finished.
  int levelsCleared = 0;

  /// 0 for the first.
  int get levelIndex => _level.index;

  /// Seconds played.
  double time = 0;

  /// The run is over.
  bool over = false;

  /// Seconds of safety left.
  double mercy = 0;

  /// Left -1, none 0, right +1 (a hold).
  int dir = 0;

  /// The jump is being held.
  bool jumpHeld = false;

  /// Events of the last [step] call.
  final List<QuestEvent> events = <QuestEvent>[];

  int _checkpoint = 0;
  double _coyote = coyoteTime;
  double _buffer = 0;
  double _acc = 0;

  void _load(int index) {
    _level = generateQuestLevel(index, daySeed);
    x = 30;
    y = _level.platforms.first.top;
    vy = 0;
    grounded = true;
    _checkpoint = 0;
    _coyote = coyoteTime;
    _buffer = 0;
    mercy = 0.6;
  }

  /// Zado's pace now, without the hold.
  double get runSpeed => _level.tuning.runSpeed;

  /// Pace with the hold.
  double get speedNow => runSpeed * (dir > 0 ? 1.35 : (dir < 0 ? 0.4 : 1));

  /// Where the view's left edge is, given the view [viewWidth] wide.
  double cameraX(double viewWidth) => math.max(0, x - viewWidth * 0.3);

  /// The jump button went down.
  void pressJump() {
    if (over) return;
    jumpHeld = true;
    _buffer = bufferTime;
  }

  /// The jump button came up.
  void releaseJump() => jumpHeld = false;

  /// Advances by [dt] seconds in fixed steps. Returns the events.
  List<QuestEvent> step(double dt) {
    events.clear();
    if (over || dt <= 0) return events;
    _acc += dt;
    while (_acc >= fixedDt && !over) {
      _acc -= fixedDt;
      _tick(fixedDt);
    }
    return events;
  }

  void _tick(double h) {
    time += h;
    if (mercy > 0) mercy = math.max(0, mercy - h);
    _buffer = math.max(0, _buffer - h);
    if (!grounded) _coyote = math.max(0, _coyote - h);

    _walkEnemies(h);

    final prevX = x;
    final prevFeet = y;
    x += speedNow * h;

    if (_buffer > 0 && _coyote > 0 && vy <= 0) {
      vy = jumpSpeed;
      grounded = false;
      _coyote = 0;
      _buffer = 0;
      events.add(QuestEvent.jump);
    }
    if (!grounded || vy > 0) {
      final g = vy > 0 && !jumpHeld ? gravity * cutGravity : gravity;
      vy -= g * h;
      y += vy * h;
    }

    // A platform's side is a wall while his feet are below its surface.
    for (final p in _level.platforms) {
      if (prevX + zadoW / 2 <= p.x &&
          x + zadoW / 2 > p.x &&
          y < p.top - 2 &&
          prevFeet < p.top - 2) {
        x = p.x - zadoW / 2;
      }
    }

    final wasGrounded = grounded;
    grounded = false;
    if (vy <= 0) {
      for (var i = 0; i < _level.platforms.length; i++) {
        final p = _level.platforms[i];
        if (x > p.x - 4 &&
            x < p.right + 4 &&
            prevFeet >= p.top - 0.01 &&
            y <= p.top) {
          y = p.top;
          vy = 0;
          grounded = true;
          _checkpoint = i;
          break;
        }
      }
    }
    if (grounded) {
      _coyote = coyoteTime;
      if (!wasGrounded) events.add(QuestEvent.land);
    }

    if (y < pitY) {
      _lose(QuestEvent.fall);
      return;
    }
    _touch();
    if (!over && x >= _level.flagX) _finishLevel();
  }

  void _walkEnemies(double h) {
    for (final e in _level.enemies) {
      if (!e.alive) continue;
      e.x += e.dir * e.speed * h;
      if (e.x <= e.minX) {
        e.x = e.minX;
        e.dir = 1;
      } else if (e.x >= e.maxX) {
        e.x = e.maxX;
        e.dir = -1;
      }
    }
  }

  void _touch() {
    final left = x - zadoW / 2;
    final right = x + zadoW / 2;
    final cy = y + zadoH / 2;
    for (final c in _level.coins) {
      if (c.taken) continue;
      final dx = c.x - x;
      final dy = c.y - cy;
      if (dx * dx + dy * dy <= pickupReach * pickupReach) {
        c.taken = true;
        coinCount++;
        score += coinPoints;
        events.add(QuestEvent.coin);
      }
    }
    for (final e in _level.enemies) {
      if (!e.alive) continue;
      final overlaps =
          right > e.x &&
          left < e.x + QuestEnemy.width &&
          y < e.base + QuestEnemy.height &&
          y + zadoH > e.base;
      if (!overlaps) continue;
      if (stomps(vy: vy, feet: y, enemyTop: e.base + QuestEnemy.height)) {
        e.alive = false;
        stompCount++;
        score += stompPoints;
        vy = jumpHeld ? stompBounce * 1.25 : stompBounce;
        grounded = false;
        events.add(QuestEvent.stomp);
      } else if (mercy <= 0) {
        _lose(QuestEvent.hurt);
        return;
      }
    }
    if (mercy <= 0) {
      // A little inside the drawing, so a graze is forgiven.
      for (final s in _level.spikes) {
        if (right - 3 > s.x &&
            left + 3 < s.x + QuestSpike.width &&
            y < s.base + QuestSpike.height - 3) {
          _lose(QuestEvent.hurt);
          return;
        }
      }
    }
  }

  /// A stomp: coming down, with the feet above the middle of the enemy.
  static bool stomps({
    required double vy,
    required double feet,
    required double enemyTop,
  }) => vy < 0 && feet >= enemyTop - 10;

  void _lose(QuestEvent why) {
    lives--;
    events.add(why);
    if (lives <= 0) {
      lives = 0;
      over = true;
      return;
    }
    _respawn();
    if (why == QuestEvent.hurt) vy = 260;
    mercy = hurtMercy;
  }

  void _respawn() {
    final p = _level.platforms[_checkpoint];
    x = math.min(p.x + 26, p.right - 10);
    y = p.top;
    vy = 0;
    grounded = true;
    _coyote = coyoteTime;
    _buffer = 0;
  }

  void _finishLevel() {
    score += flagPoints + flagPerLevel * _level.index;
    levelsCleared++;
    events.add(QuestEvent.flag);
    _load(_level.index + 1);
  }

  /// «كمّل من مكانك»: one more life from the platform he last stood on.
  void resume() {
    if (!over) return;
    over = false;
    lives = 1;
    _respawn();
    mercy = hurtMercy + 0.5;
  }
}
