/// Of blocks that each decide for themselves whether to draw, only the first
/// few that do: the rest wait their turn instead of piling up.
///
/// Every block is built and laid out (that is how it is known to draw
/// something); the ones that wait are not painted, tapped or read aloud.
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The first [max] of [children] that have height, one under the other.
class ZadFirstShown extends MultiChildRenderObjectWidget {
  /// Creates the group.
  const new({required super.children, this.max = 1, super.key});

  /// How many show at once.
  final int max;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFirstShown(max);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderFirstShown).max = max;
}

class _Slot extends ContainerBoxParentData<RenderBox> {
  bool shown = false;
}

class _RenderFirstShown extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Slot>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Slot> {
  new(this._max);

  int _max;

  int get max => _max;

  set max(int value) {
    if (value == _max) return;
    _max = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Slot) child.parentData = _Slot();
  }

  Iterable<(RenderBox, _Slot)> get _shown sync* {
    for (var c = firstChild; c != null; c = childAfter(c)) {
      final slot = c.parentData! as _Slot;
      if (slot.shown) yield (c, slot);
    }
  }

  @override
  void performLayout() {
    final inner = BoxConstraints.tightFor(width: constraints.maxWidth);
    var y = 0.0;
    var left = _max;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      c.layout(inner, parentUsesSize: true);
      final slot = c.parentData! as _Slot;
      final shown = left > 0 && c.size.height > 0;
      slot
        ..shown = shown
        ..offset = Offset(0, y);
      if (!shown) continue;
      y += c.size.height;
      left--;
    }
    size = constraints.constrain(Size(constraints.maxWidth, y));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final (child, slot) in _shown) {
      context.paintChild(child, slot.offset + offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final (child, slot) in _shown) {
      final hit = result.addWithPaintOffset(
        offset: slot.offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final (child, _) in _shown) {
      visitor(child);
    }
  }
}
