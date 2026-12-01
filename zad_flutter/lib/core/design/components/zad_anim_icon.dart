/// The animated picture that replaces an emoji or a flat icon in the UI
/// (owner, E17): `ZadAnimIcon(ZadAnimKind.done, size: 22)`. Drawn in the art
/// kit's cartoon style (soft fill, darker outline, light from the top-left)
/// and moved calmly: one slow loop per icon, nothing frantic.
///
/// With system animations off, or `ZadIdleMotion.loops` false (tests), it
/// draws one still frame and runs no ticker.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_anim_icon_painter.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';

export 'package:zad/core/design/components/zad_anim_icon_painter.dart'
    show ZadAnimKind;

/// A small animated drawing, [size] square.
class ZadAnimIcon extends StatefulWidget {
  /// Creates the icon.
  const new(
    this.kind, {
    this.size = 24,
    this.animated = true,
    this.semanticLabel,
    super.key,
  });

  /// What to draw.
  final ZadAnimKind kind;

  /// The side of the square.
  final double size;

  /// False keeps it still even when motion is allowed.
  final bool animated;

  /// What a screen reader says; null keeps it out of semantics.
  final String? semanticLabel;

  @override
  State<ZadAnimIcon> createState() => _ZadAnimIconState();
}

class _ZadAnimIconState extends State<ZadAnimIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ZadAnimIcon old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final on =
        widget.animated &&
        ZadIdleMotion.loops &&
        !MediaQuery.disableAnimationsOf(context);
    if (on == _running) return;
    _running = on;
    if (on) {
      _c.repeat();
    } else {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paint = RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: ZadAnimIconPainter(widget.kind, _c),
      ),
    );
    final label = widget.semanticLabel;
    return SizedBox.square(
      dimension: widget.size,
      child: label == null
          ? ExcludeSemantics(child: paint)
          : Semantics(label: label, image: true, child: paint),
    );
  }
}
