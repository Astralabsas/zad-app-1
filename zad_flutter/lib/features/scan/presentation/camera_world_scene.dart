/// The scanner's world scene: the pantry-coloured ground and Zado, nothing
/// else (the camera screen keeps the photo preview below it).
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/shared/worlds/world_scene.dart';

/// Paints the ground in the inventory world's colour.
class CameraWorldScene extends CustomPainter {
  /// Creates the painter; [loop] is the scaffold's.
  new(this.loop) : super(repaint: loop);

  /// The scaffold's loop.
  final Animation<double> loop;

  @override
  void paint(Canvas canvas, Size size) =>
      paintWorldGround(canvas, ZadWorldColors.inventory);

  @override
  bool shouldRepaint(CameraWorldScene old) => false;
}
