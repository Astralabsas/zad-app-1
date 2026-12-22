/// The savings page's scene: a glass jar that fills with coins as the funds
/// fill. With nothing saved toward a target the jar stands empty and the coins
/// wait beside it: a level is only ever drawn from real funds.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/shared/worlds/world_scene.dart';

// Illustrative one-off colours (a scene, not a shared component).
const Color _glass = Color(0xFFE9DCC6);
const Color _lid = Color(0xFF1C4532);
const Color _gold = Color(0xFFF5B93A);
const Color _goldDark = Color(0xFFC68216);

/// Paints the jar.
class SavingsJarScene extends CustomPainter {
  /// Creates the painter.
  new(this.loop, this.saved)
    : super(repaint: Listenable.merge(<Listenable>[loop, saved]));

  /// The scaffold's loop.
  final Animation<double> loop;

  /// The share of the targets saved (0..1); null when there is none.
  final ValueListenable<double?> saved;

  @override
  void paint(Canvas canvas, Size size) {
    paintWorldGround(canvas, ZadWorldColors.budget);
    final jar = RRect.fromRectAndCorners(
      const Rect.fromLTWH(236, 58, 128, 152),
      topLeft: const Radius.circular(26),
      topRight: const Radius.circular(26),
      bottomLeft: const Radius.circular(34),
      bottomRight: const Radius.circular(34),
    );
    canvas.drawRRect(jar, Paint()..color = Colors.white);
    final share = (saved.value ?? 0).clamp(0.0, 1.0);
    // Up to 10 layers of coins; any saving shows at least one.
    final layers = share == 0 ? 0 : (share * 10).round().clamp(1, 10);
    for (var row = 0; row < layers; row++) {
      for (var i = 0; i < 3; i++) {
        _coin(canvas, Offset(265 + i * 35.0 + (row.isEven ? 0 : 3), 0), row);
      }
    }
    canvas
      ..drawRRect(
        jar,
        Paint()
          ..color = _glass
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(252, 40, 96, 20),
          const Radius.circular(8),
        ),
        Paint()..color = _lid,
      )
      ..drawLine(
        const Offset(250, 84),
        const Offset(250, 140),
        Paint()
          ..color = _glass.withValues(alpha: 0.7)
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
    // Two loose coins by the jar, and one that hovers over its lid.
    _coin(canvas, const Offset(390, 0), 0);
    _coin(canvas, const Offset(396, 0), 1);
    final drop = Offset(300, 20 + worldBob(loop.value, amplitude: 5));
    canvas
      ..drawCircle(drop, 13, Paint()..color = _goldDark)
      ..drawCircle(drop, 9, Paint()..color = _gold);
  }

  // A coin lying flat, [row] layers above the jar's floor, at [at].dx.
  void _coin(Canvas canvas, Offset at, int row) {
    final r = Rect.fromCenter(
      center: Offset(at.dx, 196 - row * 12.5),
      width: 34,
      height: 13,
    );
    canvas
      ..drawOval(r, Paint()..color = _goldDark)
      ..drawOval(r.deflate(2.5), Paint()..color = _gold);
  }

  @override
  bool shouldRepaint(SavingsJarScene old) => old.saved != saved;
}
