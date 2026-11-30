/// ZadScene: the one wrapper a scene (a screen moment with its own art) is
/// drawn in, so every scene enters, reacts and talks the same way (E6).
///
/// It gives a scene four things:
///   * an entry: the child fades in and rises a little, once; with
///     `MediaQuery.disableAnimationsOf` it simply appears;
///   * `onPoke`: called on a touch and on every drag move, with the point in
///     the scene's own coordinates, so a scene can make its art answer;
///   * a Zado moment: `momentLine` asks `ZadFourthWall` once (the caller
///     passes `() => ref.read(zadFourthWallProvider).lineFor(...)`, so the
///     gap, the session cap, the off switch and kids mode apply; core/ may
///     not import shared/, hence the callback); when it gives null, nothing
///     is drawn;
///   * an `adSlot`.
///
/// `adSlot` is where a scene wants a `ZadAiWaitAd` or a native ad. The scene
/// never builds an ad itself: the caller passes the widget and, in
/// `adAllowed`, the answer of `adsAllowedProvider` (false in kids mode). It is
/// never shown unless `adAllowed` is true, nor while `gameplay` is true.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';

/// Wraps a scene: entry, poke, a Zado moment and an ad slot.
class ZadScene extends StatefulWidget {
  /// A scene around [child].
  const new({
    required this.child,
    this.onPoke,
    this.momentLine,
    this.momentBuilder,
    this.adSlot,
    this.adAllowed = false,
    this.gameplay = false,
    super.key,
  });

  /// The scene's art.
  final Widget child;

  /// A touch or a drag move, at this point of the scene.
  final ValueChanged<Offset>? onPoke;

  /// Asks the engine for Zado's line, once, on first build. Null: no moment.
  final String? Function()? momentLine;

  /// Draws Zado's line. Called only when the engine let him speak.
  final Widget Function(BuildContext context, String line)? momentBuilder;

  /// An ad the caller built (see the library doc).
  final Widget? adSlot;

  /// The caller's `adsAllowedProvider`; false (kids mode, a paid plan) hides
  /// [adSlot].
  final bool adAllowed;

  /// The scene is a game being played: no ad.
  final bool gameplay;

  @override
  State<ZadScene> createState() => _ZadSceneState();
}

class _ZadSceneState extends State<ZadScene>
    with SingleTickerProviderStateMixin {
  static const Duration _entry = Duration(milliseconds: 420);
  static const double _rise = 16;

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: _entry,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: const Cubic(0.22, 1, 0.36, 1),
  );

  String? _line;
  bool _asked = false;
  bool _started = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ask() {
    _asked = true;
    if (widget.momentBuilder == null) return;
    _line = widget.momentLine?.call();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    if (!_started) {
      _started = true;
      if (still) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
    if (!_asked) _ask();
    final showAd =
        widget.adSlot != null && widget.adAllowed && !widget.gameplay;
    final line = _line;

    Widget body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        widget.child,
        if (line != null && widget.momentBuilder != null)
          Padding(
            padding: const EdgeInsets.only(top: ZadSpacing.md),
            child: KeyedSubtree(
              key: const ValueKey<String>('zad-scene-moment'),
              child: widget.momentBuilder!(context, line),
            ),
          ),
        if (showAd)
          Padding(
            padding: const EdgeInsets.only(top: ZadSpacing.md),
            child: KeyedSubtree(
              key: const ValueKey<String>('zad-scene-ad'),
              child: widget.adSlot!,
            ),
          ),
      ],
    );

    body = AnimatedBuilder(
      animation: _t,
      builder: (context, child) => Opacity(
        opacity: _t.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - _t.value) * _rise),
          child: child,
        ),
      ),
      child: body,
    );

    final onPoke = widget.onPoke;
    if (onPoke == null) return body;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => onPoke(e.localPosition),
      onPointerMove: (e) => onPoke(e.localPosition),
      child: body,
    );
  }
}
