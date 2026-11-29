/// Snow-capped pine trees with soft lights along the bottom edge of the
/// shared header: the winter / year-end look (`campaign.decor == pines`).
///
/// Neutral by design: trees, snow and warm lights only, nothing religious,
/// so it reads right in every market. Drawn once, still; only the lights
/// breathe, and the phone's «remove animations» freezes even those.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';

/// The trees. Sized by its parent; paints along the bottom.
class PinesDecor extends StatefulWidget {
  /// Creates it.
  const new({required this.tint, this.still = false, super.key});

  /// The campaign's colour: the trees are a dark shade of it.
  final Color tint;

  /// No breathing lights.
  final bool still;

  @override
  State<PinesDecor> createState() => _PinesDecorState();
}

class _PinesDecorState extends State<PinesDecor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: ZadDuration.ambient,
  );

  @override
  void initState() {
    super.initState();
    if (!widget.still) _glow.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(PinesDecor old) {
    super.didUpdateWidget(old);
    if (widget.still == old.still) return;
    if (widget.still) {
      _glow.stop();
    } else {
      _glow.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _PinesPainter(widget.tint, _glow)),
  );
}

class _PinesPainter extends CustomPainter {
  new(this.tint, this.glow) : super(repaint: glow);

  final Color tint;
  final Animation<double> glow;

  /// x as a share of the width, height as a share of the box.
  static const List<({double x, double h})> _trees = <({double x, double h})>[
    (x: 0.04, h: 0.62),
    (x: 0.13, h: 0.42),
    (x: 0.9, h: 0.58),
    (x: 0.97, h: 0.38),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final dark = Color.lerp(tint, const Color(0xFF052E2B), 0.55)!;
    final light = Color.lerp(dark, Colors.white, 0.12)!;
    final snow = Paint()..color = Colors.white.withValues(alpha: 0.92);
    final lamp = Color.lerp(
      const Color(0xFFFFD27A),
      const Color(0xFFFFF1C9),
      glow.value,
    )!;
    for (final t in _trees) {
      final h = size.height * t.h;
      final w = h * 0.55;
      final cx = size.width * t.x;
      final base = size.height;
      for (var tier = 0; tier < 3; tier++) {
        final top = base - h + tier * h * 0.26;
        final bottom = top + h * 0.42;
        final half = w * (0.42 + tier * 0.22);
        final body = Path()
          ..moveTo(cx, top)
          ..lineTo(cx + half, bottom)
          ..lineTo(cx - half, bottom)
          ..close();
        canvas.drawPath(body, Paint()..color = tier.isEven ? dark : light);
        // The snow resting on this tier's tip.
        final cap = Path()
          ..moveTo(cx, top)
          ..lineTo(cx + half * 0.42, top + (bottom - top) * 0.42)
          ..quadraticBezierTo(
            cx,
            top + (bottom - top) * 0.52,
            cx - half * 0.42,
            top + (bottom - top) * 0.42,
          )
          ..close();
        canvas
          ..drawPath(cap, snow)
          ..drawCircle(
            Offset(cx + half * 0.5, bottom - h * 0.06),
            h * 0.025,
            Paint()..color = lamp.withValues(alpha: 0.9),
          )
          ..drawCircle(
            Offset(cx - half * 0.4, bottom - h * 0.1),
            h * 0.02,
            Paint()..color = lamp.withValues(alpha: 0.7),
          );
      }
      canvas.drawCircle(Offset(cx, base - h), h * 0.035, Paint()..color = lamp);
    }
  }

  @override
  bool shouldRepaint(_PinesPainter old) => old.tint != tint;
}
