/// The pantry world's scene: the coloured ground and Zado, nothing else.
///
/// The fridge-and-shelves drawing was removed (owner, 2026-11-29): it was
/// cropped on the phone and sat right under «مفيش حاجة قربت تخلص».
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/shared/worlds/world_scene.dart';

/// Paints the ground. [running] is kept for the caller's signature: whether
/// something is running out is shown by Zado's pose and the count, not here.
class PantryWorldScene extends CustomPainter {
  /// Creates the painter.
  new(this.loop, {required this.running}) : super(repaint: loop);

  /// The scaffold's loop.
  final Animation<double> loop;

  /// Whether an item is about to run out.
  final bool running;

  @override
  void paint(Canvas canvas, Size size) =>
      paintWorldGround(canvas, ZadWorldColors.inventory);

  @override
  bool shouldRepaint(PantryWorldScene old) => old.running != running;
}
