/// The three small motions of Home's shopping block (E19): a card sliding in
/// after its neighbours, a chip popping once, and a shimmer under a picture
/// that has not arrived.
///
/// Light on purpose (Redmi Note 8 Pro): one controller per piece, transforms
/// and opacity only, the shimmer is one gradient. Every piece shows its final
/// state at once when the system asks for no animation, and the shimmer also
/// stays still while [ZadIdleMotion.loops] is off (tests: a loop never
/// settles).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';

/// Slides [child] in from the reading-start side and fades it in, after
/// `index * step` (the first [kStaggerCap] cards are staggered, the rest come
/// with the last of them).
class ZadSlideIn extends StatefulWidget {
  /// Creates it.
  const new({
    required this.index,
    required this.child,
    this.step = const Duration(milliseconds: 70),
    super.key,
  });

  /// How many cards are staggered before the rest arrive together.
  static const int kStaggerCap = 5;

  /// The card's place in the row.
  final int index;

  /// The card.
  final Widget child;

  /// The gap between neighbours.
  final Duration step;

  @override
  State<ZadSlideIn> createState() => _ZadSlideInState();
}

class _ZadSlideInState extends State<ZadSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: const Cubic(0.22, 1, 0.36, 1),
  );
  Timer? _delay;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
      return;
    }
    final slot = widget.index < ZadSlideIn.kStaggerCap
        ? widget.index
        : ZadSlideIn.kStaggerCap;
    _delay = Timer(widget.step * slot, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // From the reading end of the row: the card travels towards its place.
    final sign = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    return FadeTransition(
      opacity: _t,
      child: AnimatedBuilder(
        animation: _t,
        builder: (_, child) => Transform.translate(
          offset: Offset(sign * 28 * (1 - _t.value), 0),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Pops [child] from small to full size once, after [delay]: the price or
/// need chip arriving a beat after its card.
class ZadPop extends StatefulWidget {
  /// Creates it.
  const new({
    required this.child,
    this.delay = const Duration(milliseconds: 280),
    super.key,
  });

  /// The chip.
  final Widget child;

  /// The wait before the pop.
  final Duration delay;

  @override
  State<ZadPop> createState() => _ZadPopState();
}

class _ZadPopState extends State<ZadPop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  Timer? _delay;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
      return;
    }
    _delay = Timer(widget.delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) {
      final t = Curves.easeOutBack.transform(_c.value);
      return Opacity(
        opacity: _c.value.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.5 + 0.5 * t, child: child),
      );
    },
    child: widget.child,
  );
}

/// A soft light sweeping across a mint block: what a picture's place shows
/// while it is on its way. [child] sits on top (the art-kit drawing).
class ZadShimmer extends StatefulWidget {
  /// Creates it.
  const new({this.child, super.key});

  /// Drawn over the sweep.
  final Widget? child;

  @override
  State<ZadShimmer> createState() => _ZadShimmerState();
}

class _ZadShimmerState extends State<ZadShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ZadIdleMotion.loops && !MediaQuery.disableAnimationsOf(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: <Widget>[
      AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final x = -1.0 + 3 * _c.value;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(x - 1, -0.3),
                end: Alignment(x, 0.3),
                colors: const <Color>[
                  ZadColors.mint100,
                  ZadColors.mint50,
                  ZadColors.mint100,
                ],
              ),
            ),
          );
        },
      ),
      if (widget.child != null) Center(child: widget.child),
    ],
  );
}
