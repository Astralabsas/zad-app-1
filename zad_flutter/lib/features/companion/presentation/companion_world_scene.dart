/// The companion world's scene: a garden window painted in the colours of the
/// background the customer wears (morning, night, stars...), two flowers
/// growing out of a mound of soil and a few drops of rain. The drops fall
/// while the companion is awake and rest when it sleeps.
///
/// The seeds-only backgrounds (sea, desert, space) are scenes of their own,
/// moving while it is awake.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/worlds/world_scene.dart';

// Illustrative one-off colours (a scene, not a shared component).
const Color _soil = Color(0xFF8A5A2B);
const Color _stem = Color(0xFF2E8B4A);
const Color _drop = Color(0xFF7CB7FF);
const List<Color> _petals = <Color>[Color(0xFFF28AAE), Color(0xFFF5B93A)];

/// Paints the garden.
class CompanionWorldScene extends CustomPainter {
  /// Creates the painter.
  new(this.loop, {required this.background, required this.awake})
    : super(repaint: loop);

  /// The scaffold's loop.
  final Animation<double> loop;

  /// The background being worn.
  final CompanionBackground background;

  /// Asleep: no rain, the flowers still.
  final bool awake;

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    final window = RRect.fromRectAndRadius(
      const Rect.fromLTWH(16, 4, 398, 218),
      const Radius.circular(28),
    );
    canvas
      ..save()
      ..clipRRect(window)
      ..drawRRect(
        window,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: background.colors,
          ).createShader(window.outerRect),
      );
    if (background.dark) {
      final star = Paint()..color = const Color(0xFFFFFFFF);
      for (var i = 0; i < 9; i++) {
        final tw = 0.35 + 0.65 * worldTwinkle(t, phase: i * 0.13);
        star.color = Color.fromRGBO(255, 255, 255, tw);
        canvas.drawCircle(
          Offset(40 + (i * 47) % 360, 20 + (i * 29) % 90),
          i.isEven ? 2.2 : 1.6,
          star,
        );
      }
    }
    if (background.painted) {
      switch (background) {
        case CompanionBackground.sea:
          _sea(canvas, t);
        case CompanionBackground.desert:
          _desert(canvas, t);
        case CompanionBackground.space:
          _space(canvas, t);
        case CompanionBackground.morning ||
            CompanionBackground.night ||
            CompanionBackground.garden ||
            CompanionBackground.kitchen ||
            CompanionBackground.stars ||
            CompanionBackground.shilla:
          break;
      }
      canvas.restore();
      return;
    }
    // The grass hill and the soil.
    canvas
      ..drawOval(
        const Rect.fromLTWH(-40, 176, 510, 120),
        Paint()..color = ZadWorldColors.companion.withValues(alpha: 0.55),
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(215, 200), width: 190, height: 30),
        Paint()..color = _soil,
      );
    // Two flowers sway on either side of the companion.
    for (final (i, x) in <double>[118, 312].indexed) {
      final sway = awake ? worldBob(t, amplitude: 3, phase: i * 0.3) : 0.0;
      final top = Offset(x + sway, 128);
      canvas
        ..drawLine(
          Offset(x, 200),
          top,
          Paint()
            ..color = _stem
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round,
        )
        ..drawCircle(top, 15, Paint()..color = _petals[i])
        ..drawCircle(top, 5, Paint()..color = const Color(0xFFFFF3D6));
    }
    if (awake) {
      for (var i = 0; i < 3; i++) {
        final f = worldFall(t, phase: i * 0.33);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(190 + i * 24, 18 + f * 170),
            width: 7,
            height: 11,
          ),
          Paint()..color = _drop.withValues(alpha: 1 - f * 0.6),
        );
      }
    }
    canvas.restore();
  }

  /// Two swells rolling past a sandy islet, and a gull's shadow of a sun.
  void _sea(Canvas canvas, double t) {
    canvas.drawCircle(
      const Offset(344, 48),
      22,
      Paint()..color = const Color(0xFFFFE08A),
    );
    for (final (i, top) in <double>[150, 170].indexed) {
      final shift = awake ? t * 120 * (i.isEven ? 1 : -1) : 0.0;
      final wave = Path()..moveTo(0, 240);
      for (var x = 0.0; x <= 440; x += 8) {
        wave.lineTo(x, top + 7 * math.sin((x + shift) * math.pi / 60));
      }
      wave
        ..lineTo(440, 240)
        ..close();
      canvas.drawPath(
        wave,
        Paint()..color = Color(i.isEven ? 0xFF4BB3D6 : 0xFF2C8FBC),
      );
    }
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(215, 202), width: 210, height: 34),
      Paint()..color = const Color(0xFFEED39A),
    );
  }

  /// A low sun that breathes over two dunes, with a palm.
  void _desert(Canvas canvas, double t) {
    final glow = awake ? worldBob(t) : 0.0;
    canvas
      ..drawCircle(
        const Offset(322, 118),
        40 + glow,
        Paint()..color = const Color(0x55FFF1C2),
      )
      ..drawCircle(
        const Offset(322, 118),
        28,
        Paint()..color = const Color(0xFFFFF1C2),
      )
      ..drawOval(
        const Rect.fromLTWH(-80, 152, 330, 150),
        Paint()..color = const Color(0xFFD98B4E),
      )
      ..drawOval(
        const Rect.fromLTWH(120, 168, 420, 140),
        Paint()..color = const Color(0xFFC0703A),
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(215, 204), width: 210, height: 34),
        Paint()..color = const Color(0xFFE5A868),
      );
    final sway = awake ? worldBob(t, amplitude: 3, phase: 0.4) : 0.0;
    final crown = Offset(86 + sway, 104);
    canvas.drawLine(
      const Offset(78, 184),
      crown,
      Paint()
        ..color = _soil
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );
    final frond = Paint()
      ..color = _stem
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (final end in const <Offset>[
      Offset(-34, 10),
      Offset(-22, -18),
      Offset(4, -26),
      Offset(26, -14),
      Offset(34, 12),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(crown.dx, crown.dy)
          ..quadraticBezierTo(
            crown.dx + end.dx * 0.6,
            crown.dy + end.dy - 10,
            crown.dx + end.dx,
            crown.dy + end.dy,
          ),
        frond,
      );
    }
  }

  /// Twinkling stars, a ringed planet that bobs, and the moon underfoot.
  void _space(Canvas canvas, double t) {
    final star = Paint();
    for (var i = 0; i < 16; i++) {
      final tw = 0.3 + 0.7 * worldTwinkle(t, phase: i * 0.17);
      star.color = Color.fromRGBO(255, 255, 255, tw);
      canvas.drawCircle(
        Offset(30 + (i * 83) % 372, 14 + (i * 37) % 150),
        i.isEven ? 2 : 1.3,
        star,
      );
    }
    final planet = Offset(326, 60 + (awake ? worldBob(t, amplitude: 5) : 0.0));
    final ring = Paint()
      ..color = const Color(0xFFF5D58A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas
      ..drawCircle(planet, 24, Paint()..color = const Color(0xFFE58E6A))
      ..drawOval(Rect.fromCenter(center: planet, width: 82, height: 18), ring)
      ..drawOval(
        const Rect.fromLTWH(-30, 178, 490, 130),
        Paint()..color = const Color(0xFF8F8CA8),
      );
    final hole = Paint()..color = const Color(0xFF6F6C8A);
    for (final c in const <Offset>[
      Offset(92, 200),
      Offset(190, 212),
      Offset(330, 197),
    ]) {
      canvas.drawOval(Rect.fromCenter(center: c, width: 34, height: 11), hole);
    }
  }

  @override
  bool shouldRepaint(CompanionWorldScene old) =>
      old.background != background || old.awake != awake;
}
