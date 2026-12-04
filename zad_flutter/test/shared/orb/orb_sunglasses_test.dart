// The sunglasses cover the painted eyes (item 58a): they kept the old glass
// orb's place, so the eyes showed under the lenses on every character.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/orb/presentation/plush_painting.dart';

void main() {
  test('each lens holds its whole open eye, widened for listening too', () {
    const face = Offset(100, 100);
    const r = 50.0;
    for (final side in <double>[-1, 1]) {
      final eye = PlushPainting.eyeRect(face, r, side);
      final lens = PlushPainting.lensRect(face, r, side);
      final widest = Rect.fromCenter(
        center: eye.center,
        width: eye.width * 1.16,
        height: eye.height * 1.16,
      );
      expect(lens.expandToInclude(widest), lens);
    }
  });

  test('the two lenses do not run into each other', () {
    const face = Offset(100, 100);
    expect(
      PlushPainting.lensRect(face, 50, -1).right,
      lessThan(PlushPainting.lensRect(face, 50, 1).left),
    );
  });
}
