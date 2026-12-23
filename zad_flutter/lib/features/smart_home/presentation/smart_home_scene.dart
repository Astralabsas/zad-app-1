/// «الأجهزة»'s scene: a house in the evening with its windows and a floor
/// lamp lit, smoke rising and the lamp's glow breathing.
library;

import 'package:flutter/material.dart';
import 'package:zad/shared/worlds/world_scene.dart';

// Illustrative one-off colours (a scene, not a shared component).
const Color _dusk = Color(0xFF46468C);
const Color _rose = Color(0xFFC06C9C);
const Color _peach = Color(0xFFF2A07B);
const Color _hillFar = Color(0xFF357457);
const Color _hillNear = Color(0xFF17362A);
const Color _wall = Color(0xFFFBF3E4);
const Color _roof = Color(0xFFD96C3B);
const Color _light = Color(0xFFFFD064);
const Color _door = Color(0xFF1F5A40);
const Color _post = Color(0xFF3B3F46);

/// Paints the evening house. [loop] runs 0..1 per loop.
class SmartHomeScene extends CustomPainter {
  /// Creates the painter.
  new(this.loop) : super(repaint: loop);

  /// The canvas's loop.
  final Animation<double> loop;

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    const frame = Rect.fromLTWH(0, 0, 430, 230);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(frame, const Radius.circular(28)))
      ..drawRect(
        frame,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[_dusk, _rose, _peach],
            stops: <double>[0, 0.45, 0.72],
          ).createShader(frame),
      )
      // The sun going down behind the hills.
      ..drawCircle(const Offset(366, 134), 32, Paint()..color = _peach)
      ..drawOval(
        const Rect.fromLTWH(-90, 150, 390, 130),
        Paint()..color = _hillFar,
      )
      ..drawOval(
        const Rect.fromLTWH(190, 154, 360, 130),
        Paint()..color = _hillFar,
      )
      ..drawOval(
        const Rect.fromLTWH(-80, 184, 590, 140),
        Paint()..color = _hillNear,
      );
    // Smoke from the chimney.
    for (var i = 0; i < 3; i++) {
      final p = worldFall(t, phase: i / 3);
      canvas.drawCircle(
        Offset(300 + p * 10, 110 - p * 46),
        4 + p * 7,
        Paint()..color = Colors.white.withValues(alpha: 0.4 * (1 - p)),
      );
    }
    canvas
      ..drawRect(const Rect.fromLTWH(294, 116, 12, 26), Paint()..color = _roof)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(232, 150, 84, 54),
          const Radius.circular(6),
        ),
        Paint()..color = _wall,
      )
      ..drawPath(
        Path()
          ..moveTo(222, 153)
          ..lineTo(274, 112)
          ..lineTo(326, 153)
          ..close(),
        Paint()..color = _roof,
      )
      ..drawRRect(
        RRect.fromRectAndCorners(
          const Rect.fromLTWH(263, 172, 22, 32),
          topLeft: const Radius.circular(11),
          topRight: const Radius.circular(11),
        ),
        Paint()..color = _door,
      );
    for (final x in <double>[240, 292]) {
      final window = Rect.fromLTWH(x, 160, 17, 17);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(window, const Radius.circular(4)),
          Paint()..color = _light,
        )
        ..drawLine(
          window.topCenter,
          window.bottomCenter,
          Paint()
            ..color = _wall
            ..strokeWidth = 1.5,
        )
        ..drawLine(
          window.centerLeft,
          window.centerRight,
          Paint()
            ..color = _wall
            ..strokeWidth = 1.5,
        );
    }
    // The lit lamp in the garden, its glow breathing.
    const bulb = Offset(112, 136);
    final glow = 52 + 6 * worldTwinkle(t);
    canvas
      ..drawCircle(
        bulb,
        glow,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              _light.withValues(alpha: 0.55),
              _light.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: bulb, radius: glow)),
      )
      ..drawRect(const Rect.fromLTWH(109.5, 140, 5, 64), Paint()..color = _post)
      ..drawOval(const Rect.fromLTWH(98, 200, 28, 8), Paint()..color = _post)
      ..drawPath(
        Path()
          ..moveTo(101, 122)
          ..lineTo(123, 122)
          ..lineTo(132, 144)
          ..lineTo(92, 144)
          ..close(),
        Paint()..color = _light,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(SmartHomeScene old) => false;
}
