/// One cooking step as a scene: a drawn kitchen, Zado in his toque doing the
/// step, the thing he works on moving, and the dish he is making in the
/// corner. All painted here; the only photograph is the recipe's own video
/// cover. Under reduced motion it is one still frame.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/domain/step_scene.dart';
import 'package:zad/features/recipes/presentation/chef_dish_plate.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// The scene of [action], moving with [loop] (0..1, repeating).
class CookScene extends ConsumerWidget {
  /// Creates the scene.
  const new({
    required this.action,
    required this.loop,
    required this.recipeName,
    this.sourceUrl,
    super.key,
  });

  /// What the step is doing.
  final CookAction action;

  /// The cook-along's shared loop.
  final Animation<double> loop;

  /// The dish.
  final String recipeName;

  /// The recipe's own video, if it came from one.
  final String? sourceUrl;

  /// The scene's height.
  static const double height = 168;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final look = (ref.watch(companionLookProvider) ?? const CompanionLook())
        .copyWith(outfit: CompanionOutfit.chefHat);
    final label = switch (action) {
      CookAction.wash => l.chefSceneWash,
      CookAction.chop => l.chefSceneChop,
      CookAction.knead => l.chefSceneKnead,
      CookAction.stir => l.chefSceneStir,
      CookAction.pour => l.chefScenePour,
      CookAction.fry => l.chefSceneFry,
      CookAction.boil => l.chefSceneBoil,
      CookAction.bake => l.chefSceneBake,
      CookAction.rest => l.chefSceneRest,
      CookAction.serve => l.chefSceneServe,
      CookAction.other => l.chefSceneOther,
    };
    final plate = ChefDishPlate(kind: dishKindFor(recipeName), size: 52);
    final cover = sourceCover(sourceUrl);
    return Semantics(
      container: true,
      label: '$label — $recipeName',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: height,
          width: double.infinity,
          // The kitchen is drawn left to right whatever the language.
          child: Stack(
            textDirection: TextDirection.ltr,
            children: <Widget>[
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(painter: CookScenePainter(action, loop)),
                ),
              ),
              Positioned(
                left: 12,
                bottom: 20,
                child: AnimatedBuilder(
                  animation: loop,
                  builder: (context, child) {
                    final (dx, dy, turn) = zadoPose(action, loop.value);
                    return Transform.translate(
                      offset: Offset(dx, dy),
                      child: Transform.rotate(angle: turn, child: child),
                    );
                  },
                  child: CompanionOrb(
                    look: look,
                    state: action == CookAction.serve
                        ? CompanionState.celebrating
                        : CompanionState.happy,
                    animated: !still,
                  ),
                ),
              ),
              Positioned(
                right: ZadSpacing.sm,
                top: ZadSpacing.sm,
                child: SizedBox.square(
                  dimension: 56,
                  child: ClipOval(
                    child: ColoredBox(
                      color: Colors.white,
                      child: cover == null
                          ? Center(child: plate)
                          : ZadNetworkImage(
                              cover,
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              fallback: Center(child: plate),
                            ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: ZadSpacing.sm,
                top: ZadSpacing.sm,
                right: 72,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DecoratedBox(
                    decoration: const ShapeDecoration(
                      color: Colors.white,
                      shape: StadiumBorder(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ZadSpacing.md,
                        vertical: 2,
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: Directionality.of(context),
                        style: ZadType.labelMedium.copyWith(
                          color: ZadWorldColors.chef,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Zado's shift and lean at [t] while doing [action]: he moves with the work.
@visibleForTesting
(double, double, double) zadoPose(CookAction action, double t) {
  final a = t * 2 * math.pi;
  return switch (action) {
    CookAction.chop => (6, -math.sin(a * 2).abs() * 8, 0.10),
    CookAction.knead => (8, math.sin(a * 2) * 5, 0.12),
    CookAction.stir => (6 + math.cos(a) * 6, math.sin(a) * 3, 0.08),
    CookAction.pour => (8, 0, 0.06 + math.sin(a) * 0.14),
    CookAction.fry => (4, -math.sin(a * 2).abs() * 6, math.sin(a * 2) * 0.08),
    CookAction.wash => (4 + math.sin(a * 3) * 4, 0, 0.08),
    CookAction.serve => (6, -math.sin(a).abs() * 12, 0),
    CookAction.rest => (0, math.sin(a) * 2, -0.12),
    CookAction.boil ||
    CookAction.bake ||
    CookAction.other => (0, math.sin(a) * 3, 0.04),
  };
}

const Color _wall = Color(0xFFFFF3E3);
const Color _tile = Color(0xFFF6E4CC);
const Color _counter = Color(0xFFC9B493);
const Color _steel = Color(0xFF8E959E);
const Color _dark = Color(0xFF3B3F46);
const Color _wood = Color(0xFFC9955C);
const Color _red = Color(0xFFE5473C);
const Color _orange = Color(0xFFFFA23A);
const Color _green = Color(0xFF7DBB4B);
const Color _water = Color(0xFF6FB7E8);
const Color _dough = Color(0xFFF0D9A8);

/// The kitchen and the thing being worked on. The work sits in a 160x112 box
/// at the bottom right, beside Zado.
class CookScenePainter extends CustomPainter {
  /// Creates the painter.
  new(this.action, this.loop) : super(repaint: loop);

  /// What is drawn.
  final CookAction action;

  /// 0..1, repeating.
  final Animation<double> loop;

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    canvas.drawRect(Offset.zero & size, Paint()..color = _wall);
    final grid = Paint()
      ..color = _tile
      ..strokeWidth = 2;
    for (var x = 0.0; x < size.width; x += 36) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height - 30), grid);
    }
    for (var y = 24.0; y < size.height - 30; y += 36) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - 30, size.width, 30),
      Paint()..color = _counter,
    );
    final s = math.min((size.width - 112) / 160, (size.height - 24) / 112);
    if (s <= 0) return;
    canvas
      ..translate(
        112 + (size.width - 112 - 160 * s) / 2,
        size.height - 14 - 100 * s,
      )
      ..scale(s);
    switch (action) {
      case CookAction.wash:
        _wash(canvas, t);
      case CookAction.chop:
        _chop(canvas, t);
      case CookAction.knead:
        _knead(canvas, t);
      case CookAction.stir:
        _stir(canvas, t);
      case CookAction.pour:
        _pour(canvas, t);
      case CookAction.fry:
        _fry(canvas, t);
      case CookAction.boil:
        _boil(canvas, t);
      case CookAction.bake:
        _bake(canvas, t);
      case CookAction.rest:
        _rest(canvas, t);
      case CookAction.serve:
        _serve(canvas, t);
      case CookAction.other:
        _other(canvas, t);
    }
  }

  void _bar(Canvas canvas, Rect r, double radius, Color color) =>
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(radius)),
        Paint()..color = color,
      );

  void _oval(Canvas canvas, Offset c, double w, double h, Color color) =>
      canvas.drawOval(
        Rect.fromCenter(center: c, width: w, height: h),
        Paint()..color = color,
      );

  void _bowl(Canvas canvas, Color color, Color inside) {
    canvas.drawPath(
      Path()
        ..moveTo(32, 62)
        ..lineTo(128, 62)
        ..quadraticBezierTo(124, 100, 80, 100)
        ..quadraticBezierTo(36, 100, 32, 62)
        ..close(),
      Paint()..color = color,
    );
    _oval(canvas, const Offset(80, 62), 96, 18, inside);
  }

  void _flames(Canvas canvas, double t) {
    for (var i = 0; i < 5; i++) {
      final h = 8 + 5 * math.sin(t * 8 * math.pi + i * 1.7).abs();
      final x = 56.0 + i * 12;
      canvas.drawPath(
        Path()
          ..moveTo(x - 5, 104)
          ..quadraticBezierTo(x - 3, 104 - h, x, 104 - h - 3)
          ..quadraticBezierTo(x + 3, 104 - h, x + 5, 104)
          ..close(),
        Paint()..color = i.isEven ? _orange : _red,
      );
    }
  }

  void _wash(Canvas canvas, double t) {
    _bar(canvas, const Rect.fromLTWH(104, 8, 10, 40), 4, _steel);
    _bar(canvas, const Rect.fromLTWH(68, 8, 46, 10), 4, _steel);
    for (var i = 0; i < 6; i++) {
      final p = (t * 2 + i / 6) % 1;
      _oval(canvas, Offset(70 + (i % 3) * 5.0, 20 + p * 46), 4, 8, _water);
    }
    _bowl(canvas, _steel, _water);
    _oval(canvas, const Offset(66, 62), 22, 16, _red);
    _oval(canvas, const Offset(94, 62), 26, 12, _green);
  }

  void _chop(Canvas canvas, double t) {
    _bar(canvas, const Rect.fromLTWH(20, 80, 120, 20), 8, _wood);
    for (var i = 0; i < 4; i++) {
      _oval(canvas, Offset(46 + i * 17.0, 74), 12, 8, _orange);
    }
    // The knife comes down twice a loop.
    final down = (math.sin(t * 4 * math.pi) + 1) / 2;
    canvas
      ..save()
      ..translate(102, 38 + down * 28)
      ..rotate(0.12);
    _bar(canvas, const Rect.fromLTWH(-4, -34, 8, 26), 4, _dark);
    canvas
      ..drawPath(
        Path()
          ..moveTo(-9, -8)
          ..lineTo(9, -8)
          ..lineTo(9, 28)
          ..lineTo(-9, 12)
          ..close(),
        Paint()..color = _steel,
      )
      ..restore();
  }

  void _knead(Canvas canvas, double t) {
    final press = math.sin(t * 4 * math.pi).abs();
    _bar(canvas, const Rect.fromLTWH(20, 88, 120, 12), 6, _wood);
    _oval(
      canvas,
      Offset(80, 78 + press * 5),
      60 + press * 26,
      30 - press * 10,
      _dough,
    );
    for (final x in const <double>[66, 96]) {
      _oval(canvas, Offset(x, 48 + press * 24), 22, 18, _green);
    }
  }

  void _stir(Canvas canvas, double t) {
    final a = t * 2 * math.pi;
    _bowl(canvas, _red, const Color(0xFFFFE1A8));
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(80, 62), width: 60, height: 10),
      a,
      math.pi * 1.3,
      false,
      Paint()
        ..color = _orange
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    final spoon = Offset(80 + math.cos(a) * 24, 62 + math.sin(a) * 4);
    canvas.drawLine(
      spoon,
      spoon + const Offset(24, -44),
      Paint()
        ..color = _wood
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
  }

  void _pour(Canvas canvas, double t) {
    canvas
      ..save()
      ..translate(112, 28)
      ..rotate(-0.8);
    _bar(canvas, const Rect.fromLTWH(-18, -18, 36, 36), 8, _water);
    canvas.restore();
    for (var i = 0; i < 6; i++) {
      final p = (t * 3 + i / 6) % 1;
      _oval(canvas, Offset(92 - p * 12, 34 + p * 28), 6, 8, _orange);
    }
    _bowl(canvas, _red, const Color(0xFFFFE1A8));
  }

  void _fry(Canvas canvas, double t) {
    _flames(canvas, t);
    _bar(canvas, const Rect.fromLTWH(34, 78, 88, 16), 8, _dark);
    _bar(canvas, const Rect.fromLTWH(116, 80, 40, 8), 4, _dark);
    for (var i = 0; i < 4; i++) {
      final hop = math.sin((t * 2 + i / 4) * 2 * math.pi).abs();
      canvas
        ..save()
        ..translate(52 + i * 18.0, 74 - hop * 28)
        ..rotate(hop * 2 + i);
      _bar(canvas, const Rect.fromLTWH(-7, -5, 14, 10), 3, _orange);
      canvas.restore();
    }
  }

  void _boil(Canvas canvas, double t) {
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1;
      final x = 60.0 + i * 20;
      canvas.drawPath(
        Path()
          ..moveTo(x, 40 - p * 28)
          ..quadraticBezierTo(x - 7, 32 - p * 28, x, 24 - p * 28),
        Paint()
          ..color = _steel.withValues(alpha: 1 - p)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
    _flames(canvas, t);
    _bar(canvas, const Rect.fromLTWH(36, 46, 88, 48), 16, _red);
    _bar(canvas, const Rect.fromLTWH(26, 56, 108, 8), 4, _red);
    for (var i = 0; i < 4; i++) {
      final p = (t * 2 + i / 4) % 1;
      canvas.drawCircle(
        Offset(56 + i * 16.0, 48 - p * 8),
        2 + p * 3,
        Paint()
          ..color = _water.withValues(alpha: 1 - p)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  void _bake(Canvas canvas, double t) {
    final glow = 0.55 + 0.25 * math.sin(t * 2 * math.pi);
    _bar(canvas, const Rect.fromLTWH(30, 22, 100, 78), 12, _steel);
    _bar(
      canvas,
      const Rect.fromLTWH(42, 44, 76, 46),
      8,
      _orange.withValues(alpha: glow),
    );
    // The loaf rises and falls a little.
    final rise = 1 + 0.12 * math.sin(t * 2 * math.pi);
    _oval(
      canvas,
      Offset(80, 84 - 9 * rise),
      44,
      22 * rise,
      const Color(0xFFD9923B),
    );
    for (final x in const <double>[44, 60, 76, 92, 108]) {
      canvas.drawCircle(
        Offset(x, 32),
        3,
        Paint()..color = _orange.withValues(alpha: 0.5 + 0.4 * glow),
      );
    }
  }

  void _rest(Canvas canvas, double t) {
    const c = Offset(80, 60);
    final hand = Paint()
      ..color = _dark
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final a = t * 2 * math.pi - math.pi / 2;
    canvas
      ..drawCircle(c, 36, Paint()..color = _red)
      ..drawCircle(c, 29, Paint()..color = Colors.white)
      ..drawLine(c, c + Offset(math.cos(a) * 22, math.sin(a) * 22), hand)
      ..drawLine(c, c + const Offset(14, 0), hand);
  }

  void _serve(Canvas canvas, double t) {
    _oval(canvas, const Offset(80, 84), 110, 30, Colors.white);
    _oval(canvas, const Offset(80, 80), 74, 24, _orange);
    _oval(canvas, const Offset(68, 74), 24, 14, _red);
    _oval(canvas, const Offset(94, 76), 22, 12, _green);
    for (var i = 0; i < 5; i++) {
      final p = (t + i / 5) % 1;
      canvas.drawCircle(
        Offset(40 + i * 20.0, 56 - p * 30),
        2 + 3 * math.sin(p * math.pi),
        Paint()..color = const Color(0xFFFFC53D).withValues(alpha: 1 - p),
      );
    }
  }

  void _other(Canvas canvas, double t) {
    final bob = math.sin(t * 2 * math.pi) * 4;
    _bar(canvas, const Rect.fromLTWH(20, 86, 120, 14), 7, _wood);
    _bowl(canvas, _steel, _tile);
    canvas.drawLine(
      Offset(112, 40 + bob),
      Offset(94, 62 + bob),
      Paint()
        ..color = _wood
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
    _oval(canvas, Offset(94, 62 + bob), 16, 10, _wood);
  }

  @override
  bool shouldRepaint(CookScenePainter old) => old.action != action;
}
