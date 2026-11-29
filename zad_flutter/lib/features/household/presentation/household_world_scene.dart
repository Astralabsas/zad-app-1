/// The household's scene («بيتي»): a pantry cupboard with three shelves of
/// jars and tins that sway a hair, and a shopping basket on the floor.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/shared/worlds/world_scene.dart';

// Illustrative one-off colours (a scene, not a shared component).
const Color _cupboard = Color(0xFFF4FBF7);
const Color _shelf = Color(0xFFB8E6D1);
const List<Color> _items = <Color>[
  Color(0xFFE5473C),
  Color(0xFFF5B93A),
  Color(0xFF2F7BD8),
  Color(0xFF8B5CF6),
  Color(0xFFD95726),
];

/// Paints the pantry cupboard and the basket. [loop] runs 0..1 per loop.
class HouseholdWorldScene extends CustomPainter {
  /// Creates the painter.
  new(this.loop) : super(repaint: loop);

  /// The scaffold's loop.
  final Animation<double> loop;

  @override
  void paint(Canvas canvas, Size size) {
    paintWorldGround(canvas, ZadWorldColors.inventory);
    final t = loop.value;
    const body = Rect.fromLTWH(96, 36, 238, 172);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(body, const Radius.circular(18)),
        Paint()..color = _cupboard,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(body, const Radius.circular(18)),
        Paint()
          ..color = ZadWorldColors.inventory
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
    // Three shelves; each one holds a row of items that sways a little.
    const shelves = <double>[92, 150, 208];
    for (var row = 0; row < shelves.length; row++) {
      final y = shelves[row];
      canvas.drawLine(
        Offset(112, y),
        Offset(318, y),
        Paint()
          ..color = _shelf
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
      if (row == shelves.length - 1) continue;
      for (var i = 0; i < 4; i++) {
        final x = 126 + i * 48.0;
        final h = row.isEven ? 40.0 : 32.0;
        final sway = worldBob(t, amplitude: 1.2, phase: (row * 4 + i) * 0.13);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y - h + sway, 30, h),
            const Radius.circular(8),
          ),
          Paint()..color = _items[(row + i) % _items.length],
        );
      }
    }
    // The basket on the floor, nudged by a slow bob.
    final lift = worldBob(t, amplitude: 2, phase: 0.5).abs();
    final basket = Path()
      ..moveTo(352, 176 - lift)
      ..lineTo(420, 176 - lift)
      ..lineTo(408, 214)
      ..lineTo(364, 214)
      ..close();
    canvas
      ..drawPath(basket, Paint()..color = ZadWorldColors.inventory)
      ..drawArc(
        const Rect.fromLTWH(360, 158, 52, 34),
        math.pi,
        math.pi,
        false,
        Paint()
          ..color = ZadWorldColors.inventory
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
  }

  @override
  bool shouldRepaint(HouseholdWorldScene old) => false;
}
