/// The nearby scene («القريب مني»): a street with two shopfronts, map pins
/// bobbing over them, and the customer's own dot with a pulse around it.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/shared/worlds/world_scene.dart';

// Illustrative one-off colours (a scene, not a shared component).
const Color _awningA = Color(0xFFE5473C);
const Color _road = Color(0xFFDCE7F2);
const Color _pin = Color(0xFFE5473C);

/// Paints the street and the pins. [loop] runs 0..1 per loop.
class NearbyWorldScene extends CustomPainter {
  /// Creates the painter.
  new(this.loop) : super(repaint: loop);

  /// The scaffold's loop.
  final Animation<double> loop;

  @override
  void paint(Canvas canvas, Size size) {
    paintWorldGround(canvas, ZadWorldColors.places);
    final t = loop.value;

    // The road across the bottom.
    canvas.drawPath(
      Path()
        ..moveTo(0, 196)
        ..quadraticBezierTo(215, 172, 430, 200)
        ..lineTo(430, 230)
        ..lineTo(0, 230)
        ..close(),
      Paint()..color = _road,
    );

    _shopfront(canvas, 40, 118);
    _shopfront(canvas, 300, 124);

    // Two pins over the shops, each bobbing out of step.
    _pin3(canvas, const Offset(112, 60), worldBob(t));
    _pin3(canvas, const Offset(338, 66), worldBob(t, phase: 0.4));

    // The customer's dot, with a ring that grows and fades.
    const you = Offset(215, 190);
    canvas
      ..drawCircle(
        you,
        7 + 14 * t,
        Paint()
          ..color = ZadWorldColors.places.withValues(alpha: 0.35 * (1 - t)),
      )
      ..drawCircle(you, 7, Paint()..color = ZadWorldColors.places);
  }

  /// A shop: a striped awning over a door; [x] is the left edge and [top]
  /// the top of the awning.
  void _shopfront(Canvas canvas, double x, double top) {
    const w = 96.0;
    const bottom = 200.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, top + 26, w, bottom - top - 26),
        const Radius.circular(6),
      ),
      Paint()..color = Colors.white,
    );
    for (var i = 0; i < 4; i++) {
      canvas.drawRect(
        Rect.fromLTWH(x + i * (w / 4), top, w / 4, 26),
        Paint()..color = i.isEven ? _awningA : Colors.white,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 36, bottom - 36, 24, 36),
        const Radius.circular(5),
      ),
      Paint()..color = ZadWorldColors.places,
    );
  }

  /// A map pin whose point sits at [at], lifted by [lift].
  void _pin3(Canvas canvas, Offset at, double lift) {
    final c = at + Offset(0, lift);
    const r = 14.0;
    final head = Offset(c.dx, c.dy - r);
    canvas
      ..drawPath(
        Path()
          ..moveTo(c.dx - r * 0.7, head.dy + r * 0.6)
          ..lineTo(c.dx, c.dy + r * 1.2)
          ..lineTo(c.dx + r * 0.7, head.dy + r * 0.6)
          ..close(),
        Paint()..color = _pin,
      )
      ..drawCircle(head, r, Paint()..color = _pin)
      ..drawCircle(head, r * 0.4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(NearbyWorldScene old) => false;
}
