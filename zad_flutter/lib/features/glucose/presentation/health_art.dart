/// Zado with the thing each health page is about, painted here: a glucose
/// meter, a pressure gauge, a plate to watch, a heart.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// The picture of one condition.
class HealthArt extends ConsumerWidget {
  /// Creates the picture for [condition].
  const new({required this.condition, super.key});

  /// `diabetes`, `hypertension`, `allergy` or `pregnancy`.
  final String condition;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ExcludeSemantics(
    child: SizedBox(
      height: 168,
      child: Center(
        child: SizedBox(
          width: 220,
          height: 168,
          child: Stack(
            children: <Widget>[
              Positioned(
                left: 16,
                top: 8,
                child: CompanionOrb(
                  look:
                      ref.watch(companionLookProvider) ?? const CompanionLook(),
                  size: 148,
                  animated: false,
                ),
              ),
              Positioned(
                right: 12,
                bottom: 4,
                child: CustomPaint(
                  size: const Size(88, 96),
                  painter: HealthPropPainter(condition),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

const Color _body = Color(0xFF3B3F46);
const Color _screen = Color(0xFFDDF3E4);
const Color _red = Color(0xFFE5473C);
const Color _green = Color(0xFF4F9A3E);
const Color _sand = Color(0xFFF0D9A8);

/// What Zado holds, in an 88 by 96 box.
class HealthPropPainter extends CustomPainter {
  /// Creates the painter.
  const new(this.condition);

  /// The condition.
  final String condition;

  @override
  void paint(Canvas canvas, Size size) {
    RRect box(Rect r, double radius) =>
        RRect.fromRectAndRadius(r, Radius.circular(radius));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = _body;
    switch (condition) {
      case 'diabetes':
        canvas
          // The test strip, with its drop.
          ..drawRRect(
            box(const Rect.fromLTWH(38, 0, 12, 26), 3),
            Paint()..color = _sand,
          )
          ..drawCircle(const Offset(44, 5), 4, Paint()..color = _red)
          ..drawRRect(
            box(const Rect.fromLTWH(16, 22, 56, 70), 14),
            Paint()..color = _body,
          )
          ..drawRRect(
            box(const Rect.fromLTWH(24, 32, 40, 28), 6),
            Paint()..color = _screen,
          )
          ..drawPath(
            Path()
              ..moveTo(28, 48)
              ..lineTo(36, 48)
              ..lineTo(42, 38)
              ..lineTo(48, 54)
              ..lineTo(53, 46)
              ..lineTo(60, 46),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5
              ..color = _green,
          )
          ..drawCircle(const Offset(44, 76), 7, Paint()..color = _screen);
      case 'hypertension':
        canvas
          ..drawPath(
            Path()
              ..moveTo(44, 70)
              ..quadraticBezierTo(30, 96, 8, 88),
            line,
          )
          ..drawCircle(const Offset(46, 40), 36, Paint()..color = _body)
          ..drawCircle(const Offset(46, 40), 29, Paint()..color = Colors.white)
          ..drawArc(
            Rect.fromCircle(center: const Offset(46, 40), radius: 22),
            math.pi,
            math.pi * 0.7,
            false,
            line..color = _green,
          )
          ..drawArc(
            Rect.fromCircle(center: const Offset(46, 40), radius: 22),
            math.pi * 1.7,
            math.pi * 0.3,
            false,
            line..color = _red,
          )
          ..drawLine(
            const Offset(46, 40),
            const Offset(60, 28),
            line..color = _body,
          )
          ..drawCircle(const Offset(8, 86), 8, Paint()..color = _body);
      case 'allergy':
        canvas
          ..drawOval(
            const Rect.fromLTWH(4, 52, 80, 32),
            Paint()..color = Colors.white,
          )
          ..drawOval(
            const Rect.fromLTWH(4, 52, 80, 32),
            line..strokeWidth = 2.5,
          )
          // A peanut on the plate, and the thing to watch for above it.
          ..drawCircle(const Offset(36, 62), 10, Paint()..color = _sand)
          ..drawCircle(const Offset(50, 66), 12, Paint()..color = _sand)
          ..drawCircle(const Offset(66, 22), 18, Paint()..color = _red)
          ..drawLine(
            const Offset(66, 13),
            const Offset(66, 24),
            line..color = Colors.white,
          )
          ..drawCircle(
            const Offset(66, 31),
            2.5,
            Paint()..color = Colors.white,
          );
      default:
        canvas.drawPath(
          Path()
            ..moveTo(44, 84)
            ..cubicTo(-6, 50, 12, 6, 44, 32)
            ..cubicTo(76, 6, 94, 50, 44, 84)
            ..close(),
          Paint()..color = _red,
        );
    }
  }

  @override
  bool shouldRepaint(HealthPropPainter old) => old.condition != condition;
}
