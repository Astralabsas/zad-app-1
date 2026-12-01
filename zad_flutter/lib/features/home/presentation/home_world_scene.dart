/// The home world's scene: a sky that follows the hour in the account's
/// market zone (dawn, morning, noon, sunset, night with a moon and stars),
/// far hills, trees, the house with its path and chimney, a patch of light
/// where the companion stands, and quiet life in the air (motes, birds,
/// fireflies, a shooting star). The scaffold draws the companion in it.
///
/// Everything that moves is periodic in the scaffold's loop, so the loop's
/// restart never jumps; held at one value it is a still picture.
library;

// One statement per painted layer reads closer to the order they stack in.
// ignore_for_file: cascade_invocations

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/worlds/world_scene.dart';

/// The part of the day the sky shows.
enum HomeDayPhase {
  /// 05:00 up to 08:00.
  dawn,

  /// 08:00 up to 12:00.
  morning,

  /// 12:00 up to 16:00.
  noon,

  /// 16:00 up to 19:00 — the sunset.
  evening,

  /// 19:00 up to 05:00.
  night;

  /// The companion's pose in this part of the day.
  CompanionState get pose => switch (this) {
    dawn || evening => CompanionState.idle,
    morning || noon => CompanionState.happy,
    night => CompanionState.sleepy,
  };
}

/// The phase of the day for a civil [hour] (0-23) in the account's zone.
HomeDayPhase homeDayPhaseOf(int hour) {
  if (hour >= 5 && hour < 8) return HomeDayPhase.dawn;
  if (hour >= 8 && hour < 12) return HomeDayPhase.morning;
  if (hour >= 12 && hour < 16) return HomeDayPhase.noon;
  if (hour >= 16 && hour < 19) return HomeDayPhase.evening;
  return HomeDayPhase.night;
}

/// Paints the sky and the house for [phase].
class HomeWorldScene extends CustomPainter {
  /// Creates the painter.
  new(this.loop, {required this.phase}) : super(repaint: loop);

  /// The scaffold's loop.
  final Animation<double> loop;

  /// Which sky.
  final HomeDayPhase phase;

  /// Top, middle, horizon.
  static const Map<HomeDayPhase, List<Color>> _sky =
      <HomeDayPhase, List<Color>>{
        HomeDayPhase.dawn: <Color>[
          Color(0xFF7FA6E0),
          Color(0xFFD9BDE0),
          Color(0xFFFFD9A8),
        ],
        HomeDayPhase.morning: <Color>[
          Color(0xFF5FB4F0),
          Color(0xFFA9DCF7),
          Color(0xFFF1FAF4),
        ],
        HomeDayPhase.noon: <Color>[
          Color(0xFF3595E4),
          Color(0xFF7EC6F3),
          Color(0xFFD8F1FB),
        ],
        HomeDayPhase.evening: <Color>[
          Color(0xFF46488F),
          Color(0xFFC06C9C),
          Color(0xFFFFB873),
        ],
        HomeDayPhase.night: <Color>[
          Color(0xFF071230),
          Color(0xFF142757),
          Color(0xFF35539A),
        ],
      };

  /// Where the companion's feet are (the scaffold's default placement).
  static const Offset _stage = Offset(105, 186);

  bool get _dark => phase == HomeDayPhase.night;

  bool get _lit => phase == HomeDayPhase.evening || phase == HomeDayPhase.night;

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    const full = Rect.fromLTWH(0, 0, 430, 230);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(full, const Radius.circular(28)))
      ..drawRect(
        full,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            const Offset(0, 190),
            _sky[phase]!,
            const <double>[0, 0.55, 1],
          ),
      );

    if (_dark) {
      _stars(canvas, t);
      _shootingStar(canvas, t);
    }
    _body(canvas, t);
    _clouds(canvas, t);
    if (!_lit) _birds(canvas, t);
    _hills(canvas);
    _trees(canvas, t);
    _spotlight(canvas, t);
    _house(canvas, t);
    _grass(canvas, t);
    _air(canvas, t);
    canvas.restore();
  }

  /// A soft round light fading to nothing.
  void _glow(Canvas canvas, Offset c, double r, Color color) {
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.radial(c, r, <Color>[
          color,
          color.withValues(alpha: 0),
        ]),
    );
  }

  void _stars(Canvas canvas, double t) {
    final dust = math.Random(11);
    for (var i = 0; i < 38; i++) {
      canvas.drawCircle(
        Offset(dust.nextDouble() * 430, dust.nextDouble() * 130),
        0.5 + dust.nextDouble() * 0.6,
        Paint()
          ..color = Colors.white.withValues(
            alpha: 0.25 + 0.4 * worldTwinkle(t, phase: i * 0.073),
          ),
      );
    }
    for (final (i, o) in const <Offset>[
      Offset(30, 28),
      Offset(96, 70),
      Offset(160, 24),
      Offset(214, 58),
      Offset(262, 22),
      Offset(396, 108),
      Offset(404, 30),
      Offset(188, 104),
      Offset(60, 120),
    ].indexed) {
      final k = worldTwinkle(t, phase: i * 0.17);
      _glow(canvas, o, 5 + 3 * k, Colors.white.withValues(alpha: 0.35 * k));
      _spark(canvas, o, 2 + 2.2 * k, Colors.white.withValues(alpha: 0.9));
    }
  }

  void _spark(Canvas canvas, Offset c, double s, Color color) {
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - s)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s)
        ..close(),
      Paint()..color = color,
    );
  }

  /// Once a loop, for a short stretch of it.
  void _shootingStar(Canvas canvas, double t) {
    final k = (t - 0.55) / 0.16;
    if (k <= 0 || k >= 1) return;
    final head = Offset.lerp(const Offset(250, 18), const Offset(170, 62), k)!;
    final tail = head + const Offset(34, -19);
    canvas.drawLine(
      head,
      tail,
      Paint()
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(head, tail, <Color>[
          Colors.white.withValues(alpha: math.sin(k * math.pi)),
          Colors.white.withValues(alpha: 0),
        ]),
    );
  }

  void _body(Canvas canvas, double t) {
    final pulse = 1 + 0.06 * math.sin(t * 2 * math.pi);
    if (_dark) {
      const c = Offset(346, 58);
      const moon = Color(0xFFFFF3C4);
      _glow(canvas, c, 66 * pulse, moon.withValues(alpha: 0.30));
      final crescent = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: c, radius: 24)),
        Path()..addOval(
          Rect.fromCircle(center: c + const Offset(12, -7), radius: 21),
        ),
      );
      canvas.drawPath(
        crescent,
        Paint()
          ..shader = ui.Gradient.linear(
            c - const Offset(24, 0),
            c + const Offset(8, 20),
            const <Color>[Colors.white, moon],
          ),
      );
      return;
    }
    final (c, r, color) = switch (phase) {
      HomeDayPhase.dawn => (
        const Offset(360, 140),
        24.0,
        const Color(0xFFFFC46B),
      ),
      HomeDayPhase.morning => (
        const Offset(352, 74),
        25.0,
        const Color(0xFFFFD34D),
      ),
      HomeDayPhase.noon => (
        const Offset(306, 42),
        27.0,
        const Color(0xFFFFE066),
      ),
      HomeDayPhase.evening => (
        const Offset(366, 132),
        31.0,
        const Color(0xFFFF8A3D),
      ),
      HomeDayPhase.night => (Offset.zero, 0.0, Colors.white),
    };
    _glow(canvas, c, r * 3.4 * pulse, color.withValues(alpha: 0.45));
    // Rays turning slowly: one ray's step per loop, so the restart is unseen.
    const rays = 10;
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(t * 2 * math.pi / rays);
    for (var i = 0; i < rays; i++) {
      canvas
        ..drawPath(
          Path()
            ..moveTo(r * 1.15, -r * 0.09)
            ..lineTo(r * 2.3 * pulse, 0)
            ..lineTo(r * 1.15, r * 0.09)
            ..close(),
          Paint()..color = Colors.white.withValues(alpha: 0.28),
        )
        ..rotate(2 * math.pi / rays);
    }
    canvas.restore();
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          c - Offset(r * 0.35, r * 0.4),
          r * 1.5,
          <Color>[Color.lerp(color, Colors.white, 0.7)!, color],
        ),
    );
  }

  void _clouds(Canvas canvas, double t) {
    final (light, shade) = switch (phase) {
      HomeDayPhase.night => (const Color(0x26FFFFFF), const Color(0x0DFFFFFF)),
      HomeDayPhase.evening => (
        const Color(0xE6FFE3D0),
        const Color(0xB3E59BAA),
      ),
      HomeDayPhase.dawn => (const Color(0xF2FFF4EA), const Color(0xB3E7C3DA)),
      _ => (const Color(0xF7FFFFFF), const Color(0xC7CFE6F6)),
    };
    void cloud(double x, double y, double s) {
      // One outline, so the puffs shade as a single soft mass.
      var shape = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x, y),
              width: 66 * s,
              height: 20 * s,
            ),
            Radius.circular(10 * s),
          ),
        );
      for (final (dx, dy, r) in const <(double, double, double)>[
        (-14, -8, 13),
        (6, -13, 17),
        (21, -4, 10),
      ]) {
        shape = Path.combine(
          PathOperation.union,
          shape,
          Path()..addOval(
            Rect.fromCircle(
              center: Offset(x + dx * s, y + dy * s),
              radius: r * s,
            ),
          ),
        );
      }
      canvas.drawPath(
        shape,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(x, y - 26 * s),
            Offset(x, y + 10 * s),
            <Color>[light, shade],
          ),
      );
    }

    final a = t * 2 * math.pi;
    cloud(218 + 30 * math.sin(a), 50, 1);
    cloud(78 - 24 * math.sin(a), 44, 0.62);
    cloud(398 + 18 * math.cos(a), 112, 0.5);
  }

  void _birds(Canvas canvas, double t) {
    final a = t * 2 * math.pi;
    final paint = Paint()
      ..color = const Color(0xFF2F4B66).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (final (dx, dy, s) in const <(double, double, double)>[
      (0, 0, 1),
      (18, 9, 0.75),
      (-15, 12, 0.6),
    ]) {
      final at = Offset(168 + dx + 26 * math.sin(a), 78 + dy + 5 * math.cos(a));
      final flap = 3.5 * math.sin(a * 8 + dx) * s;
      canvas.drawPath(
        Path()
          ..moveTo(at.dx - 7 * s, at.dy - flap)
          ..quadraticBezierTo(at.dx - 3 * s, at.dy - 3 * s, at.dx, at.dy)
          ..quadraticBezierTo(
            at.dx + 3 * s,
            at.dy - 3 * s,
            at.dx + 7 * s,
            at.dy - flap,
          ),
        paint,
      );
    }
  }

  void _hills(Canvas canvas) {
    final horizon = _sky[phase]![2];
    // Far hills take the horizon's colour: that is what reads as distance.
    final far = Color.lerp(
      _dark ? const Color(0xFF123C3A) : const Color(0xFF4E9B78),
      horizon,
      0.45,
    )!;
    final base = _dark ? const Color(0xFF0E3327) : const Color(0xFF38845F);
    final front = _dark ? const Color(0xFF0A241C) : ZadWorldColors.home;

    void hill(Path path, Color top, double y) {
      canvas.drawPath(
        path
          ..lineTo(430, 230)
          ..lineTo(0, 230)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, y),
            const Offset(0, 230),
            <Color>[top, Color.lerp(top, const Color(0xFF04120D), 0.35)!],
          ),
      );
    }

    hill(
      Path()
        ..moveTo(0, 156)
        ..quadraticBezierTo(60, 118, 150, 150)
        ..quadraticBezierTo(250, 112, 340, 146)
        ..quadraticBezierTo(390, 126, 430, 144),
      far,
      118,
    );
    hill(
      Path()
        ..moveTo(0, 170)
        ..quadraticBezierTo(110, 140, 230, 176)
        ..quadraticBezierTo(330, 148, 430, 172),
      base,
      148,
    );
    hill(
      Path()
        ..moveTo(0, 190)
        ..quadraticBezierTo(140, 172, 260, 198)
        ..quadraticBezierTo(360, 182, 430, 196),
      front,
      176,
    );
  }

  void _trees(Canvas canvas, double t) {
    final leaf = _dark ? const Color(0xFF17493A) : const Color(0xFF4FAE72);
    final deep = _dark ? const Color(0xFF0A2A20) : const Color(0xFF24704A);
    for (final (x, y, s, p) in const <(double, double, double, double)>[
      (364, 178, 1, 0),
      (396, 186, 0.74, 0.3),
      (204, 176, 0.56, 0.6),
    ]) {
      final sway = worldBob(t, amplitude: 1.6 * s, phase: p);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 2.5 * s, y - 20 * s, 5 * s, 24 * s),
          Radius.circular(2 * s),
        ),
        Paint()
          ..color = _dark ? const Color(0xFF2B1D14) : const Color(0xFF7A5237),
      );
      final crown = Offset(x + sway, y - 32 * s);
      for (final (o, r) in <(Offset, double)>[
        (const Offset(-10, 6), 12),
        (const Offset(10, 6), 12),
        (const Offset(0, -6), 16),
      ]) {
        final c = crown + o * s;
        canvas.drawCircle(
          c,
          r * s,
          Paint()
            ..shader = ui.Gradient.radial(
              c - Offset(r * 0.4 * s, r * 0.5 * s),
              r * 1.5 * s,
              <Color>[leaf, deep],
            ),
        );
      }
    }
  }

  /// The light on the ground where the companion stands.
  void _spotlight(Canvas canvas, double t) {
    final color = switch (phase) {
      HomeDayPhase.night => const Color(0xFF9FC4FF),
      HomeDayPhase.evening || HomeDayPhase.dawn => const Color(0xFFFFD9A0),
      _ => const Color(0xFFEFFFD6),
    };
    final breathe = 1 + 0.05 * math.sin(t * 2 * math.pi);
    canvas
      ..save()
      ..translate(_stage.dx, _stage.dy)
      ..scale(1, 0.24);
    _glow(canvas, Offset.zero, 82 * breathe, color.withValues(alpha: 0.55));
    canvas.restore();
    // A halo in the air behind him, which sets him off the hills.
    _glow(
      canvas,
      _stage - const Offset(0, 58),
      86 * breathe,
      color.withValues(alpha: _dark ? 0.16 : 0.30),
    );
  }

  void _house(Canvas canvas, double t) {
    final wall = _dark ? const Color(0xFFD3D9E8) : const Color(0xFFFFFBF4);
    final wallShade = _dark ? const Color(0xFFA9B2CC) : const Color(0xFFE9DCCB);
    final roof = _dark ? const Color(0xFFA8462A) : const Color(0xFFE4662F);
    final roofShade = Color.lerp(roof, Colors.black, 0.22)!;

    // Its shadow on the grass, and the path to the door.
    canvas.drawOval(
      const Rect.fromLTWH(222, 198, 108, 12),
      Paint()..color = Colors.black.withValues(alpha: 0.18),
    );
    canvas.drawPath(
      Path()
        ..moveTo(266, 204)
        ..quadraticBezierTo(262, 216, 232, 230)
        ..lineTo(282, 230)
        ..quadraticBezierTo(282, 214, 280, 204)
        ..close(),
      Paint()
        ..color = (_dark ? const Color(0xFF5E6478) : const Color(0xFFF1DDB4))
            .withValues(alpha: 0.85),
    );

    // The chimney and its smoke, behind the roof.
    for (var i = 0; i < 4; i++) {
      final k = worldFall(t, phase: i / 4);
      canvas.drawCircle(
        Offset(300 + 14 * k + 4 * math.sin(k * 2 * math.pi), 116 - 42 * k),
        3 + 7 * k,
        Paint()
          ..color = Colors.white.withValues(
            alpha: (_dark ? 0.28 : 0.60) * math.sin(k * math.pi),
          ),
      );
    }
    canvas.drawRect(
      const Rect.fromLTWH(294, 118, 12, 28),
      Paint()..color = roofShade,
    );

    const body = Rect.fromLTWH(232, 148, 84, 56);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(6)),
      Paint()
        ..shader = ui.Gradient.linear(body.topLeft, body.bottomRight, <Color>[
          wall,
          wallShade,
        ]),
    );
    // The eaves' shadow on the wall.
    canvas.drawRect(
      const Rect.fromLTWH(232, 150, 84, 5),
      Paint()..color = Colors.black.withValues(alpha: 0.10),
    );
    final top = Path()
      ..moveTo(222, 153)
      ..lineTo(270, 115)
      ..quadraticBezierTo(274, 112, 278, 115)
      ..lineTo(326, 153)
      ..close();
    canvas.drawPath(
      top,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(230, 118),
          const Offset(320, 156),
          <Color>[Color.lerp(roof, Colors.white, 0.18)!, roofShade],
        ),
    );

    const door = Rect.fromLTWH(262, 170, 22, 34);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        door,
        topLeft: const Radius.circular(11),
        topRight: const Radius.circular(11),
      ),
      Paint()
        ..shader = ui.Gradient.linear(
          door.topLeft,
          door.bottomRight,
          const <Color>[Color(0xFF2F7A56), ZadWorldColors.home],
        ),
    );
    canvas.drawCircle(
      const Offset(278, 189),
      1.8,
      Paint()..color = const Color(0xFFFFD34D),
    );

    final glow = _lit ? 0.75 + 0.25 * worldTwinkle(t) : 1.0;
    final windowColor = _lit
        ? Color.lerp(
            const Color(0xFFFFC857),
            const Color(0xFFFFE9A8),
            glow - 0.75,
          )!
        : const Color(0xFFBFE3F7);
    for (final x in <double>[240, 292]) {
      final pane = Rect.fromLTWH(x, 160, 17, 17);
      // At night a soft halo makes the lit window read from afar.
      if (_lit) {
        _glow(
          canvas,
          pane.center,
          27 * glow,
          windowColor.withValues(alpha: 0.55),
        );
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(pane, const Radius.circular(4)),
        Paint()..color = windowColor,
      );
      final bars = Paint()
        ..color = wall.withValues(alpha: 0.9)
        ..strokeWidth = 1.4;
      canvas
        ..drawLine(pane.topCenter, pane.bottomCenter, bars)
        ..drawLine(pane.centerLeft, pane.centerRight, bars);
    }
  }

  /// Tufts and flowers along the front, bending in the same breeze.
  void _grass(Canvas canvas, double t) {
    final blade = Paint()
      ..color = _dark ? const Color(0xFF1B4A39) : const Color(0xFF5DB37C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (final (i, o) in const <Offset>[
      Offset(18, 214),
      Offset(52, 202),
      Offset(160, 205),
      Offset(196, 222),
      Offset(334, 214),
      Offset(414, 212),
    ].indexed) {
      final bend = worldBob(t, amplitude: 2, phase: i * 0.13);
      for (final dx in <double>[-4, 0, 4]) {
        canvas.drawPath(
          Path()
            ..moveTo(o.dx + dx * 0.5, o.dy)
            ..quadraticBezierTo(
              o.dx + dx,
              o.dy - 5,
              o.dx + dx * 1.4 + bend,
              o.dy - (dx == 0 ? 10 : 7),
            ),
          blade,
        );
      }
    }
    for (final (i, (o, color)) in const <(Offset, Color)>[
      (Offset(34, 210), Color(0xFFFFFFFF)),
      (Offset(178, 214), Color(0xFFFFB3C8)),
      (Offset(348, 206), Color(0xFFFFE066)),
      (Offset(402, 220), Color(0xFFFFFFFF)),
    ].indexed) {
      final at = o + Offset(worldBob(t, amplitude: 1.2, phase: i * 0.21), 0);
      final petal = Paint()
        ..color = color.withValues(alpha: _dark ? 0.35 : 0.95);
      for (var k = 0; k < 5; k++) {
        final a = k * 2 * math.pi / 5;
        canvas.drawCircle(
          at + Offset(math.cos(a), math.sin(a)) * 2.4,
          1.8,
          petal,
        );
      }
      canvas.drawCircle(at, 1.5, Paint()..color = const Color(0xFFF2A51D));
    }
  }

  /// What floats in the air: pollen in the light, fireflies after sunset.
  void _air(Canvas canvas, double t) {
    final count = switch (phase) {
      HomeDayPhase.dawn => 10,
      HomeDayPhase.morning => 8,
      HomeDayPhase.noon => 6,
      HomeDayPhase.evening => 9,
      HomeDayPhase.night => 12,
    };
    final color = _lit ? const Color(0xFFFFE98A) : Colors.white;
    final rnd = math.Random(5);
    for (var i = 0; i < count; i++) {
      final x = 14 + rnd.nextDouble() * 402;
      final y = (_lit ? 120.0 : 60.0) + rnd.nextDouble() * (_lit ? 90 : 130);
      final p = rnd.nextDouble();
      final at = Offset(
        x + worldBob(t, amplitude: 9, phase: p),
        y + worldBob(t, amplitude: 6, phase: p * 2.7),
      );
      final k = worldTwinkle(t, phase: p);
      if (_lit) {
        _glow(canvas, at, 7, color.withValues(alpha: 0.55 * k));
      }
      canvas.drawCircle(
        at,
        _lit ? 1.3 : 1.1 + 0.9 * rnd.nextDouble(),
        Paint()..color = color.withValues(alpha: 0.25 + 0.65 * k),
      );
    }
  }

  @override
  bool shouldRepaint(HomeWorldScene old) => old.phase != phase;
}
