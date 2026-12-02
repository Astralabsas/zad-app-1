/// A painted plate for a dish the server has no picture of.
///
/// Seven kinds (rice, grilled, stew, pasta, salad, dessert, soup), each drawn
/// with the same light from the top left, the same white plate and the same
/// soft shadow, so a list of them reads as one set. The kind is chosen from
/// the dish's name for display only; nothing is stored on it.
///
/// When the server does have a picture, [ChefDishPicture] frames it with the
/// same warm backdrop and a vignette instead. Nothing is fetched from
/// anywhere else.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/features/recipes/domain/recipe.dart';

/// What a plate shows.
enum DishKind {
  /// Rice, koshari, biryani.
  rice,

  /// Grilled meat, chicken, fish.
  grilled,

  /// Stews and stuffed vegetables.
  stew,

  /// Pasta.
  pasta,

  /// Salad.
  salad,

  /// Sweets.
  dessert,

  /// Soup.
  soup,
}

/// Picks the plate from the dish's name. Display only.
// l10n: data-begin
DishKind dishKindFor(String name) {
  bool has(List<String> words) => words.any(name.contains);
  if (has(const <String>['شوربة', 'حساء', 'عدس', 'مرق'])) return DishKind.soup;
  if (has(const <String>['سلطة', 'تبولة', 'فتوش'])) return DishKind.salad;
  if (has(const <String>[
    'حلو',
    'كيك',
    'بسبوسة',
    'كنافة',
    'أم علي',
    'بودينج',
    'مهلبية',
    'بسكويت',
  ])) {
    return DishKind.dessert;
  }
  if (has(const <String>['مكرونة', 'باستا', 'اسباغيتي', 'لازانيا'])) {
    return DishKind.pasta;
  }
  if (has(const <String>['أرز', 'رز', 'كشري', 'مجدرة', 'برياني'])) {
    return DishKind.rice;
  }
  if (has(const <String>[
    'مشوي',
    'مشوية',
    'كفتة',
    'كباب',
    'دجاج',
    'فراخ',
    'لحم',
    'سمك',
    'تونة',
    'ستيك',
    'شاورما',
  ])) {
    return DishKind.grilled;
  }
  return DishKind.stew;
}
// l10n: data-end

// One light for every plate: from the top left.
const Color _rim = Color(0xFFFFFFFF);
const Color _rimShade = Color(0xFFE8DED0);
const Color _well = Color(0xFFFBF6EE);
const Color _ink = Color(0xFF3A2A1E);

const Map<DishKind, (Color, Color)> _backdrop = <DishKind, (Color, Color)>{
  DishKind.rice: (Color(0xFFFFC46B), Color(0xFFFF8E4A)),
  DishKind.grilled: (Color(0xFFFF9A5C), Color(0xFFE5573C)),
  DishKind.stew: (Color(0xFFFFA24A), Color(0xFFD9602E)),
  DishKind.pasta: (Color(0xFFFFD36B), Color(0xFFF0883E)),
  DishKind.salad: (Color(0xFFB7DB6A), Color(0xFF5FA24A)),
  DishKind.dessert: (Color(0xFFFFB3A1), Color(0xFFE5748E)),
  DishKind.soup: (Color(0xFFFFB86B), Color(0xFFE5703A)),
};

/// Paints one plate in a 100 by 100 design box, scaled to whatever it gets.
class DishPlatePainter extends CustomPainter {
  /// Creates the painter for [kind].
  const new(this.kind);

  /// What is on the plate.
  final DishKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) / 100;
    canvas
      ..translate((size.width - 100 * s) / 2, (size.height - 100 * s) / 2)
      ..scale(s)
      // Soft shadow under the plate, pushed away from the light.
      ..drawOval(
      Rect.fromCenter(center: const Offset(53, 82), width: 84, height: 16),
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    const c = Offset(50, 56);
    // The plate seen from a little above: a squashed disc.
    final plate = Rect.fromCenter(center: c, width: 88, height: 60);
    canvas
      ..drawOval(
        plate,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.4, -0.6),
            radius: 1.1,
            colors: <Color>[_rim, _rimShade],
          ).createShader(plate),
      )
      ..drawOval(
        Rect.fromCenter(center: c, width: 70, height: 46),
        Paint()..color = _well,
      );
    switch (kind) {
      case DishKind.rice:
        _rice(canvas, c);
      case DishKind.grilled:
        _grilled(canvas, c);
      case DishKind.stew:
        _stew(canvas, c);
      case DishKind.pasta:
        _pasta(canvas, c);
      case DishKind.salad:
        _salad(canvas, c);
      case DishKind.dessert:
        _dessert(canvas, c);
      case DishKind.soup:
        _soup(canvas, c);
    }
    // The shared highlight: the plate's lit rim.
    canvas.drawArc(
      plate.deflate(2),
      math.pi * 1.05,
      math.pi * 0.55,
      false,
      Paint()
        ..color = const Color(0xAAFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  void _blob(Canvas canvas, Offset c, double w, double h, Color color) {
    final r = Rect.fromCenter(center: c, width: w, height: h);
    canvas
      ..drawOval(r, Paint()..color = color)
      ..drawOval(
        Rect.fromCenter(
          center: c + Offset(-w * 0.12, -h * 0.2),
          width: w * 0.55,
          height: h * 0.45,
        ),
        Paint()..color = const Color(0x55FFFFFF),
      );
  }

  void _rice(Canvas canvas, Offset c) {
    _blob(canvas, c + const Offset(0, 2), 46, 28, const Color(0xFFFFF4D6));
    _blob(canvas, c + const Offset(-4, -4), 32, 20, const Color(0xFFFFFBEB));
    final grain = Paint()..color = const Color(0xFFE9D6A8);
    for (var i = 0; i < 14; i++) {
      final a = i * 2.4;
      canvas.drawOval(
        Rect.fromCenter(
          center: c +
              Offset(math.cos(a) * (6 + i % 5 * 3), math.sin(a) * 6 - 4),
          width: 4,
          height: 1.8,
        ),
        grain,
      );
    }
    // Peas and a carrot dice on top.
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        c + Offset(-10 + i * 6.0, -6 + (i.isEven ? 3 : -2)),
        2,
        Paint()..color = const Color(0xFF6FBF4A),
      );
    }
    for (var i = 0; i < 3; i++) {
      canvas.drawRect(
        Rect.fromCenter(
          center: c + Offset(-6 + i * 8.0, 4 - i % 2 * 3),
          width: 3.4,
          height: 3.4,
        ),
        Paint()..color = const Color(0xFFFF8A2B),
      );
    }
  }

  void _grilled(Canvas canvas, Offset c) {
    for (final (dx, dy, rot) in const <(double, double, double)>[
      (-7.0, 2.0, -0.25),
      (8.0, -3.0, 0.18),
    ]) {
      canvas
        ..save()
        ..translate(c.dx + dx, c.dy + dy)
        ..rotate(rot);
      final body = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 30, height: 15),
        const Radius.circular(7),
      );
      canvas
        ..drawRRect(body, Paint()..color = const Color(0xFFB5622F))
        ..drawRRect(
          body.deflate(2),
          Paint()..color = const Color(0xFFD98348),
        );
      final mark = Paint()
        ..color = _ink.withValues(alpha: 0.55)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (var i = -2; i <= 2; i++) {
        canvas.drawLine(Offset(i * 5.0 - 2, -4), Offset(i * 5.0 + 2, 4), mark);
      }
      canvas.restore();
    }
    // A lemon wedge and a tomato.
    canvas
      ..drawArc(
        Rect.fromCenter(
          center: c + const Offset(24, 6),
          width: 14,
          height: 14,
        ),
        0,
        math.pi,
        true,
        Paint()..color = const Color(0xFFFFD84A),
      )
      ..drawCircle(
        c + const Offset(-22, -6),
        5,
        Paint()..color = const Color(0xFFE5473C),
      )
      ..drawCircle(
        c + const Offset(-23.5, -7.5),
        1.6,
        Paint()..color = const Color(0x88FFFFFF),
      );
  }

  void _stew(Canvas canvas, Offset c) {
    _blob(canvas, c + const Offset(0, 1), 52, 32, const Color(0xFFB8421F));
    _blob(canvas, c + const Offset(0, 1), 42, 24, const Color(0xFFD0562A));
    final chunk = Paint()..color = const Color(0xFF8A3B1A);
    for (var i = 0; i < 5; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: c + Offset(-14 + i * 7.0, -3 + (i.isEven ? 4 : -1)),
            width: 7,
            height: 6,
          ),
          const Radius.circular(2),
        ),
        chunk,
      );
    }
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(
        c + Offset(-10 + i * 7.0, 5 - i % 2 * 5),
        1.8,
        Paint()..color = const Color(0xFFF2B91E),
      );
    }
    // Parsley on top.
    final leaf = Paint()..color = const Color(0xFF4F9A3E);
    for (var i = 0; i < 4; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: c + Offset(4 + i * 3.0, -8 + i % 2 * 2),
          width: 5,
          height: 2.6,
        ),
        leaf,
      );
    }
  }

  void _pasta(Canvas canvas, Offset c) {
    _blob(canvas, c + const Offset(0, 2), 46, 28, const Color(0xFFF6C65A));
    final strand = Paint()
      ..color = const Color(0xFFE6A83A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      canvas.drawArc(
        Rect.fromCenter(
          center: c + Offset(0, 2 - i * 1.5),
          width: 40 - i * 8,
          height: 22 - i * 4,
        ),
        0.3 * i,
        math.pi * 1.5,
        false,
        strand,
      );
    }
    // Sauce, with a basil leaf.
    canvas
      ..drawOval(
        Rect.fromCenter(center: c + const Offset(0, -3), width: 20, height: 10),
        Paint()..color = const Color(0xFFD8402F),
      )
      ..drawOval(
        Rect.fromCenter(center: c + const Offset(-3, -6), width: 7, height: 3),
        Paint()..color = const Color(0xFF4F9A3E),
      );
  }

  void _salad(Canvas canvas, Offset c) {
    final greens = <Color>[
      const Color(0xFF6FBF4A),
      const Color(0xFF4F9A3E),
      const Color(0xFF8BD05A),
    ];
    for (var i = 0; i < 9; i++) {
      final a = i * 0.7;
      _blob(
        canvas,
        c + Offset(math.cos(a) * 14, math.sin(a) * 7 - 1),
        16,
        8,
        greens[i % 3],
      );
    }
    for (var i = 0; i < 4; i++) {
      final p = c + Offset(-12 + i * 8.0, -3 + (i.isEven ? 4 : -2));
      canvas
        ..drawCircle(p, 4.2, Paint()..color = const Color(0xFFE5473C))
        ..drawCircle(p, 2.2, Paint()..color = const Color(0xFFFF7A5C));
    }
    for (var i = 0; i < 3; i++) {
      final p = c + Offset(-6 + i * 9.0, 5 - i % 2 * 6);
      canvas
        ..drawCircle(p, 3.6, Paint()..color = const Color(0xFFCFE8A0))
        ..drawCircle(p, 2.2, Paint()..color = const Color(0xFFEAF6CC));
    }
  }

  void _dessert(Canvas canvas, Offset c) {
    // A slice of cake: sponge, cream, a cherry.
    final top = c + const Offset(0, -4);
    final slice = Path()
      ..moveTo(top.dx - 20, top.dy + 8)
      ..lineTo(top.dx + 18, top.dy)
      ..lineTo(top.dx + 18, top.dy + 12)
      ..lineTo(top.dx - 20, top.dy + 20)
      ..close();
    canvas
      ..drawPath(slice, Paint()..color = const Color(0xFFE0A15A))
      ..drawPath(
        Path()
          ..moveTo(top.dx - 20, top.dy + 8)
          ..lineTo(top.dx + 18, top.dy)
          ..lineTo(top.dx + 18, top.dy + 4)
          ..lineTo(top.dx - 20, top.dy + 12)
          ..close(),
        Paint()..color = const Color(0xFFFFF1F3),
      )
      ..drawPath(
        Path()
          ..moveTo(top.dx - 20, top.dy + 8)
          ..lineTo(top.dx + 18, top.dy)
          ..lineTo(top.dx + 4, top.dy - 10)
          ..close(),
        Paint()..color = const Color(0xFFFFB3C1),
      )
      ..drawCircle(
        top + const Offset(6, -9),
        4,
        Paint()..color = const Color(0xFFD7263D),
      )
      ..drawCircle(
        top + const Offset(5, -10.4),
        1.3,
        Paint()..color = const Color(0x99FFFFFF),
      );
  }

  void _soup(Canvas canvas, Offset c) {
    final bowl = Rect.fromCenter(center: c, width: 52, height: 34);
    canvas
      ..drawOval(
        bowl,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFE2D6C4)],
          ).createShader(bowl),
      )
      ..drawOval(
        Rect.fromCenter(center: c, width: 44, height: 27),
        Paint()..color = const Color(0xFFF0A23A),
      )
      ..drawOval(
        Rect.fromCenter(center: c + const Offset(-4, -3), width: 22, height: 9),
        Paint()..color = const Color(0x55FFFFFF),
      );
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(
        c + Offset(-8 + i * 6.0, 2 - i % 2 * 4),
        2,
        Paint()..color = const Color(0xFF4F9A3E),
      );
    }
    // Two curls of steam.
    final steam = Paint()
      ..color = const Color(0x88FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (final dx in const <double>[-6, 6]) {
      canvas.drawPath(
        Path()
          ..moveTo(c.dx + dx, c.dy - 14)
          ..quadraticBezierTo(c.dx + dx - 5, c.dy - 20, c.dx + dx, c.dy - 26),
        steam,
      );
    }
  }

  @override
  bool shouldRepaint(DishPlatePainter old) => old.kind != kind;
}

/// A plate of [kind] at [size].
class ChefDishPlate extends StatelessWidget {
  /// Creates the plate.
  const new({required this.kind, this.size = 96, super.key});

  /// What is on it.
  final DishKind kind;

  /// Width and height.
  final double size;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(size),
      painter: DishPlatePainter(kind),
    ),
  );
}

/// The card's picture: the server's photograph in a warm frame, or the
/// painted plate on the same warm backdrop. Fills what it is given.
class ChefDishPicture extends StatelessWidget {
  /// Creates the picture for [recipe].
  const new({required this.recipe, super.key});

  /// The dish.
  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final kind = dishKindFor(recipe.name);
    final (a, b) = _backdrop[kind]!;
    final backdrop = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[a, b],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final side = math.min(c.maxWidth, c.maxHeight);
          return Stack(
            alignment: Alignment.center,
            children: <Widget>[
              // The light: a pool at the top left.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-0.7, -0.9),
                      radius: 1.1,
                      colors: <Color>[
                        Colors.white.withValues(alpha: 0.38),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              ChefDishPlate(kind: kind, size: side * 0.92),
            ],
          );
        },
      ),
    );
    final url = recipe.imageUrl ?? recipe.thumbUrl;
    if (url == null) return backdrop;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ZadNetworkImage(url, fit: BoxFit.cover, fallback: backdrop),
        // Vignette so the chips on top stay readable, and one warm hairline
        // frame so every photo sits in the chef's colour.
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Colors.black.withValues(alpha: 0.28),
                  Colors.black.withValues(alpha: 0),
                  Colors.black.withValues(alpha: 0.18),
                ],
                stops: const <double>[0, 0.45, 1],
              ),
              border: Border.all(
                color: ZadWorldColors.chef.withValues(alpha: 0.5),
                width: 3,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
