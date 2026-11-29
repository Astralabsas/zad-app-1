/// The finances scene («المالية»): a wallet with a coin hovering over it and
/// a small bar chart beside it whose bars breathe slowly.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/shared/worlds/world_scene.dart';

// Illustrative one-off colours (a scene, not a shared component).
const Color _wallet = Color(0xFF8A5A12);
const Color _coinGold = Color(0xFFF5B93A);

/// Paints the wallet, the coin and the bars. [loop] runs 0..1 per loop.
class FinancesWorldScene extends CustomPainter {
  /// Creates the painter.
  new(this.loop) : super(repaint: loop);

  /// The scaffold's loop.
  final Animation<double> loop;

  @override
  void paint(Canvas canvas, Size size) {
    paintWorldGround(canvas, ZadWorldColors.budget);
    final t = loop.value;

    // The bars: three columns that rise and fall out of step.
    for (var i = 0; i < 3; i++) {
      final h = 62 + 16 * math.sin((t + i * 0.3) * 2 * math.pi);
      final x = 64.0 + i * 36;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 200 - h, 24, h),
          const Radius.circular(7),
        ),
        Paint()
          ..color = ZadWorldColors.budget.withValues(alpha: 0.55 + 0.1 * i),
      );
    }

    // The wallet, with its flap and clasp.
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(170, 118, 196, 92),
          const Radius.circular(18),
        ),
        Paint()..color = _wallet,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(262, 140, 104, 46),
          const Radius.circular(14),
        ),
        Paint()..color = const Color(0xFFB97A1F),
      )
      ..drawCircle(const Offset(318, 163), 9, Paint()..color = _coinGold);

    // A coin hovering above the wallet.
    final c = Offset(236, 80 + worldBob(t, amplitude: 6));
    canvas
      ..drawOval(
        Rect.fromCenter(center: c, width: 40, height: 40),
        Paint()..color = _coinGold,
      )
      ..drawOval(
        Rect.fromCenter(center: c, width: 26, height: 26),
        Paint()
          ..color = const Color(0xFFC68216)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      )
      // A glint on the coin that twinkles.
      ..drawCircle(
        c + const Offset(-8, -10),
        2 + 2 * worldTwinkle(t),
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
  }

  @override
  bool shouldRepaint(FinancesWorldScene old) => false;
}
