/// «اطبخ مع زاد»: the recipe's own steps as one card at a time. Each card has a
/// small drawn scene that moves (chop, stir, bake, simmer), the ingredients
/// are chips that pop when ticked, a trail shows how far along the cook is with
/// a little Zado walking it, and the last «التالي» throws confetti before the
/// caller's finish (the existing cooked sheet).
///
/// Nothing here is data: the steps and ingredients come from the recipe the
/// dialog already loaded. Under reduced motion every loop holds a still frame
/// and the finish is immediate.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/presentation/chef_step_ask.dart';
import 'package:zad/features/recipes/presentation/cook_game_bits.dart';

/// What a step's little scene shows.
enum CookMotion {
  /// A knife on a board.
  chop,

  /// A spoon circling a bowl.
  stir,

  /// An oven with something rising.
  bake,

  /// A pot with steam and bubbles (also the default).
  simmer,
}

/// Picks the scene from the step's words. Display only: the step text is
/// shown as written and nothing is stored.
@visibleForTesting
// l10n: data-begin
CookMotion cookMotionFor(String step) {
  bool has(List<String> words) => words.any(step.contains);
  if (has(const <String>['قطع', 'قطّع', 'افرم', 'شرح', 'قشر', 'فرم'])) {
    return CookMotion.chop;
  }
  if (has(const <String>[
    'قلب',
    'قلّب',
    'اخلط',
    'حرك',
    'حرّك',
    'اعجن',
    'اخفق',
  ])) {
    return CookMotion.stir;
  }
  if (has(const <String>['فرن', 'اخبز', 'احمر', 'حمّر', 'شوي', 'اشوي'])) {
    return CookMotion.bake;
  }
  return CookMotion.simmer;
}
// l10n: data-end

/// The cook-along body (under the dialog's photo).
class CookAlongView extends StatefulWidget {
  /// Creates it. [onFinish] runs after the last step's confetti; [onExit]
  /// leaves the mode.
  const new({
    required this.recipeName,
    required this.ingredients,
    required this.steps,
    required this.onFinish,
    required this.onExit,
    super.key,
  });

  /// The dish, for the question «واقف في حاجة؟» sends.
  final String recipeName;

  /// The recipe's ingredients, as parsed.
  final List<String> ingredients;

  /// The steps, as parsed.
  final List<String> steps;

  /// The cook is done.
  final VoidCallback onFinish;

  /// Back to the full recipe.
  final VoidCallback onExit;

  @override
  State<CookAlongView> createState() => _CookAlongViewState();
}

class _CookAlongViewState extends State<CookAlongView>
    with TickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  late final AnimationController _confetti = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  final Set<int> _ticked = <int>{};
  int _step = 0;
  bool _done = false;

  bool get _last => _step >= widget.steps.length - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _loop
        ..stop()
        ..value = 0.3;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (!_last) {
      setState(() => _step++);
      return;
    }
    if (_done) return;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    setState(() => _done = true);
    if (!still) await _confetti.forward(from: 0);
    if (!mounted) return;
    widget.onFinish();
    // Back on the last card if the cooked sheet was dismissed.
    setState(() => _done = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final total = widget.steps.length;
    return Stack(
      children: <Widget>[
        Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ZadSpacing.sm,
                ZadSpacing.xs,
                ZadSpacing.lg,
                0,
              ),
              child: Row(
                children: <Widget>[
                  IconButton(
                    tooltip: l.chefCookExit,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: widget.onExit,
                    icon: const Icon(Icons.menu_book_outlined),
                  ),
                  Expanded(
                    child: Text(
                      l.chefCookStepOf(_step + 1, total),
                      style: ZadType.titleSmall.copyWith(
                        color: ZadWorldColors.chef,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
              child: SizedBox(
                height: 56,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: _step.toDouble()),
                  duration:
                      (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
                      ? Duration.zero
                      : const Duration(milliseconds: 520),
                  curve: Curves.easeInOutCubic,
                  builder: (context, at, _) => CustomPaint(
                    size: Size.infinite,
                    painter: _TrailPainter(
                      loop: _loop,
                      steps: total,
                      at: at,
                      reached: _step,
                      rtl: Directionality.of(context) == TextDirection.rtl,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: ZadSpacing.lg,
                  vertical: ZadSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (widget.ingredients.isNotEmpty) ...<Widget>[
                      Text(
                        l.chefCookIngredients,
                        style: ZadType.labelMedium.copyWith(
                          color: ZadColors.inkMuted,
                        ),
                      ),
                      CookPot(
                        ticked: _ticked.length,
                        total: widget.ingredients.length,
                      ),
                      const SizedBox(height: ZadSpacing.xs),
                      Wrap(
                        spacing: ZadSpacing.sm,
                        runSpacing: ZadSpacing.sm,
                        children: <Widget>[
                          for (final (i, name) in widget.ingredients.indexed)
                            _PopChip(
                              label: name,
                              ticked: _ticked.contains(i),
                              onTap: () => setState(
                                () => _ticked.contains(i)
                                    ? _ticked.remove(i)
                                    : _ticked.add(i),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: ZadSpacing.lg),
                    ],
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.12, 0),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: _StepCard(
                        key: ValueKey<int>(_step),
                        text: widget.steps[_step],
                        index: _step + 1,
                        loop: _loop,
                      ),
                    ),
                    const SizedBox(height: ZadSpacing.md),
                    // One per step: asking about step 2 does not follow the
                    // cook to step 3.
                    ChefStepAsk(
                      key: ValueKey<int>(_step),
                      recipeName: widget.recipeName,
                      step: _step + 1,
                      stepText: widget.steps[_step],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ZadSpacing.lg,
                ZadSpacing.sm,
                ZadSpacing.lg,
                ZadSpacing.md,
              ),
              child: Row(
                children: <Widget>[
                  if (_step > 0) ...<Widget>[
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(72, 56),
                        foregroundColor: ZadWorldColors.chef,
                      ),
                      onPressed: _done ? null : () => setState(() => _step--),
                      child: Text(l.chefCookBack),
                    ),
                    const SizedBox(width: ZadSpacing.sm),
                  ],
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ZadWorldColors.chef,
                        minimumSize: const Size(0, 56),
                      ),
                      onPressed: _done ? null : () => unawaited(_next()),
                      child: Text(
                        _last ? l.chefCookFinish : l.chefCookNext,
                        style: ZadType.titleSmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_done)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Positioned.fill(
                      child: CustomPaint(painter: _ConfettiPainter(_confetti)),
                    ),
                    CookStars(progress: _confetti),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// An ingredient chip: a tap ticks it with a small pop.
class _PopChip extends StatefulWidget {
  const new({required this.label, required this.ticked, required this.onTap});

  final String label;
  final bool ticked;
  final VoidCallback onTap;

  @override
  State<_PopChip> createState() => _PopChipState();
}

class _PopChipState extends State<_PopChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  @override
  void didUpdateWidget(_PopChip old) {
    super.didUpdateWidget(old);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.ticked && !old.ticked && !still) {
      _pop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.ticked;
    return Semantics(
      button: true,
      selected: on,
      label: widget.label,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _pop,
        builder: (context, child) => Transform.scale(
          scale: 1 + 0.2 * math.sin(_pop.value * math.pi),
          child: child,
        ),
        child: Material(
          color: on
              ? ZadWorldColors.chef.withValues(alpha: 0.14)
              : ZadColors.surface,
          shape: StadiumBorder(
            side: BorderSide(
              color: on ? ZadWorldColors.chef : ZadColors.hairline,
              width: on ? 1.5 : 1,
            ),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: widget.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.md),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      on
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: on ? ZadWorldColors.chef : ZadColors.inkMuted,
                    ),
                    const SizedBox(width: ZadSpacing.xs),
                    Flexible(
                      child: Text(
                        widget.label,
                        style: ZadType.bodyMedium.copyWith(
                          color: on ? ZadColors.inkMuted : ZadColors.ink,
                          decoration: on ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const new({
    required this.text,
    required this.index,
    required this.loop,
    super.key,
  });

  final String text;
  final int index;
  final Animation<double> loop;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: ZadColors.surface,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: ZadWorldColors.chef.withValues(alpha: 0.2)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(ZadSpacing.lg),
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 112,
            width: double.infinity,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _MotionPainter(cookMotionFor(text), loop),
              ),
            ),
          ),
          const SizedBox(height: ZadSpacing.md),
          Text(
            text,
            textAlign: TextAlign.center,
            style: ZadType.titleMedium.copyWith(height: 1.7),
          ),
          if (stepMinutesFor(text) case final minutes?) ...<Widget>[
            const SizedBox(height: ZadSpacing.sm),
            CookTimerRing(key: ValueKey<String>(text), minutes: minutes),
          ],
        ],
      ),
    ),
  );
}

// A step's scene, drawn in a 160x112 box centred in whatever it gets.
class _MotionPainter extends CustomPainter {
  new(this.kind, this.loop) : super(repaint: loop);

  final CookMotion kind;
  final Animation<double> loop;

  static const Color _steel = Color(0xFF8E959E);
  static const Color _wood = Color(0xFFC9955C);
  static const Color _red = Color(0xFFE5473C);
  static const Color _orange = Color(0xFFFFA23A);

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    final s = math.min(size.width / 160, size.height / 112);
    canvas
      ..translate((size.width - 160 * s) / 2, (size.height - 112 * s) / 2)
      ..scale(s);
    switch (kind) {
      case CookMotion.chop:
        _chop(canvas, t);
      case CookMotion.stir:
        _stir(canvas, t);
      case CookMotion.bake:
        _bake(canvas, t);
      case CookMotion.simmer:
        _simmer(canvas, t);
    }
  }

  void _chop(Canvas canvas, double t) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(20, 78, 120, 20),
        const Radius.circular(8),
      ),
      Paint()..color = _wood,
    );
    for (var i = 0; i < 4; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(46 + i * 17.0, 72),
          width: 12,
          height: 8,
        ),
        Paint()..color = _orange,
      );
    }
    // The knife comes down twice a loop.
    final down = (math.sin(t * 4 * math.pi) + 1) / 2;
    canvas
      ..save()
      ..translate(102, 36 + down * 28)
      ..rotate(0.12)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -34, 8, 26),
          const Radius.circular(4),
        ),
        Paint()..color = const Color(0xFF5A3A22),
      )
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

  void _stir(Canvas canvas, double t) {
    final a = t * 2 * math.pi;
    canvas
      ..drawPath(
        Path()
          ..moveTo(32, 56)
          ..lineTo(128, 56)
          ..quadraticBezierTo(124, 100, 80, 100)
          ..quadraticBezierTo(36, 100, 32, 56)
          ..close(),
        Paint()..color = _red,
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(80, 56), width: 96, height: 18),
        Paint()..color = const Color(0xFFFFE1A8),
      )
      ..drawArc(
        Rect.fromCenter(center: const Offset(80, 56), width: 60, height: 10),
        a,
        math.pi * 1.3,
        false,
        Paint()
          ..color = _orange
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    final sx = 80 + math.cos(a) * 24;
    final sy = 56 + math.sin(a) * 4;
    canvas.drawLine(
      Offset(sx, sy),
      Offset(sx + 24, sy - 44),
      Paint()
        ..color = _wood
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );
  }

  void _bake(Canvas canvas, double t) {
    final glow = 0.55 + 0.25 * math.sin(t * 2 * math.pi);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(30, 22, 100, 78),
          const Radius.circular(12),
        ),
        Paint()..color = _steel,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(42, 44, 76, 46),
          const Radius.circular(8),
        ),
        Paint()..color = _orange.withValues(alpha: glow),
      );
    // The loaf rises and falls a little.
    final rise = 1 + 0.12 * math.sin(t * 2 * math.pi);
    canvas
      ..save()
      ..translate(80, 84)
      ..scale(1, rise)
      ..drawOval(
        Rect.fromCenter(center: const Offset(0, -9), width: 44, height: 22),
        Paint()..color = const Color(0xFFD9923B),
      )
      ..restore();
    for (final x in <double>[44, 60, 76, 92, 108]) {
      canvas.drawCircle(
        Offset(x, 30),
        3,
        Paint()..color = _orange.withValues(alpha: 0.5 + 0.4 * glow),
      );
    }
  }

  void _simmer(Canvas canvas, double t) {
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1;
      final x = 60.0 + i * 20;
      canvas.drawPath(
        Path()
          ..moveTo(x, 40 - p * 28)
          ..quadraticBezierTo(x - 7, 32 - p * 28, x, 24 - p * 28),
        Paint()
          ..color = const Color(0xFFB9BDB6).withValues(alpha: 1 - p)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(36, 50)
          ..lineTo(124, 50)
          ..lineTo(124, 76)
          ..quadraticBezierTo(120, 100, 96, 100)
          ..lineTo(64, 100)
          ..quadraticBezierTo(40, 100, 36, 76)
          ..close(),
        Paint()..color = _red,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(26, 56, 14, 8),
          const Radius.circular(4),
        ),
        Paint()..color = _red,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(120, 56, 14, 8),
          const Radius.circular(4),
        ),
        Paint()..color = _red,
      );
    for (var i = 0; i < 3; i++) {
      final p = (t * 2 + i / 3) % 1;
      canvas.drawCircle(
        Offset(66 + i * 14.0, 50 - p * 8),
        2 + p * 2,
        Paint()
          ..color = Colors.white.withValues(alpha: 1 - p)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_MotionPainter old) => old.kind != kind;
}

// The path: one node per step, the finished ones filled, Zado (a green head
// under a toque) standing on the current one and hopping as he walks.
class _TrailPainter extends CustomPainter {
  new({
    required this.loop,
    required this.steps,
    required this.at,
    required this.reached,
    required this.rtl,
  }) : super(repaint: loop);

  final Animation<double> loop;
  final int steps;

  /// Where Zado is, in steps (fractional while he walks).
  final double at;

  final int reached;

  /// The trail runs right to left in Arabic.
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (steps < 1) return;
    const pad = 18.0;
    final w = size.width - pad * 2;
    double x(num i) {
      final f = steps == 1 ? 0.5 : i / (steps - 1);
      return pad + w * (rtl ? 1 - f : f);
    }

    final y = size.height - 14;
    final line = Paint()
      ..color = ZadWorldColors.chef.withValues(alpha: 0.18)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final done = Paint()
      ..color = ZadWorldColors.chef
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(x(0), y), Offset(x(steps - 1), y), line)
      ..drawLine(Offset(x(0), y), Offset(x(at), y), done);
    for (var i = 0; i < steps; i++) {
      canvas
        ..drawCircle(
          Offset(x(i), y),
          6,
          Paint()
            ..color = i <= reached ? ZadWorldColors.chef : ZadColors.surface,
        )
        ..drawCircle(
          Offset(x(i), y),
          6,
          Paint()
            ..color = ZadWorldColors.chef
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
    }
    final walking = (at - at.roundToDouble()).abs() > 0.02;
    final hop = walking
        ? math.sin(loop.value * 2 * math.pi * 6).abs() * 7
        : math.sin(loop.value * 2 * math.pi).abs() * 2;
    final c = Offset(x(at), y - 20 - hop);
    canvas
      ..drawCircle(c, 11, Paint()..color = ZadColors.green700)
      ..drawCircle(
        Offset(c.dx - 4, c.dy + 1),
        1.8,
        Paint()..color = Colors.white,
      )
      ..drawCircle(
        Offset(c.dx + 4, c.dy + 1),
        1.8,
        Paint()..color = Colors.white,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(c.dx, c.dy - 11),
            width: 16,
            height: 5,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = Colors.white,
      )
      ..drawCircle(
        Offset(c.dx - 5, c.dy - 16),
        5,
        Paint()..color = Colors.white,
      )
      ..drawCircle(
        Offset(c.dx + 1, c.dy - 18),
        6,
        Paint()..color = Colors.white,
      )
      ..drawCircle(
        Offset(c.dx + 7, c.dy - 15),
        4.5,
        Paint()..color = Colors.white,
      );
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old.at != at ||
      old.steps != steps ||
      old.reached != reached ||
      old.rtl != rtl;
}

// Pieces fall from the top, spin and fade; positions are a fixed function of
// the index so nothing is stored or random per frame.
class _ConfettiPainter extends CustomPainter {
  new(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  static const List<Color> _colors = <Color>[
    Color(0xFFE5473C),
    Color(0xFFF2B91E),
    Color(0xFF8BC34A),
    Color(0xFF42A5F5),
    Color(0xFFAB47BC),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.value;
    for (var i = 0; i < 46; i++) {
      final fx = ((i * 37) % 100) / 100;
      final delay = ((i * 13) % 40) / 100;
      final q = ((p - delay) / (1 - delay)).clamp(0.0, 1.0);
      if (q <= 0) continue;
      final x = size.width * fx + math.sin(q * 6 + i) * 16;
      final y = -12 + (size.height + 24) * q * q * 0.6 + q * size.height * 0.4;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(q * 9 + i)
        ..drawRect(
          const Rect.fromLTWH(-4, -2.5, 8, 5),
          Paint()
            ..color = _colors[i % _colors.length].withValues(
              alpha: q > 0.85 ? (1 - q) / 0.15 : 1,
            ),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
