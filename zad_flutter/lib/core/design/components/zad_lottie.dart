/// A Lottie animation from `assets/lottie/` that never breaks the screen it
/// sits in. If the file will not load, the `fallback` widget is drawn (nothing
/// when none is given). With reduced motion on, the animation holds its first
/// frame.
library;

import 'package:flutter/widgets.dart';
import 'package:lottie/lottie.dart';

/// A square Lottie of [size] logical pixels.
class ZadLottie extends StatelessWidget {
  /// Creates the animation at [asset], drawn [size] by [size].
  const new(
    this.asset, {
    required this.size,
    this.fallback,
    super.key,
  });

  /// The asset path, e.g. `assets/lottie/lottie_empty_chat.json`.
  final String asset;

  /// The side length.
  final double size;

  /// Drawn instead when the animation cannot be loaded or decoded.
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return SizedBox.square(
      dimension: size,
      child: Lottie.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        animate: !still,
        errorBuilder: (_, _, _) => fallback ?? const SizedBox.shrink(),
      ),
    );
  }
}
