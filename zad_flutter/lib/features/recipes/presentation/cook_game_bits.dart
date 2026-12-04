/// The game-like pieces of cooking mode: a pot the ticked ingredients drop
/// into, a timer ring for the steps that say how long, and the three stars
/// that pop when the cook is done.
///
/// All of it is display. The ingredients and steps come from the recipe the
/// caller already holds; the timer only counts what the step says. No money,
/// no score, nothing compared between cooks. Under reduced motion the pot
/// jumps to its level and the stars show at once.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';

/// The minutes a step asks for ("اطبخ ١٠ دقايق"), or null when it names none.
/// Display only: the step is shown as written.
// l10n: data-begin
int? stepMinutesFor(String step) {
  const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  final latin = step.split('').map((c) {
    final i = arabicIndic.indexOf(c);
    return i < 0 ? c : '$i';
  }).join();
  final m = RegExp(r'(\d{1,3})\s*(دقيق|دقائق|دقايق|د\b)').firstMatch(latin);
  if (m == null) return null;
  final n = int.parse(m.group(1)!);
  return n >= 1 && n <= 180 ? n : null;
}
// l10n: data-end

/// The pot. [ticked] of [total] ingredients are in: each new one drops from
/// above and the broth rises a notch.
class CookPot extends StatefulWidget {
  /// Creates the pot.
  const new({required this.ticked, required this.total, super.key});

  /// Ingredients in the pot.
  final int ticked;

  /// All the recipe's ingredients.
  final int total;

  @override
  State<CookPot> createState() => _CookPotState();
}

class _CookPotState extends State<CookPot> with SingleTickerProviderStateMixin {
  late final AnimationController _drop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );

  @override
  void didUpdateWidget(CookPot old) {
    super.didUpdateWidget(old);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.ticked > old.ticked && !still) _drop.forward(from: 0);
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.chefCookPotLabel(widget.ticked, widget.total),
    excludeSemantics: true,
    child: SizedBox(
      height: 96,
      width: double.infinity,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _PotPainter(
            drop: _drop,
            ticked: widget.ticked,
            total: widget.total,
          ),
        ),
      ),
    ),
  );
}

class _PotPainter extends CustomPainter {
  new({required this.drop, required this.ticked, required this.total})
    : super(repaint: drop);

  final Animation<double> drop;
  final int ticked;
  final int total;

  static const List<Color> _food = <Color>[
    Color(0xFFE5473C),
    Color(0xFFFF8A2B),
    Color(0xFF6FBF4A),
    Color(0xFFF2B91E),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width / 160, size.height / 96);
    canvas
      ..translate((size.width - 160 * s) / 2, (size.height - 96 * s) / 2)
      ..scale(s);
    final level = total <= 0 ? 0.0 : (ticked / total).clamp(0.0, 1.0);
    final body = RRect.fromRectAndCorners(
      const Rect.fromLTWH(30, 38, 100, 52),
      bottomLeft: const Radius.circular(22),
      bottomRight: const Radius.circular(22),
    );
    canvas
      ..drawRRect(body, Paint()..color = const Color(0xFFA9271D))
      // The broth, rising with the ticks.
      ..save()
      ..clipRRect(body.deflate(3))
      ..drawRect(
        Rect.fromLTWH(30, 88 - 40 * level, 100, 40 * level + 2),
        Paint()..color = const Color(0xFFFFB84A),
      )
      ..restore()
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(24, 34, 112, 8),
          const Radius.circular(4),
        ),
        Paint()..color = const Color(0xFF7A1F1A),
      )
      ..drawCircle(
        const Offset(26, 60),
        6,
        Paint()..color = const Color(0xFF7A1F1A),
      )
      ..drawCircle(
        const Offset(134, 60),
        6,
        Paint()..color = const Color(0xFF7A1F1A),
      )
      // The shared highlight on the left of the pot.
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(38, 48, 5, 30),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0x55FFFFFF),
      );
    // The newest ingredient, falling in.
    final p = drop.value;
    if (p < 1 && ticked > 0) {
      final y = -6 + p * p * 56;
      canvas.drawCircle(
        Offset(80 + math.sin(ticked * 2.1) * 22, y),
        7,
        Paint()
          ..color = _food[ticked % _food.length].withValues(
            alpha: p > 0.8 ? (1 - p) / 0.2 : 1,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_PotPainter old) =>
      old.ticked != ticked || old.total != total;
}

/// A ring that counts [minutes] down when tapped. Big enough for a thumb,
/// and readable for TalkBack as the time left.
class CookTimerRing extends StatefulWidget {
  /// Creates the ring.
  const new({required this.minutes, super.key});

  /// How long the step asks for.
  final int minutes;

  @override
  State<CookTimerRing> createState() => _CookTimerRingState();
}

class _CookTimerRingState extends State<CookTimerRing> {
  Timer? _tick;
  late int _left = widget.minutes * 60;

  bool get _running => _tick != null;
  bool get _done => _left <= 0;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _toggle() {
    if (_running) {
      _tick?.cancel();
      setState(() {
        _tick = null;
        _left = widget.minutes * 60;
      });
      return;
    }
    if (_done) _left = widget.minutes * 60;
    setState(() {
      _tick = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() => _left--);
        if (_left <= 0) {
          t.cancel();
          _tick = null;
          unawaited(HapticFeedback.heavyImpact());
          setState(() {});
        }
      });
    });
  }

  String get _clock {
    final m = (_left ~/ 60).toString().padLeft(2, '0');
    final s = (_left % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final total = widget.minutes * 60;
    final label = _done
        ? l.chefCookTimerDone
        : _running
        ? l.chefCookTimerLeft(_clock)
        : l.chefCookTimerStart;
    return Semantics(
      button: true,
      label: label,
      value: _running ? l.chefCookTimerStop : null,
      excludeSemantics: true,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _toggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 96, minHeight: 96),
          child: Padding(
            padding: const EdgeInsets.all(ZadSpacing.xs),
            child: SizedBox(
              width: 88,
              height: 88,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: _done ? 1 : _left / total,
                      strokeWidth: 7,
                      strokeCap: StrokeCap.round,
                      backgroundColor: ZadWorldColors.chef.withValues(
                        alpha: 0.15,
                      ),
                      color: _done ? ZadColors.green700 : ZadWorldColors.chef,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(ZadSpacing.sm),
                    child: FittedBox(
                      child: _done
                          ? const Icon(Icons.check_rounded)
                          : _running
                          ? Text(
                              _clock,
                              style: ZadType.titleSmall.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            )
                          : const Icon(Icons.timer_outlined),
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

/// Three stars that pop one after the other as [progress] runs 0..1.
class CookStars extends StatelessWidget {
  /// Creates the stars.
  const new({required this.progress, super.key});

  /// 0..1 over the celebration.
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.chefCookStarsLabel,
    excludeSemantics: true,
    child: AnimatedBuilder(
      animation: progress,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < 3; i++)
            Transform.translate(
              offset: Offset(0, i == 1 ? -10 : 0),
              child: Transform.scale(
                scale: Curves.elasticOut.transform(
                  (progress.value * 1.6 - i * 0.25).clamp(0.0, 1.0),
                ),
                child: const Icon(
                  Icons.star_rounded,
                  size: 56,
                  color: Color(0xFFFFC53D),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
