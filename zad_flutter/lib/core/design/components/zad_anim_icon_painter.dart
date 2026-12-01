/// Draws the [ZadAnimKind] pictures on a 100x100 board. The loop phase runs
/// 0..1; at 0 every picture is at rest.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';

/// The pictures `ZadAnimIcon` can draw.
enum ZadAnimKind {
  /// A check that pops.
  done,

  /// A triangle that wobbles.
  warning,

  /// A sprout that sways.
  seedling,

  /// An apple.
  apple,

  /// A tree whose leaves rustle.
  tree,

  /// A confetti burst.
  celebrate,

  /// A flame that flickers.
  fire,

  /// A drop that drips.
  water,

  /// A moon with a glow.
  moon,

  /// Bars that grow.
  chart,

  /// A twinkling star.
  star,

  /// Sparkles.
  sparkle,

  /// A spinning coin.
  money,

  /// A beating heart.
  heart,
}

const _ink = Color(0xFF3B2F1E);
const _gold = Color(0xFFF6C445);
const _goldDeep = Color(0xFFD99A1E);
const _red = Color(0xFFE5484D);
const _redDeep = Color(0xFFA32A2E);
const _leaf = Color(0xFF4CAF6D);
const _blue = Color(0xFF4BA3E3);
const _bark = Color(0xFF8B5E3C);

/// The painter. Repaints whenever [anim] ticks.
class ZadAnimIconPainter extends CustomPainter {
  /// Creates the painter.
  new(this.kind, this.anim) : super(repaint: anim);

  /// What to draw.
  final ZadAnimKind kind;

  /// The loop, 0..1.
  final Animation<double> anim;

  double get _t => anim.value;

  static double _sin(double t, [double phase = 0]) =>
      math.sin((t + phase) * 2 * math.pi);

  Paint _fill(Color c) => Paint()..color = c;
  Paint _line(Color c, [double w = 5]) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _shine(Canvas c, Offset o, double r) =>
      c.drawCircle(o, r, _fill(const Color(0x88FFFFFF)));

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 100, size.height / 100);
    switch (kind) {
      case ZadAnimKind.done:
        _done(canvas);
      case ZadAnimKind.warning:
        _warning(canvas);
      case ZadAnimKind.seedling:
        _seedling(canvas);
      case ZadAnimKind.apple:
        _apple(canvas);
      case ZadAnimKind.tree:
        _tree(canvas);
      case ZadAnimKind.celebrate:
        _celebrate(canvas);
      case ZadAnimKind.fire:
        _fire(canvas);
      case ZadAnimKind.water:
        _water(canvas);
      case ZadAnimKind.moon:
        _moon(canvas);
      case ZadAnimKind.chart:
        _chart(canvas);
      case ZadAnimKind.star:
        _star(canvas);
      case ZadAnimKind.sparkle:
        _sparkle(canvas);
      case ZadAnimKind.money:
        _money(canvas);
      case ZadAnimKind.heart:
        _heart(canvas);
    }
    canvas.restore();
  }

  void _done(Canvas c) {
    // A pop in the first third of the loop, then rest.
    final p = (_t * 3).clamp(0.0, 1.0);
    final s = _t == 0 ? 1.0 : 1 + 0.14 * math.sin(p * math.pi);
    c
      ..save()
      ..translate(50, 50)
      ..scale(s)
      ..translate(-50, -50)
      ..drawCircle(const Offset(50, 50), 42, _fill(ZadColors.green600))
      ..drawCircle(const Offset(50, 50), 42, _line(ZadColors.green800));
    _shine(c, const Offset(36, 34), 8);
    final path = Path()
      ..moveTo(30, 52)
      ..lineTo(44, 66)
      ..lineTo(72, 36);
    c
      ..drawPath(path, _line(Colors.white, 9))
      ..restore();
  }

  void _warning(Canvas c) {
    final wob = _t < 0.35 ? _sin(_t * 4) * 0.12 * (1 - _t / 0.35) : 0.0;
    c
      ..save()
      ..translate(50, 80)
      ..rotate(wob)
      ..translate(-50, -80);
    final tri = Path()
      ..moveTo(50, 12)
      ..lineTo(92, 82)
      ..lineTo(8, 82)
      ..close();
    c
      ..drawPath(tri, _fill(_gold))
      ..drawPath(tri, _line(_goldDeep, 6))
      ..drawLine(const Offset(50, 36), const Offset(50, 58), _line(_ink, 7))
      ..drawCircle(const Offset(50, 70), 4.5, _fill(_ink))
      ..restore();
  }

  void _seedling(Canvas c) {
    final sway = _sin(_t) * 0.1;
    c
      ..drawOval(const Rect.fromLTWH(22, 78, 56, 14), _fill(_bark))
      ..save()
      ..translate(50, 82)
      ..rotate(sway)
      ..translate(-50, -82)
      ..drawLine(const Offset(50, 82), const Offset(50, 42), _line(_leaf, 6));
    for (final left in [true, false]) {
      final d = left ? -1.0 : 1.0;
      final leaf = Path()
        ..moveTo(50, 50)
        ..quadraticBezierTo(50 + d * 10, 14, 50 + d * 36, 22)
        ..quadraticBezierTo(50 + d * 32, 48, 50, 50);
      c
        ..drawPath(leaf, _fill(left ? _leaf : ZadColors.green600))
        ..drawPath(leaf, _line(ZadColors.green800, 4));
    }
    c.restore();
  }

  void _apple(Canvas c) {
    final bob = _sin(_t) * 1.5;
    c
      ..save()
      ..translate(0, bob)
      ..drawCircle(const Offset(36, 56), 26, _fill(_red))
      ..drawCircle(const Offset(64, 56), 26, _fill(_red))
      ..drawOval(const Rect.fromLTWH(28, 36, 44, 52), _fill(_red))
      ..drawLine(const Offset(50, 36), const Offset(54, 18), _line(_ink));
    final leaf = Path()
      ..moveTo(54, 24)
      ..quadraticBezierTo(70, 6, 84, 18)
      ..quadraticBezierTo(70, 34, 54, 24);
    c.drawPath(leaf, _fill(_leaf));
    _shine(c, const Offset(32, 50), 7);
    c.restore();
  }

  void _tree(Canvas c) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(43, 58, 14, 34),
        const Radius.circular(4),
      ),
      _fill(_bark),
    );
    const blobs = <Offset>[
      Offset(34, 46),
      Offset(66, 46),
      Offset(50, 28),
      Offset(50, 52),
    ];
    for (var i = 0; i < blobs.length; i++) {
      final o = blobs[i] + Offset(_sin(_t, i / 4) * 1.8, _sin(_t, i / 3) * 1.2);
      c.drawCircle(o, 22, _fill(i.isEven ? _leaf : ZadColors.green600));
    }
    _shine(c, const Offset(40, 30), 6);
  }

  void _celebrate(Canvas c) {
    // A burst once per loop, fading out; at rest it shows the full burst.
    final p = _t == 0
        ? 1.0
        : Curves.easeOut.transform((_t * 1.6).clamp(0.0, 1.0));
    final fade = _t == 0 ? 1.0 : 1 - ((_t - 0.5).clamp(0.0, 0.5) * 2);
    const cols = [_red, _gold, _blue, _leaf, Color(0xFFB36BE0)];
    for (var i = 0; i < 10; i++) {
      final a = i / 10 * 2 * math.pi;
      final r = 14 + 30 * p;
      c
        ..save()
        ..translate(50 + math.cos(a) * r, 50 + math.sin(a) * r)
        ..rotate(a + p * 3)
        ..drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4, -2.5, 8, 5),
            const Radius.circular(1.5),
          ),
          _fill(cols[i % cols.length].withValues(alpha: fade)),
        )
        ..restore();
    }
    c.drawCircle(const Offset(50, 50), 8, _fill(_gold));
  }

  void _fire(Canvas c) {
    final f = 1 + 0.07 * _sin(_t * 3);
    final lean = _sin(_t * 2) * 3;
    c
      ..save()
      ..translate(50, 90)
      ..scale(1 / f, f)
      ..translate(-50, -90);
    final outer = Path()
      ..moveTo(50 + lean, 8)
      ..cubicTo(78, 34, 84, 54, 76, 72)
      ..cubicTo(70, 88, 30, 88, 24, 72)
      ..cubicTo(18, 54, 36, 46, 38, 30)
      ..cubicTo(44, 36, 46, 22, 50 + lean, 8);
    c.drawPath(outer, _fill(const Color(0xFFFF7A2F)));
    final inner = Path()
      ..moveTo(50, 40)
      ..cubicTo(66, 56, 68, 66, 62, 76)
      ..cubicTo(56, 86, 42, 86, 38, 76)
      ..cubicTo(34, 64, 46, 56, 50, 40);
    c
      ..drawPath(inner, _fill(_gold))
      ..restore();
  }

  void _water(Canvas c) {
    final drip = (_t * 1.4).clamp(0.0, 1.0);
    final shape = Path()
      ..moveTo(50, 10)
      ..cubicTo(50, 10, 24, 44, 24, 62)
      ..arcToPoint(const Offset(76, 62), radius: const Radius.circular(26))
      ..cubicTo(76, 44, 50, 10, 50, 10);
    c
      ..drawPath(shape, _fill(_blue))
      ..drawPath(shape, _line(const Color(0xFF2B73B0), 4));
    _shine(c, const Offset(40, 58), 6);
    if (_t > 0) {
      c.drawCircle(
        Offset(50, 70 + 22 * drip),
        3 * (1 - drip * 0.6),
        _fill(_blue.withValues(alpha: 1 - drip)),
      );
    }
  }

  void _moon(Canvas c) {
    final glow = 0.25 + 0.2 * (0.5 + 0.5 * _sin(_t));
    c.drawCircle(
      const Offset(50, 50),
      44,
      _fill(_gold.withValues(alpha: glow * 0.5)),
    );
    final moon = Path.combine(
      PathOperation.difference,
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(46, 52), radius: 32)),
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(64, 42), radius: 28)),
    );
    c
      ..drawPath(moon, _fill(_gold))
      ..drawPath(moon, _line(_goldDeep, 3.5));
    _star4(c, const Offset(74, 26), 7 + 1.5 * _sin(_t, 0.25), _gold);
  }

  void _chart(Canvas c) {
    final g = _t == 0
        ? 1.0
        : Curves.easeOutBack.transform((_t * 2).clamp(0.0, 1.0));
    const hs = [34.0, 56.0, 78.0];
    const cols = [_blue, _leaf, _gold];
    for (var i = 0; i < 3; i++) {
      final h = hs[i] * g;
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(14.0 + i * 28, 86 - h, 22, h),
          const Radius.circular(5),
        ),
        _fill(cols[i]),
      );
    }
    c.drawLine(const Offset(8, 88), const Offset(92, 88), _line(_ink, 4));
  }

  void _star4(Canvas c, Offset o, double r, Color col) {
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 - math.pi / 2;
      final rr = i.isEven ? r : r * 0.32;
      final pt = Offset(o.dx + math.cos(a) * rr, o.dy + math.sin(a) * rr);
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    c.drawPath(p..close(), _fill(col));
  }

  void _star(Canvas c) {
    final tw = 1 + 0.08 * _sin(_t);
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi / 5 - math.pi / 2;
      final r = (i.isEven ? 42.0 : 18.0) * tw;
      final pt = Offset(50 + math.cos(a) * r, 54 + math.sin(a) * r);
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    p.close();
    c
      ..drawPath(p, _fill(_gold))
      ..drawPath(p, _line(_goldDeep, 4));
    _shine(c, const Offset(42, 44), 5);
  }

  void _sparkle(Canvas c) {
    _star4(c, const Offset(46, 54), 34 * (0.9 + 0.1 * _sin(_t)), _gold);
    _star4(c, const Offset(78, 22), 14 * (0.85 + 0.15 * _sin(_t, 0.33)), _blue);
    _star4(c, const Offset(80, 78), 11 * (0.85 + 0.15 * _sin(_t, 0.66)), _red);
  }

  void _money(Canvas c) {
    final sx = _t == 0
        ? 1.0
        : math.cos(_t * 2 * math.pi).abs().clamp(0.12, 1.0);
    c
      ..save()
      ..translate(50, 50)
      ..scale(sx, 1)
      ..drawCircle(Offset.zero, 40, _fill(_gold))
      ..drawCircle(Offset.zero, 40, _line(_goldDeep))
      ..drawCircle(Offset.zero, 28, _line(_goldDeep, 3));
    final tp = TextPainter(
      text: const TextSpan(
        text: r'$',
        style: TextStyle(
          color: _goldDeep,
          fontSize: 38,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
    c.restore();
  }

  void _heart(Canvas c) {
    final beat = _t == 0
        ? 1.0
        : 1 + 0.1 * math.pow(_sin(_t * 2).clamp(0.0, 1.0), 2);
    c
      ..save()
      ..translate(50, 52)
      ..scale(beat)
      ..translate(-50, -52);
    final h = Path()
      ..moveTo(50, 86)
      ..cubicTo(8, 56, 14, 18, 34, 18)
      ..cubicTo(44, 18, 50, 26, 50, 30)
      ..cubicTo(50, 26, 56, 18, 66, 18)
      ..cubicTo(86, 18, 92, 56, 50, 86);
    c
      ..drawPath(h, _fill(_red))
      ..drawPath(h, _line(_redDeep, 4));
    _shine(c, const Offset(32, 36), 6);
    c.restore();
  }

  @override
  bool shouldRepaint(ZadAnimIconPainter old) => old.kind != kind;
}
