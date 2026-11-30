/// «سر الشيف»: the recipe's secret in a small chest that is shut until it is
/// tapped. The lid swings open with a glow and a few sparks, then the secret
/// line shows beside it.
///
/// The line is the recipe's own `chef_secret` (the model writes it with the
/// recipe); the widget only dresses it. One short controller drives the lid, so
/// a frame is a single repaint; under reduced motion the chest opens at once.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';

/// The chest and, once opened, [secret].
class ChefSecretChest extends StatefulWidget {
  /// Creates the chest.
  const new(this.secret, {super.key});

  /// What the chef says.
  final String secret;

  @override
  State<ChefSecretChest> createState() => _ChefSecretChestState();
}

class _ChefSecretChestState extends State<ChefSecretChest>
    with SingleTickerProviderStateMixin {
  late final AnimationController _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  bool _opened = false;

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  void _tap() {
    if (_opened) return;
    setState(() => _opened = true);
    unawaited(HapticFeedback.lightImpact());
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _open.value = 1;
    } else {
      _open.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Semantics(
      container: true,
      button: !_opened,
      label: _opened ? l.chefSecretOpened : l.chefSecretLocked,
      child: Material(
        color: ZadColors.mustardLight.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(ZadRadii.chip),
        child: InkWell(
          key: const ValueKey<String>('recipe-chef-secret'),
          borderRadius: BorderRadius.circular(ZadRadii.chip),
          onTap: _opened ? null : _tap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 88),
            child: Padding(
              padding: const EdgeInsets.all(ZadSpacing.md),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 84,
                    height: 72,
                    child: RepaintBoundary(
                      child: CustomPaint(painter: _ChestPainter(_open)),
                    ),
                  ),
                  const SizedBox(width: ZadSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          l.recipesChefSecret,
                          style: ZadType.labelMedium.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: ZadSpacing.xs),
                        AnimatedSwitcher(
                          duration:
                              (MediaQuery.maybeDisableAnimationsOf(context) ??
                                  false)
                              ? Duration.zero
                              : const Duration(milliseconds: 350),
                          child: _opened
                              ? Text(
                                  widget.secret,
                                  key: const ValueKey<String>(
                                    'chef-secret-line',
                                  ),
                                  style: ZadType.bodyMedium,
                                )
                              : Text(
                                  l.chefSecretLocked,
                                  key: const ValueKey<String>(
                                    'chef-secret-hint',
                                  ),
                                  style: ZadType.bodyMedium.copyWith(
                                    color: ZadColors.inkMuted,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// The chest, drawn in an 84x72 box: a wooden body with a metal band and a
// lock, and a lid that swings up about its back edge as [open] runs 0..1.
class _ChestPainter extends CustomPainter {
  new(this.open) : super(repaint: open);

  final Animation<double> open;

  static const Color _wood = Color(0xFFB9783A);
  static const Color _woodDark = Color(0xFF8A5624);
  static const Color _metal = Color(0xFFE0A526);

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutBack.transform(open.value.clamp(0.0, 1.0));
    final s = math.min(size.width / 84, size.height / 72);
    canvas
      ..translate((size.width - 84 * s) / 2, (size.height - 72 * s) / 2)
      ..scale(s);

    // The glow and sparks come out of the opening.
    if (open.value > 0) {
      final a = open.value.clamp(0.0, 1.0);
      canvas.drawCircle(
        const Offset(42, 34),
        30 * a,
        Paint()
          ..shader =
              RadialGradient(
                colors: <Color>[
                  const Color(0xFFFFE9A0).withValues(alpha: 0.9 * a),
                  const Color(0xFFFFE9A0).withValues(alpha: 0),
                ],
              ).createShader(
                Rect.fromCircle(center: const Offset(42, 34), radius: 30 * a),
              ),
      );
      for (var i = 0; i < 5; i++) {
        final rise = (open.value * (1 + i * 0.12)).clamp(0.0, 1.0);
        final x = 22.0 + i * 10 + math.sin(i * 2.1) * 4;
        final y = 34 - rise * (22 + (i % 3) * 5);
        canvas.drawCircle(
          Offset(x, y),
          2.2,
          Paint()..color = const Color(0xFFFFD54A).withValues(alpha: 1 - rise),
        );
      }
    }

    // Body.
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(10, 36, 64, 32),
      const Radius.circular(6),
    );
    canvas
      ..drawRRect(body, Paint()..color = _wood)
      ..drawRect(
        const Rect.fromLTWH(10, 44, 64, 4),
        Paint()..color = _woodDark.withValues(alpha: 0.5),
      )
      ..drawRect(const Rect.fromLTWH(37, 36, 10, 32), Paint()..color = _metal)
      // The dark inside shows as the lid lifts.
      ..drawRect(
        Rect.fromLTWH(10, 34, 64, 4 + 4 * t.clamp(0.0, 1.0)),
        Paint()..color = _woodDark.withValues(alpha: t.clamp(0.0, 1.0)),
      );

    // The lid, hinged at the back: it lifts and tips away, so its face
    // shrinks as it goes (a flat way to draw a swing).
    final k = t.clamp(0.0, 1.0);
    final lidH = 20 * (1 - 0.5 * k);
    final lidBottom = 36 - 22 * k;
    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(10 + 4 * k, lidBottom - lidH, 64 - 8 * k, lidH),
          topLeft: Radius.circular(14 - 6 * k),
          topRight: Radius.circular(14 - 6 * k),
        ),
        Paint()..color = _woodDark,
      )
      ..drawRect(
        Rect.fromLTWH(37, lidBottom - lidH, 10, lidH),
        Paint()..color = _metal,
      );

    // The lock, until it opens.
    if (open.value < 0.25) {
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(37, 32, 10, 12),
            const Radius.circular(3),
          ),
          Paint()..color = _metal,
        )
        ..drawCircle(const Offset(42, 38), 1.6, Paint()..color = _woodDark);
    }
  }

  @override
  bool shouldRepaint(_ChestPainter old) => false;
}
