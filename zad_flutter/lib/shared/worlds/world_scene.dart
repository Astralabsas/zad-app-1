/// Small helpers the painted scenes share. A scene is drawn in a 430×230
/// design space; the scaffold scales it to the screen's width.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';

/// The scene's design size.
const Size kWorldSceneSize = Size(430, 230);

/// The soft ellipse everything stands on.
void paintWorldGround(Canvas canvas, Color color) {
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(215, 214), width: 360, height: 28),
    Paint()..color = color.withValues(alpha: 0.18),
  );
}

/// Draws [text] centred on [center] — a number or a word the scene shows
/// (a calendar's day). The text is real data, never a drawn label.
void paintWorldText(
  Canvas canvas,
  String text,
  Offset center, {
  required double size,
  required Color color,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: kZadArabicFont,
        fontSize: size,
        fontWeight: FontWeight.w900,
        color: color,
      ),
    ),
    textDirection: TextDirection.rtl,
    maxLines: 1,
  )..layout(maxWidth: 140);
  tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
}

/// A slow vertical bob of ±[amplitude] over the loop (one period per loop).
double worldBob(double loop, {double amplitude = 4, double phase = 0}) =>
    math.sin((loop + phase) * 2 * math.pi) * amplitude;

/// 0..1, two soft pulses per loop — a twinkle.
double worldTwinkle(double loop, {double phase = 0}) =>
    0.5 + 0.5 * math.sin((loop + phase) * 4 * math.pi);

/// 0..1 progress of a falling thing that restarts every loop, offset by
/// [phase] so several do not fall together.
double worldFall(double loop, {double phase = 0}) => (loop + phase) % 1;

/// Scales a design-space painter to the real width.
class ScaledScene extends CustomPainter {
  /// Wraps [inner] at [scale].
  new(this.inner, this.scale) : super(repaint: inner);

  /// The scene.
  final CustomPainter inner;

  /// Real pixels per design unit.
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(scale);
    inner.paint(canvas, kWorldSceneSize);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ScaledScene old) =>
      old.scale != scale || inner.shouldRepaint(old.inner);
}

/// A scene as a page's header, for the worlds that have no companion in
/// them (a feature screen's own scene). [scene] builds the painter from the
/// loop; the loop runs slowly and forever, and stops on its still frame under
/// reduced motion (`MediaQuery.disableAnimations`).
class WorldSceneCanvas extends StatefulWidget {
  /// Creates the header.
  const new({required this.scene, super.key});

  /// The scene, given the loop it repaints from.
  final CustomPainter Function(Animation<double> loop) scene;

  @override
  State<WorldSceneCanvas> createState() => _WorldSceneCanvasState();
}

class _WorldSceneCanvasState extends State<WorldSceneCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _loop
        ..stop()
        ..value = 0.25;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final s = c.maxWidth / kWorldSceneSize.width;
      return ExcludeSemantics(
        child: SizedBox(
          width: c.maxWidth,
          height: kWorldSceneSize.height * s,
          child: RepaintBoundary(
            child: CustomPaint(painter: ScaledScene(widget.scene(_loop), s)),
          ),
        ),
      );
    },
  );
}
