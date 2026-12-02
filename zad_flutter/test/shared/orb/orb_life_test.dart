// How the companion moves by itself: every motion starts and ends at rest.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/orb/presentation/orb_life.dart';

void main() {
  test('a jump leaves from rest, squashes, leaps, stretches and lands', () {
    expect(OrbLife.jump(0), OrbPose.rest);
    expect(OrbLife.jump(1), OrbPose.rest);
    expect(OrbLife.jump(0.16).sy, lessThan(1));
    expect(OrbLife.jump(0.16).sx, greaterThan(1));
    expect(OrbLife.jump(0.46).dy, lessThan(-0.4));
    expect(OrbLife.jump(0.30).sy, greaterThan(1));
    expect(OrbLife.jump(0.74).sy, lessThan(1));
  });

  test('at second zero a lively orb stands still', () {
    expect(OrbLife.glance(0), Offset.zero);
    expect(OrbLife.idleHop(0), OrbPose.rest);
    expect(OrbLife.idleWave(0), isNull);
  });

  test('each round has a glance, a hop and a hello', () {
    expect(OrbLife.glance(3.5).dx, greaterThan(0));
    expect(OrbLife.glance(OrbLife.cycle + 3.5).dx, lessThan(0));
    expect(OrbLife.idleHop(6.4).dy, lessThan(0));
    expect(OrbLife.idleWave(9.5)!.raise, 1);
    expect(OrbLife.greetWave(0), isNull);
    expect(OrbLife.greetWave(0.6)!.raise, greaterThan(0));
    expect(OrbLife.greetWave(1), isNull);
  });
}
