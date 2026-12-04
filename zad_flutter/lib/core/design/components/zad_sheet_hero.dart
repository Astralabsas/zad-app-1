/// The picture at the head of a sheet, and the same picture alone for an empty
/// or loading state (E25): the art sits in a soft halo, arrives once (it grows
/// in while a ring opens around it) and then bobs now and then.
///
/// The art is a widget the caller builds (`ZadArt`, `ZadAnimIcon`), because
/// core/ may not import shared/.
///
/// Calm by rule: the entrance is finite, the bob is `ZadIdle`'s (off with
/// reduced motion and while `ZadIdleMotion.loops` is false), nothing here
/// takes a tap or delays a field, and with the keyboard up or on a short
/// screen the hero folds into one low row.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';

/// A picture in a halo, [size] square.
class ZadHeroArt extends StatelessWidget {
  /// Creates it.
  const new({required this.art, this.size = 96, this.tint, super.key});

  /// The drawing; it is scaled to fit the halo.
  final Widget art;

  /// The side of the whole square, halo included.
  final double size;

  /// The halo's colour; the app's green when null.
  final Color? tint;

  static const Duration _entry = Duration(milliseconds: 620);

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final colour = tint ?? ZadColors.green600;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: SizedBox.square(
            dimension: size,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: still ? 1 : 0, end: 1),
              duration: still ? Duration.zero : _entry,
              builder: (context, t, child) => CustomPaint(
                painter: _HaloPainter(t: t, colour: colour),
                child: Opacity(
                  opacity: (t * 2).clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: 0.6 + 0.4 * Curves.easeOutBack.transform(t),
                    child: child,
                  ),
                ),
              ),
              child: ZadIdle(
                kind: ZadIdleKind.bob,
                child: Padding(
                  padding: EdgeInsets.all(size * 0.18),
                  child: FittedBox(child: art),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The halo: a soft disc, a ring that opens and fades during the entrance, and
/// three dots that settle around the picture.
class _HaloPainter extends CustomPainter {
  const new({required this.t, required this.colour});

  final double t;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final grown = Curves.easeOutCubic.transform(t);
    canvas.drawCircle(
      centre,
      r * 0.86 * grown,
      Paint()..color = colour.withValues(alpha: 0.10),
    );
    if (t < 1) {
      canvas.drawCircle(
        centre,
        r * (0.6 + 0.4 * grown),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = colour.withValues(alpha: 0.35 * (1 - t)),
      );
    }
    // Angle, size.
    const dots = <(double, double)>[(-0.7, 0.07), (2.6, 0.05), (0.9, 0.035)];
    final dot = Paint()..color = colour.withValues(alpha: 0.45 * grown);
    for (final (angle, scale) in dots) {
      canvas.drawCircle(
        centre + Offset(math.cos(angle), math.sin(angle)) * r * 0.9 * grown,
        r * scale,
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.t != t || old.colour != colour;
}

/// A sheet's head: [art] with an optional [title] and one [line].
class ZadSheetHero extends StatelessWidget {
  /// Creates the head.
  const new({
    required this.art,
    this.title,
    this.line,
    this.tint,
    this.compact,
    super.key,
  });

  /// Screens shorter than this get the low row.
  static const double kShortScreen = 700;

  /// The drawing.
  final Widget art;

  /// The sheet's name, when the sheet does not print it itself.
  final String? title;

  /// One short sentence.
  final String? line;

  /// The halo's colour.
  final Color? tint;

  /// Forces the low row or the tall head; null asks [compactIn]. A dialog
  /// passes its own answer, since it hides the keyboard's inset from its
  /// content.
  final bool? compact;

  /// Whether the keyboard is up or the screen is short.
  static bool compactIn(BuildContext context) =>
      MediaQuery.viewInsetsOf(context).bottom > 0 ||
      MediaQuery.sizeOf(context).height < kShortScreen;

  @override
  Widget build(BuildContext context) {
    final low = compact ?? compactIn(context);
    final align = low ? TextAlign.start : TextAlign.center;
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: low
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: <Widget>[
        if (title case final title?)
          Text(
            title,
            textAlign: align,
            style: ZadType.titleMedium.copyWith(color: ZadColors.ink),
          ),
        if (line case final line?)
          Text(
            line,
            textAlign: align,
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
      ],
    );
    final hasWords = title != null || line != null;
    return Flex(
      direction: low ? Axis.horizontal : Axis.vertical,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ZadHeroArt(art: art, size: low ? 52 : 96, tint: tint),
        if (hasWords) ...<Widget>[
          const SizedBox.square(dimension: ZadSpacing.sm),
          if (low) Expanded(child: words) else words,
        ],
      ],
    );
  }
}
