/// The chef world's stage: a small kitchen drawn with Zado as the chef (toque
/// from his outfit, a painted apron), a pot with a rattling lid, bubbles and
/// steam, and a pan that sizzles. Zado and the pot answer a tap: he tosses the
/// egg, tastes, or the pot pops its lid, each with one short line.
///
/// Everything is CustomPaint over two controllers (a slow loop and a short
/// reaction), so a frame rebuilds nothing. Under reduced motion
/// (`MediaQuery.disableAnimations`) it holds one still frame and a tap only
/// shows the line.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/world_scene.dart';

// Illustrative one-off colours (a scene, not a shared component).
const Color _potRed = Color(0xFFE5473C);
const Color _potDark = Color(0xFFA9271D);
const Color _lid = Color(0xFF7A1F1A);
const Color _counter = Color(0xFFE9DCC6);
const Color _cabinet = Color(0xFFC9B493);
const Color _wall = Color(0xFFFFF3E3);
const Color _fire = Color(0xFFFFB84A);
const Color _panDark = Color(0xFF3B3F46);
const Color _panRim = Color(0xFF6B7078);
const List<(Color, double)> _foods = <(Color, double)>[
  (Color(0xFFF2B91E), 8),
  (Color(0xFFE5473C), 6),
  (Color(0xFF8BC34A), 6),
  (Color(0xFFA0522D), 5),
  (Color(0xFFF5E6C8), 7),
];

/// How far right the pot stands from its drawn coordinates.
const double _potDx = 55;

/// The pot's hit box in design units.
const Rect kChefPotBox = Rect.fromLTWH(250, 92, 170, 104);

/// What the chef is doing in answer to a tap.
enum ChefReaction {
  /// Nothing.
  none,

  /// Tossing the egg in the pan.
  toss,

  /// Tasting.
  taste,

  /// The pot popping its lid.
  pot,
}

/// Paints the kitchen. [cooking] is whether the chef is working on an answer;
/// [react] runs 0..1 over one [reaction].
class ChefWorldScene extends CustomPainter {
  /// Creates the painter.
  new(
    this.loop, {
    required this.cooking,
    this.react = const AlwaysStoppedAnimation<double>(0),
    this.reaction = ChefReaction.none,
    this.hour = 12,
  }) : super(repaint: Listenable.merge(<Listenable>[loop, react]));

  /// The slow loop.
  final Animation<double> loop;

  /// Whether an answer is being cooked.
  final bool cooking;

  /// The short reaction's progress.
  final Animation<double> react;

  /// Which reaction runs.
  final ChefReaction reaction;

  /// The hour of the day (0 to 23): the window's sky and the light in the
  /// room follow it.
  final int hour;

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    final r = reaction == ChefReaction.none ? 0.0 : react.value;
    _room(canvas, t);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(10, 196, 410, 14),
          const Radius.circular(7),
        ),
        Paint()..color = _counter,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(18, 208, 394, 18),
          const Radius.circular(6),
        ),
        Paint()..color = _cabinet,
      );
    _pan(canvas, t, r);
    canvas
      ..save()
      ..translate(_potDx, 0);
    _pot(canvas, t, r);
    canvas.restore();
    _floaters(canvas, t);
    if (reaction == ChefReaction.taste || reaction == ChefReaction.toss) {
      _sparkles(canvas, r);
    }
    _daylight(canvas);
  }

  // The window's sky, by the hour.
  Color get _sky => switch (hour) {
    >= 5 && < 8 => const Color(0xFFFFD3B0),
    >= 8 && < 17 => const Color(0xFFBEE3F5),
    >= 17 && < 20 => const Color(0xFFFFB27A),
    _ => const Color(0xFF2B3A67),
  };

  // The light that falls on the whole room: peach at dawn, gold at dusk,
  // a cool dim at night with the lamp still warm over the stove.
  void _daylight(Canvas canvas) {
    final room = RRect.fromRectAndRadius(
      const Rect.fromLTWH(6, 4, 418, 196),
      const Radius.circular(22),
    );
    final tint = switch (hour) {
      >= 5 && < 8 => const Color(0x26FFB27A),
      >= 17 && < 20 => const Color(0x2EFF8A3D),
      >= 8 && < 17 => const Color(0x00000000),
      _ => const Color(0x40233468),
    };
    canvas
      ..save()
      ..clipRRect(room);
    if (tint.a > 0) canvas.drawRect(room.outerRect, Paint()..color = tint);
    final night = hour >= 20 || hour < 5;
    // The lamp's pool of warm light over the stove.
    canvas
      ..drawCircle(
        const Offset(300, 120),
        night ? 120 : 90,
        Paint()
          ..shader =
              RadialGradient(
                colors: <Color>[
                  const Color(0xFFFFD27A)
                      .withValues(alpha: night ? 0.34 : 0.14),
                  const Color(0x00FFD27A),
                ],
              ).createShader(
                Rect.fromCircle(center: const Offset(300, 120), radius: 120),
              ),
      )
      ..restore();
  }

  // Four ingredients drift up and sideways round the pot, never the same
  // way twice in a loop: a tomato, a carrot, a leaf, an egg.
  void _floaters(Canvas canvas, double t) {
    const items = <(Color, double, double, int)>[
      (Color(0xFFE5473C), 236, 0.0, 0),
      (Color(0xFFFF8A2B), 392, 0.27, 1),
      (Color(0xFF6FBF4A), 330, 0.55, 2),
      (Color(0xFFFFF3D6), 214, 0.8, 3),
    ];
    final k = cooking ? 1.0 : 0.6;
    for (final (color, x, phase, kind) in items) {
      final p = worldFall(t, phase: phase);
      final y = 178 - p * 150 * k;
      final dx = math.sin((p + phase) * math.pi * 2) * 9;
      final a = math.sin(p * math.pi).clamp(0.0, 1.0);
      final c = Offset(x + dx, y);
      final paint = Paint()..color = color.withValues(alpha: 0.9 * a);
      switch (kind) {
        case 0:
          canvas.drawCircle(c, 6, paint);
        case 1:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: c, width: 14, height: 5),
              const Radius.circular(3),
            ),
            paint,
          );
        case 2:
          canvas.drawOval(
            Rect.fromCenter(center: c, width: 12, height: 6),
            paint,
          );
        default:
          canvas.drawOval(
            Rect.fromCenter(center: c, width: 9, height: 12),
            paint,
          );
      }
    }
  }

  void _room(Canvas canvas, double t) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6, 4, 418, 196),
        const Radius.circular(22),
      ),
      Paint()..color = _wall,
    );
    final tile = Paint()
      ..color = const Color(0x14A9271D)
      ..strokeWidth = 1;
    for (var x = 32.0; x < 424; x += 26) {
      canvas.drawLine(Offset(x, 8), Offset(x, 196), tile);
    }
    for (var y = 30.0; y < 196; y += 26) {
      canvas.drawLine(Offset(10, y), Offset(420, y), tile);
    }
    // The window, with a cloud drifting across it.
    const win = Rect.fromLTWH(160, 18, 76, 58);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(win, const Radius.circular(8)),
        Paint()..color = _sky,
      )
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(win, const Radius.circular(8)));
    final cx = 150 + t * 100;
    final cloud = Paint()..color = Colors.white.withValues(alpha: 0.9);
    canvas
      ..drawCircle(Offset(cx, 40), 9, cloud)
      ..drawCircle(Offset(cx + 10, 36), 11, cloud)
      ..drawCircle(Offset(cx + 21, 41), 8, cloud)
      ..restore()
      ..drawRRect(
        RRect.fromRectAndRadius(win, const Radius.circular(8)),
        Paint()
          ..color = _potDark.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      )
      ..drawLine(
        const Offset(198, 18),
        const Offset(198, 76),
        Paint()
          ..color = _potDark.withValues(alpha: 0.5)
          ..strokeWidth = 3,
      )
      // A shelf with three jars.
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(272, 66, 140, 6),
          const Radius.circular(3),
        ),
        Paint()..color = _cabinet,
      );
    const jars = <(double, Color, double)>[
      (284, Color(0xFFF2B91E), 26),
      (322, Color(0xFF8BC34A), 32),
      (362, Color(0xFFE5473C), 22),
    ];
    for (final (x, color, h) in jars) {
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, 66 - h, 26, h),
            const Radius.circular(6),
          ),
          Paint()..color = color.withValues(alpha: 0.85),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x + 3, 66 - h - 5, 20, 6),
            const Radius.circular(3),
          ),
          Paint()..color = _lid,
        );
    }
    // A ladle that sways on its hook.
    canvas
      ..save()
      ..translate(262, 22)
      ..rotate(worldBob(t, amplitude: 0.05))
      ..drawLine(
        Offset.zero,
        const Offset(0, 30),
        Paint()
          ..color = _panRim
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(0, 36), width: 14, height: 12),
        Paint()..color = _panRim,
      )
      ..restore();
  }

  void _flames(Canvas canvas, double cx, double width, double t, double seed) {
    final n = (width / 16).floor();
    for (var i = 0; i < n; i++) {
      final f = 0.55 + 0.45 * worldTwinkle(t * 2, phase: i * 0.31 + seed);
      final x = cx - width / 2 + 8 + i * (width - 16) / math.max(1, n - 1);
      canvas.drawPath(
        Path()
          ..moveTo(x, 197)
          ..quadraticBezierTo(x - 5, 189, x, 182 - (cooking ? 6 : 0) * f)
          ..quadraticBezierTo(x + 5, 189, x, 197),
        Paint()..color = _fire.withValues(alpha: cooking ? 0.95 : 0.7),
      );
    }
  }

  void _pan(Canvas canvas, double t, double r) {
    _flames(canvas, 205, 70, t, 0.1);
    final tossing = reaction == ChefReaction.toss;
    final lift = tossing ? math.sin(r * math.pi) * 62 : 0.0;
    final spin = tossing ? r * 2 * math.pi : 0.0;
    // The pan tips a little as he tosses.
    canvas
      ..save()
      ..translate(205, 186)
      ..rotate(tossing ? -0.18 * math.sin(r * math.pi) : 0)
      ..translate(-205, -186)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(124, 178, 44, 7),
          const Radius.circular(3.5),
        ),
        Paint()..color = _panDark,
      )
      ..drawPath(
        Path()
          ..moveTo(163, 176)
          ..lineTo(247, 176)
          ..lineTo(240, 194)
          ..lineTo(170, 194)
          ..close(),
        Paint()..color = _panDark,
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(205, 176), width: 88, height: 12),
        Paint()..color = _panRim,
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(205, 177), width: 78, height: 8),
        Paint()..color = const Color(0xFF23262B),
      );
    if (!tossing) _egg(canvas, 0, 0);
    canvas.restore();
    if (tossing) _egg(canvas, -lift, spin);
    // Sizzle: oil dots hop above the pan and fade.
    for (var i = 0; i < 6; i++) {
      final f = worldFall(t * 2, phase: i * 0.17);
      final x = 178 + i * 10.0 + math.sin(i * 2.3) * 3;
      canvas.drawCircle(
        Offset(x, 172 - f * 16),
        1.6,
        Paint()..color = const Color(0xFFFFE08A).withValues(alpha: 1 - f),
      );
    }
  }

  void _egg(Canvas canvas, double dy, double spin) {
    canvas
      ..save()
      ..translate(205, 176 + dy)
      ..rotate(spin)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: 44, height: 8),
        Paint()..color = Colors.white,
      )
      ..drawCircle(const Offset(0, -0.5), 4.5, Paint()..color = _fire)
      ..restore();
  }

  void _pot(Canvas canvas, double t, double r) {
    final popping = reaction == ChefReaction.pot;
    final glow = cooking ? 0.5 + 0.5 * worldTwinkle(t) : 0.35;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(280, 195), width: 150, height: 14),
      Paint()..color = _fire.withValues(alpha: glow * 0.5),
    );
    _flames(canvas, 280, 100, t, 0.5);
    _food(canvas, t);
    // The lid rattles a little (more while the chef thinks) and pops on a tap.
    final rattle = worldBob(
      t * (cooking ? 4 : 1),
      amplitude: cooking ? 3 : 1.5,
    );
    final pop = popping ? math.sin(r * math.pi) * 18 : 0.0;
    _steam(canvas, t, popping ? 1 + math.sin(r * math.pi) : 1);
    _bubbles(canvas, t, popping ? 1 + math.sin(r * math.pi) : 1);
    canvas
      ..save()
      ..translate(0, -2 + rattle - pop)
      ..drawOval(
        Rect.fromCenter(center: const Offset(280, 112), width: 150, height: 18),
        Paint()..color = _lid,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(269, 98, 22, 10),
          const Radius.circular(4),
        ),
        Paint()..color = _lid,
      )
      ..restore();
    final body = Path()
      ..moveTo(215, 118)
      ..lineTo(345, 118)
      ..lineTo(345, 158)
      ..arcToPoint(const Offset(305, 192), radius: const Radius.circular(36))
      ..lineTo(255, 192)
      ..arcToPoint(const Offset(215, 158), radius: const Radius.circular(36))
      ..close();
    canvas
      ..drawPath(
        body,
        Paint()
          ..shader = const LinearGradient(colors: <Color>[_potRed, _potDark])
              .createShader(const Rect.fromLTWH(215, 118, 130, 74)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(194, 128, 24, 11),
          const Radius.circular(5),
        ),
        Paint()..color = _lid,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(342, 128, 24, 11),
          const Radius.circular(5),
        ),
        Paint()..color = _lid,
      )
      ..drawLine(
        const Offset(232, 136),
        const Offset(258, 136),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.35)
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      );
  }

  void _bubbles(Canvas canvas, double t, double k) {
    for (var i = 0; i < 4; i++) {
      final f = worldFall(t * 2, phase: i * 0.25);
      final x = 236 + i * 26.0 + math.sin(i * 1.7) * 5;
      canvas.drawCircle(
        Offset(x, 116 - f * 12 * k),
        (2.5 + i % 2 * 1.5) * (0.6 + f * 0.6) * k,
        Paint()
          ..color = Colors.white.withValues(alpha: (1 - f) * 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  void _food(Canvas canvas, double t) {
    for (var i = 0; i < _foods.length; i++) {
      final f = worldFall(t, phase: i * 0.2);
      final (color, r) = _foods[i];
      canvas.drawCircle(
        Offset(250 + i * 16.0, 24 + f * 80),
        r,
        Paint()..color = color.withValues(alpha: 1 - f * f),
      );
    }
  }

  void _steam(Canvas canvas, double t, double k) {
    for (var i = 0; i < 3; i++) {
      final p = worldFall(t, phase: i * 0.33);
      final x = 256 + i * 24.0;
      final y = 100 - p * 46 * k;
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x - 9, y - 10, x, y - 20),
        Paint()
          ..color = const Color(0xFFB9BDB6).withValues(alpha: 1 - p)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  // Little stars round his toque while he reacts.
  void _sparkles(Canvas canvas, double r) {
    final a = math.sin(r * math.pi);
    for (var i = 0; i < 3; i++) {
      final ang = r * 2 + i * 2.1;
      final c = Offset(66 + math.cos(ang) * 50, 52 + math.sin(ang) * 18);
      final s = 4 + 3 * a;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - s)
          ..lineTo(c.dx + s * 0.3, c.dy - s * 0.3)
          ..lineTo(c.dx + s, c.dy)
          ..lineTo(c.dx + s * 0.3, c.dy + s * 0.3)
          ..lineTo(c.dx, c.dy + s)
          ..lineTo(c.dx - s * 0.3, c.dy + s * 0.3)
          ..lineTo(c.dx - s, c.dy)
          ..lineTo(c.dx - s * 0.3, c.dy - s * 0.3)
          ..close(),
        Paint()..color = const Color(0xFFFFC53D).withValues(alpha: a),
      );
    }
  }

  @override
  bool shouldRepaint(ChefWorldScene old) =>
      old.cooking != cooking || old.reaction != reaction || old.hour != hour;
}

/// Zado's apron, drawn over his body (the toque is his outfit).
class _ApronPainter extends CustomPainter {
  new(this.loop) : super(repaint: loop);

  final Animation<double> loop;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sway = worldBob(loop.value, amplitude: h * 0.006);
    final cream = Paint()..color = const Color(0xFFFFFBF2);
    final edge = Paint()
      ..color = _potRed.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.02;
    final bib = Path()
      ..moveTo(w * 0.34, h * 0.70 + sway)
      ..lineTo(w * 0.66, h * 0.70 + sway)
      ..lineTo(w * 0.72, h * 0.96 + sway)
      ..quadraticBezierTo(w * 0.5, h * 1.0 + sway, w * 0.28, h * 0.96 + sway)
      ..close();
    canvas
      ..drawPath(bib, cream)
      ..drawPath(bib, edge)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.42, h * 0.82 + sway, w * 0.16, h * 0.08),
          Radius.circular(w * 0.03),
        ),
        Paint()..color = _potRed.withValues(alpha: 0.2),
      );
  }

  @override
  bool shouldRepaint(_ApronPainter old) => false;
}

/// The chef world's first screen: the kitchen, Zado in it, and the line he
/// says when poked. A stage for `ZadWorldScaffold.stage`.
class ChefKitchenStage extends ConsumerStatefulWidget {
  /// Creates the stage. [cooking] is whether an answer is being cooked;
  /// [mood] is Zado's resting mood.
  const new({required this.cooking, required this.mood, this.hour, super.key});

  /// The hour that lights the room; the clock's when null.
  final int? hour;

  /// Whether the chef is thinking.
  final bool cooking;

  /// His resting pose.
  final CompanionState mood;

  @override
  ConsumerState<ChefKitchenStage> createState() => _ChefKitchenStageState();
}

class _ChefKitchenStageState extends ConsumerState<ChefKitchenStage>
    with TickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6400),
  );
  late final AnimationController _react = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  Timer? _lineTimer;
  ChefReaction _reaction = ChefReaction.none;
  String? _said;
  int _blink = 0;
  int _pokes = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _loop
        ..stop()
        ..value = 0.25;
      _react.stop();
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _lineTimer?.cancel();
    _loop.dispose();
    _react.dispose();
    super.dispose();
  }

  void _poke(ChefReaction kind) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final l = context.l10n;
    setState(() {
      _reaction = kind;
      _blink++;
      _said = switch (kind) {
        ChefReaction.toss => l.chefSceneToss,
        ChefReaction.taste => l.chefSceneTaste,
        ChefReaction.pot => l.chefScenePot,
        ChefReaction.none => null,
      };
    });
    if (!still) _react.forward(from: 0);
    _lineTimer?.cancel();
    _lineTimer = Timer(const Duration(milliseconds: 3200), () {
      if (!mounted) return;
      setState(() {
        _said = null;
        _reaction = ChefReaction.none;
      });
    });
  }

  void _pokeZado() {
    _pokes++;
    _poke(_pokes.isOdd ? ChefReaction.toss : ChefReaction.taste);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final l = context.l10n;
    final look = (ref.watch(companionLookProvider) ?? const CompanionLook())
        .copyWith(outfit: CompanionOutfit.chefHat);
    const zadoBox = Rect.fromLTWH(8, 64, 124, 124);
    return LayoutBuilder(
      builder: (context, c) {
        final s = c.maxWidth / kWorldSceneSize.width;
        final reacting = _reaction != ChefReaction.none;
        return Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: c.maxWidth,
            height: kWorldSceneSize.height * s,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: ScaledScene(
                          ChefWorldScene(
                            _loop,
                            cooking: widget.cooking,
                            react: _react,
                            reaction: _reaction,
                            hour: widget.hour ?? DateTime.now().hour,
                          ),
                          s,
                        ),
                      ),
                    ),
                  ),
                ),
                // The pot: a tap pops its lid.
                Positioned.fromRect(
                  rect: Rect.fromLTWH(
                    kChefPotBox.left * s,
                    kChefPotBox.top * s,
                    kChefPotBox.width * s,
                    kChefPotBox.height * s,
                  ),
                  child: Semantics(
                    button: true,
                    label: l.chefScenePotLabel,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _poke(ChefReaction.pot),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                Positioned(
                  left: zadoBox.left * s,
                  top: zadoBox.top * s,
                  width: zadoBox.width * s,
                  height: zadoBox.height * s,
                  child: Semantics(
                    button: true,
                    label: l.chefSceneZadoLabel,
                    excludeSemantics: true,
                    onTap: _pokeZado,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Positioned.fill(
                          child: CompanionOrb(
                            look: look,
                            state: reacting && _reaction != ChefReaction.pot
                                ? CompanionState.celebrating
                                : widget.mood,
                            size: zadoBox.width * s,
                            animated: !still,
                            blinkTrigger: _blink,
                            onTap: _pokeZado,
                          ),
                        ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(painter: _ApronPainter(_loop)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_said != null)
                  Positioned(
                    left: 96 * s,
                    top: 8 * s,
                    width: 190 * s,
                    child: Directionality(
                      textDirection: Directionality.of(context),
                      child: DecoratedBox(
                        key: const ValueKey<String>('chef-line'),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: ZadWorldColors.chef.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(ZadSpacing.sm),
                          child: Text(
                            _said!,
                            style: ZadType.labelMedium.copyWith(
                              color: ZadColors.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
