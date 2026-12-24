/// The app's pictures as widgets: `ZadArt.product(ZadProductArt.milk,
/// size: 40)`, `ZadArt.icon(ZadIconArt.pantry, size: 24)`. One set in one
/// style (assets/icons, built by tool/make_icons.py), so a thing looks the
/// same on every phone; an emoji would not.
library;

import 'package:flutter/widgets.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

ImageProvider _picture(String name) =>
    ExactAssetImage('assets/icons/$name.webp');

/// A picture, [size] square. Silent for screen readers unless the caller
/// passes a [semanticLabel].
class ZadArt extends StatelessWidget {
  /// The picture of a product.
  new product(
    ZadProductArt art, {
    required this.size,
    this.semanticLabel,
    super.key,
  }) : _name = 'product_${art.name}';

  /// The picture of a place or a kind of thing.
  new icon(ZadIconArt art, {required this.size, this.semanticLabel, super.key})
    : _name = art.name;

  /// Decodes every icon now, so none appears late on the first page. Called
  /// while the app starts; nothing waits for it.
  static void warmUp() {
    for (final art in ZadIconArt.values) {
      final stream = _picture(art.name).resolve(ImageConfiguration.empty);
      late final ImageStreamListener once;
      once = ImageStreamListener((image, _) {
        image.dispose();
        stream.removeListener(once);
      }, onError: (_, _) {});
      stream.addListener(once);
    }
  }

  /// The side of the square it is drawn in.
  final double size;

  /// What a screen reader says; null keeps the picture out of semantics.
  final String? semanticLabel;

  final String _name;

  @override
  Widget build(BuildContext context) => Image(
    image: _picture(_name),
    width: size,
    height: size,
    semanticLabel: semanticLabel,
    excludeFromSemantics: semanticLabel == null,
    gaplessPlayback: true,
  );
}
