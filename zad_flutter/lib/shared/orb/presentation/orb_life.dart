/// How the companion moves by itself, as plain functions of time: the jump's
/// squash and stretch, and a lively orb's idle glance, hop and hello. The
/// painter reads them each frame; nothing here holds a clock.
library;

import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// The body's rise ([dy], in radii, negative is up) and its squash and
/// stretch from the feet.
@immutable
class OrbPose {
  /// Creates a pose.
  const new(this.dy, this.sx, this.sy);

  /// Rise in radii.
  final double dy;

  /// Width factor.
  final double sx;

  /// Height factor.
  final double sy;

  /// Standing still.
  static const OrbPose rest = OrbPose(0, 1, 1);
}

/// A hello: the wave's phase in cycles, and how far the arm is up (0..1).
typedef OrbWave = ({double phase, double raise});

/// The motions.
abstract final class OrbLife {
  /// One round of the idle acts, in seconds.
  static const double cycle = 12;

  /// The jump's keys: time, rise, width, height.
  static const List<(double, double, double, double)> _keys =
      <(double, double, double, double)>[
        (0, 0, 1, 1),
        (0.16, 0.02, 1.13, 0.86), // crouch
        (0.30, -0.30, 0.90, 1.13), // off the ground, long
        (0.46, -0.44, 1.00, 1.00), // the top
        (0.62, -0.22, 0.93, 1.09), // falling
        (0.74, 0.02, 1.15, 0.85), // landing
        (0.87, -0.04, 0.96, 1.04), // a last bounce
        (1, 0, 1, 1),
      ];

  /// The pose [t] of the way through a jump (0..1); rest outside it. A
  /// smaller [height] is a smaller hop.
  static OrbPose jump(double t, {double height = 1}) {
    if (t <= 0 || t >= 1) return OrbPose.rest;
    var i = 1;
    while (_keys[i].$1 < t) {
      i++;
    }
    final a = _keys[i - 1];
    final b = _keys[i];
    final f = Curves.easeInOut.transform((t - a.$1) / (b.$1 - a.$1));
    double mix(double x, double y) => x + (y - x) * f;
    return OrbPose(
      mix(a.$2, b.$2) * height,
      1 + (mix(a.$3, b.$3) - 1) * height,
      1 + (mix(a.$4, b.$4) - 1) * height,
    );
  }

  /// A glance to one side, then the other the next round.
  static Offset glance(double seconds) {
    final t = seconds % cycle;
    final side = (seconds ~/ cycle).isEven ? 1.0 : -1.0;
    final held = _envelope(t, from: 2.6, to: 4.6, ease: 0.35);
    return Offset(side * 0.9 * held, -0.15 * held);
  }

  /// The small hop of each round.
  static OrbPose idleHop(double seconds) =>
      jump((seconds % cycle - 6) / 0.9, height: 0.6);

  /// The hello of each round.
  static OrbWave? idleWave(double seconds) =>
      _wave(seconds % cycle, from: 8.4, to: 10.6);

  /// The hello after a jump, over the same 0..1 as the jump's controller.
  static OrbWave? greetWave(double t) => _wave(t * 1.5, from: 0.45, to: 1.5);

  static OrbWave? _wave(double t, {required double from, required double to}) {
    final raise = _envelope(t, from: from, to: to, ease: 0.25);
    if (raise <= 0) return null;
    return (phase: (t - from) * 1.8, raise: raise);
  }

  /// 0 outside [from]..[to], easing to 1 over [ease] at each end.
  static double _envelope(
    double t, {
    required double from,
    required double to,
    required double ease,
  }) {
    if (t <= from || t >= to) return 0;
    final f = math.min(1, math.min(t - from, to - t) / ease).toDouble();
    return Curves.easeInOut.transform(f);
  }
}
