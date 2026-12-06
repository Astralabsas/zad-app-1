/// A quiet scene for a world that has no scene of its own yet: a soft halo
/// behind the companion in the world's colour and a few sparks drifting round
/// it. No text and no data, so it never says anything untrue.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/shared/worlds/world_scene.dart';

/// Paints the halo scene in [color].
class PlainWorldScene extends CustomPainter {
  /// Creates the painter.
  new(this.loop, this.color) : super(repaint: loop);

  /// The scaffold's loop.
  final Animation<double> loop;

  /// The world's colour.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    paintWorldGround(canvas, color);
    canvas.drawCircle(
      const Offset(215, 112),
      82 + 3 * worldTwinkle(t),
      Paint()..color = ZadWorldColors.tint(color),
    );
    for (var i = 0; i < 5; i++) {
      final a = (t + i / 5) * 2 * math.pi;
      final o = Offset(215 + 112 * math.cos(a), 118 + 56 * math.sin(a));
      canvas.drawCircle(
        o,
        3 + 2 * worldTwinkle(t, phase: i * 0.2),
        Paint()..color = color.withValues(alpha: 0.30),
      );
    }
  }

  @override
  bool shouldRepaint(PlainWorldScene old) => old.color != color;
}
