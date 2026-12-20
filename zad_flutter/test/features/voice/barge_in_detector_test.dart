import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/voice/application/barge_in.dart';

void main() {
  BargeInStep run(BargeInDetector d, double mic, double own, int n) {
    var last = BargeInStep.none;
    for (var i = 0; i < n; i++) {
      final step = d.feed(mic: mic, own: own);
      if (step != BargeInStep.none) last = step;
    }
    return last;
  }

  test('loud speech over a quiet playback interrupts', () {
    final d = BargeInDetector();
    expect(run(d, 0.9, 0.2, 5), BargeInStep.none, reason: 'grace period');
    expect(run(d, 0.9, 0.2, 3), BargeInStep.interrupted);
  });

  test('a mic as loud as the playback itself does not', () {
    expect(run(BargeInDetector(), 0.9, 0.9, 40), BargeInStep.none);
  });

  test('a short blip does not', () {
    final d = BargeInDetector();
    run(d, 0.1, 0.2, 5);
    expect(run(d, 0.9, 0.2, 2), BargeInStep.none);
    expect(run(d, 0.1, 0.2, 1), BargeInStep.none);
    expect(run(d, 0.9, 0.2, 2), BargeInStep.none, reason: 'run was broken');
  });

  test('silence after the interruption finishes the utterance', () {
    final d = BargeInDetector();
    run(d, 0.9, 0.2, 8);
    expect(run(d, 0.1, 0, 10), BargeInStep.finished);
  });
}
