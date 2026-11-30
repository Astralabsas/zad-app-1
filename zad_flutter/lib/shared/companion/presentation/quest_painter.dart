/// «مغامرة زادو»'s scene: layered sky, clouds and hills that drift at their
/// own pace, tiled platforms with grass, spikes, spinning coins, walking
/// enemies, the flag and the puffs. Zado himself is the companion widget laid
/// over this canvas. Illustrative one-off colours: a scene, not a shared
/// widget.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:zad/shared/companion/domain/quest_game.dart';

/// How the world maps to the screen: the view is [viewHeight] units tall.
class QuestView {
  /// Fits [size].
  new(this.size, QuestGame game)
    : scale = size.height / viewHeight,
      camX = game.cameraX(size.width / (size.height / viewHeight));

  /// World units from the floor line to the top of the view.
  static const double viewHeight = 300;

  /// Units below the floor line that are still in view.
  static const double floorPad = 12;

  /// The canvas.
  final Size size;

  /// Pixels per unit.
  final double scale;

  /// World x of the left edge.
  final double camX;

  /// Screen x of world [x].
  double sx(double x) => (x - camX) * scale;

  /// Screen y of world height [y].
  double sy(double y) => size.height - (y + floorPad) * scale;
}

/// One puff of dust or one spark.
class QuestPuff {
  /// Creates one.
  new({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.size,
    required this.color,
  }) : maxLife = life;

  /// World position.
  double x;

  /// World position.
  double y;

  /// Speed.
  double vx;

  /// Speed.
  double vy;

  /// Seconds left.
  double life;

  /// Seconds it lives.
  final double maxLife;

  /// Radius, world units.
  final double size;

  /// Colour.
  final Color color;
}

/// The puffs of a round. Nothing is spawned under reduced motion.
class QuestParticles {
  /// Creates it; [enabled] false keeps it empty.
  new({required this.enabled});

  /// Reduced motion turns this off.
  final bool enabled;

  /// The live ones.
  final List<QuestPuff> puffs = <QuestPuff>[];

  static const int _cap = 60;

  /// A burst at ([x], [y]): [n] puffs of [color] flying up and out.
  void burst(double x, double y, Color color, {int n = 8, double up = 90}) {
    if (!enabled) return;
    for (var i = 0; i < n && puffs.length < _cap; i++) {
      final a = (i / n) * math.pi * 2;
      puffs.add(
        QuestPuff(
          x: x,
          y: y,
          vx: math.cos(a) * 60,
          vy: math.sin(a).abs() * up + 20,
          life: 0.45,
          size: 3 + (i % 3),
          color: color,
        ),
      );
    }
  }

  /// Moves them on.
  void step(double dt) {
    for (final p in puffs) {
      p
        ..x += p.vx * dt
        ..y += p.vy * dt
        ..vy -= 260 * dt
        ..life -= dt;
    }
    puffs.removeWhere((p) => p.life <= 0);
  }
}

const List<(Color, Color)> _skies = <(Color, Color)>[
  (Color(0xFF8FD3FF), Color(0xFFEAF8FF)),
  (Color(0xFFFFB48A), Color(0xFFFFF0D6)),
  (Color(0xFF9B8CE8), Color(0xFFE9E3FF)),
  (Color(0xFF4A5A9C), Color(0xFFC9B8F2)),
];

/// Paints `game` each time `repaint` ticks.
class QuestPainter extends CustomPainter {
  /// Creates it. With `parallax` off (reduced motion) the sky layers stand
  /// still and coins do not spin.
  new({
    required this.game,
    required this.particles,
    required Listenable repaint,
    this.parallax = true,
  }) : super(repaint: repaint);

  /// The run.
  final QuestGame game;

  /// The puffs.
  final QuestParticles particles;

  /// Layers drift at their own pace.
  final bool parallax;

  @override
  void paint(Canvas canvas, Size size) {
    final v = QuestView(size, game);
    final (top, bottom) = _skies[game.levelIndex % _skies.length];
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[top, bottom],
        ).createShader(rect),
    );
    final cam = parallax ? v.camX : 0.0;
    _sun(canvas, v);
    _clouds(canvas, v, cam * 0.08);
    _hills(canvas, v, cam * 0.15, 90, 320, const Color(0x66FFFFFF), 0.5);
    _hills(canvas, v, cam * 0.3, 60, 220, const Color(0xFFB5E0C8), 0.38);
    _hills(canvas, v, cam * 0.5, 38, 150, const Color(0xFF8CCBA9), 0.28);
    for (final p in game.level.platforms) {
      if (p.right < v.camX - 10 || p.x > v.camX + size.width / v.scale + 10) {
        continue;
      }
      _platform(canvas, v, p);
    }
    for (final s in game.level.spikes) {
      _spike(canvas, v, s);
    }
    _flag(canvas, v);
    for (final c in game.level.coins) {
      if (!c.taken) _coin(canvas, v, c);
    }
    for (final e in game.level.enemies) {
      if (e.alive) _enemy(canvas, v, e);
    }
    for (final p in particles.puffs) {
      final k = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(v.sx(p.x), v.sy(p.y)),
        p.size * v.scale * (0.4 + 0.6 * k),
        Paint()..color = p.color.withValues(alpha: 0.85 * k),
      );
    }
  }

  void _sun(Canvas canvas, QuestView v) {
    final c = Offset(v.size.width * 0.82, v.size.height * 0.16);
    canvas
      ..drawCircle(c, 34 * v.scale, Paint()..color = const Color(0x33FFF3B0))
      ..drawCircle(c, 20 * v.scale, Paint()..color = const Color(0xCCFFF3B0));
  }

  void _clouds(Canvas canvas, QuestView v, double shift) {
    final paint = Paint()..color = const Color(0xB3FFFFFF);
    const period = 420.0;
    for (var i = 0; i < 4; i++) {
      final base = i * 150.0 + (i.isOdd ? 40 : 0);
      var x = (base - shift) % period;
      if (x < 0) x += period;
      x -= 60;
      final cy = v.size.height * (0.1 + (i % 3) * 0.09);
      final c = Offset(x * v.scale, cy);
      final r = 12 * v.scale;
      canvas
        ..drawCircle(c, r, paint)
        ..drawCircle(c + Offset(r * 1.2, r * 0.2), r * 1.2, paint)
        ..drawCircle(c + Offset(r * 2.5, r * 0.3), r * 0.9, paint);
    }
  }

  void _hills(
    Canvas canvas,
    QuestView v,
    double shift,
    double amp,
    double wave,
    Color color,
    double baseFrac,
  ) {
    final base = v.size.height * (1 - baseFrac * 0.5);
    final path = Path()..moveTo(0, v.size.height);
    for (var px = 0.0; px <= v.size.width + 6; px += 6) {
      final wx = px / v.scale + shift;
      final h =
          amp *
          (0.55 +
              0.3 * math.sin(wx / wave * 2 * math.pi) +
              0.15 * math.sin(wx / (wave * 0.37) * 2 * math.pi));
      path.lineTo(px, base - h * v.scale * 0.6);
    }
    path
      ..lineTo(v.size.width, v.size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _platform(Canvas canvas, QuestView v, QuestPlatform p) {
    final left = v.sx(p.x);
    final right = v.sx(p.right);
    final top = v.sy(p.top);
    final body = Rect.fromLTRB(left, top, right, v.size.height);
    canvas.drawRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF8A6A47), Color(0xFF5E4630)],
        ).createShader(body),
    );
    // Tiles: a brick grid, half a tile offset on every other row.
    final tile = 16 * v.scale;
    final line = Paint()
      ..color = const Color(0x22000000)
      ..strokeWidth = math.max(1, v.scale * 0.8);
    canvas
      ..save()
      ..clipRect(body);
    var row = 0;
    for (var y = top + 8 * v.scale; y < v.size.height; y += tile, row++) {
      canvas.drawLine(Offset(left, y), Offset(right, y), line);
      final off = row.isEven ? 0.0 : tile / 2;
      for (var x = left + off; x < right; x += tile) {
        canvas.drawLine(Offset(x, y), Offset(x, y + tile), line);
      }
    }
    canvas.restore();
    // Grass on top, with a lighter edge and tufts.
    final grass = Rect.fromLTRB(
      left - 2 * v.scale,
      top,
      right + 2 * v.scale,
      top + 9 * v.scale,
    );
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(grass, Radius.circular(4 * v.scale)),
        Paint()..color = const Color(0xFF3F9E6B),
      )
      ..drawRect(
        Rect.fromLTRB(left, top, right, top + 3 * v.scale),
        Paint()..color = const Color(0xFF63C48C),
      );
    final tuft = Paint()..color = const Color(0xFF2F8456);
    for (
      var x = left + 6 * v.scale;
      x < right - 6 * v.scale;
      x += 22 * v.scale
    ) {
      canvas.drawPath(
        Path()
          ..moveTo(x, top)
          ..lineTo(x + 2 * v.scale, top - 4 * v.scale)
          ..lineTo(x + 4 * v.scale, top)
          ..close(),
        tuft,
      );
    }
  }

  void _spike(Canvas canvas, QuestView v, QuestSpike s) {
    const w = QuestSpike.width / 2;
    final base = v.sy(s.base);
    for (var i = 0; i < 2; i++) {
      final x = v.sx(s.x + i * w);
      final path = Path()
        ..moveTo(x, base)
        ..lineTo(x + w * v.scale / 2, base - QuestSpike.height * v.scale)
        ..lineTo(x + w * v.scale, base)
        ..close();
      canvas
        ..drawPath(path, Paint()..color = const Color(0xFFB0BEC5))
        ..drawPath(
          path,
          Paint()
            ..color = const Color(0xFF546E7A)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1, v.scale),
        );
    }
  }

  void _coin(Canvas canvas, QuestView v, QuestCoin c) {
    final spin = parallax ? math.cos(game.time * 6 + c.x * 0.07).abs() : 1.0;
    final r = 8 * v.scale;
    final at = Offset(v.sx(c.x), v.sy(c.y));
    final w = r * (0.25 + 0.75 * spin);
    final oval = Rect.fromCenter(center: at, width: w * 2, height: r * 2);
    canvas
      ..drawOval(oval, Paint()..color = const Color(0xFFF2B632))
      ..drawOval(
        oval,
        Paint()
          ..color = const Color(0xFFB97D0D)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, v.scale),
      )
      ..drawOval(
        Rect.fromCenter(center: at, width: w * 0.9, height: r * 1.1),
        Paint()..color = const Color(0x66FFFFFF),
      );
  }

  void _enemy(Canvas canvas, QuestView v, QuestEnemy e) {
    final w = QuestEnemy.width * v.scale;
    final h = QuestEnemy.height * v.scale;
    final left = v.sx(e.x);
    final base = v.sy(e.base);
    final step = parallax ? (math.sin(game.time * 14 + e.x * 0.2)) : 0.0;
    final body = Rect.fromLTWH(left, base - h, w, h * 0.85);
    // Two feet, one lifts then the other.
    final foot = Paint()..color = const Color(0xFF4A2F7A);
    canvas
      ..drawOval(
        Rect.fromLTWH(
          left + w * 0.05,
          base - h * 0.2 - step.clamp(0, 1) * h * 0.1,
          w * 0.4,
          h * 0.2,
        ),
        foot,
      )
      ..drawOval(
        Rect.fromLTWH(
          left + w * 0.55,
          base - h * 0.2 + step.clamp(-1, 0) * h * 0.1,
          w * 0.4,
          h * 0.2,
        ),
        foot,
      )
      ..drawRRect(
        RRect.fromRectAndCorners(
          body,
          topLeft: Radius.circular(w * 0.5),
          topRight: Radius.circular(w * 0.5),
          bottomLeft: Radius.circular(w * 0.15),
          bottomRight: Radius.circular(w * 0.15),
        ),
        Paint()..color = const Color(0xFF8E5BD6),
      );
    final eye = Paint()..color = Colors.white;
    final dx = e.dir * w * 0.04;
    canvas
      ..drawCircle(Offset(left + w * 0.3 + dx, base - h * 0.55), w * 0.14, eye)
      ..drawCircle(Offset(left + w * 0.7 + dx, base - h * 0.55), w * 0.14, eye)
      ..drawCircle(
        Offset(left + w * 0.3 + dx * 3, base - h * 0.55),
        w * 0.06,
        Paint()..color = const Color(0xFF1B1B1B),
      )
      ..drawCircle(
        Offset(left + w * 0.7 + dx * 3, base - h * 0.55),
        w * 0.06,
        Paint()..color = const Color(0xFF1B1B1B),
      );
  }

  void _flag(Canvas canvas, QuestView v) {
    final lv = game.level;
    final p = lv.platforms.last;
    final x = v.sx(lv.flagX);
    final base = v.sy(p.top);
    final h = 64 * v.scale;
    canvas.drawLine(
      Offset(x, base),
      Offset(x, base - h),
      Paint()
        ..color = const Color(0xFF5D4037)
        ..strokeWidth = 3 * v.scale
        ..strokeCap = StrokeCap.round,
    );
    final wave = parallax ? math.sin(game.time * 5) * 3 * v.scale : 0.0;
    canvas
      ..drawPath(
        Path()
          ..moveTo(x, base - h)
          ..quadraticBezierTo(
            x + 14 * v.scale,
            base - h + 4 * v.scale + wave,
            x + 28 * v.scale,
            base - h + 10 * v.scale,
          )
          ..quadraticBezierTo(
            x + 14 * v.scale,
            base - h + 16 * v.scale - wave,
            x,
            base - h + 20 * v.scale,
          )
          ..close(),
        Paint()..color = const Color(0xFFE65100),
      )
      ..drawCircle(
        Offset(x, base - h),
        3.5 * v.scale,
        Paint()..color = const Color(0xFFF2B632),
      );
  }

  @override
  bool shouldRepaint(QuestPainter old) =>
      old.game != game || old.parallax != parallax;
}
