/// A list the shell's header floats over (`MediaQuery.padding.top`): it still
/// draws from the very top, but whatever is scrolled into view (a focus, a
/// screen reader, `ensureVisible`) stops below the header.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// The list.
class UnderHeaderList extends ListView {
  /// Creates it.
  new({super.key, super.padding, super.children});

  @override
  List<Widget> buildSlivers(BuildContext context) => <Widget>[
    _Obstruction(MediaQuery.paddingOf(context).top),
    ...super.buildSlivers(context),
  ];
}

/// Takes no room; only says how much of the top is covered.
class _Obstruction extends LeafRenderObjectWidget {
  const new(this.extent);

  final double extent;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderObstruction(extent);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderObstruction renderObject,
  ) => renderObject.extent = extent;
}

class _RenderObstruction extends RenderSliver {
  new(this._extent);

  double _extent;

  double get extent => _extent;
  set extent(double value) {
    if (value == _extent) return;
    _extent = value;
    markNeedsLayout();
  }

  @override
  void performLayout() =>
      geometry = SliverGeometry(maxScrollObstructionExtent: _extent);
}
