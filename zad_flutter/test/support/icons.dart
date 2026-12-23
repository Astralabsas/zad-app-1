/// The app's pictures, decoded: a picture is read off the test's fake clock, so
/// without this every one is an empty square.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/worlds/art/art.dart';

/// Decodes every picture into the image cache.
Future<void> loadZadIcons(WidgetTester tester) => tester.runAsync(
  () => Future.wait(<Future<void>>[
    for (final name in <String>[
      for (final i in ZadIconArt.values) i.name,
      for (final p in ZadProductArt.values) 'product_${p.name}',
    ])
      _decode(ExactAssetImage('assets/icons/$name.webp')),
  ]),
);

Future<void> _decode(ImageProvider picture) {
  final done = Completer<void>();
  picture
      .resolve(ImageConfiguration.empty)
      .addListener(
        ImageStreamListener((image, _) {
          image.dispose();
          if (!done.isCompleted) done.complete();
        }, onError: done.completeError),
      );
  return done.future;
}
