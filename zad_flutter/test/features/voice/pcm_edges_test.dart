// A clip that starts or stops mid-wave clicks; sentence after sentence the
// clicks read as noise (owner: «تشويش», 2026-09-30).

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/voice/domain/speech_text.dart';

Uint8List _loud(int samples) {
  final data = ByteData(samples * 2);
  for (var i = 0; i < samples; i++) {
    data.setInt16(i * 2, 20000, Endian.little);
  }
  return data.buffer.asUint8List();
}

int _sample(Uint8List pcm, int i) =>
    ByteData.sublistView(pcm).getInt16(i * 2, Endian.little);

void main() {
  test('a clip starts and ends at silence, its middle untouched', () {
    final out = smoothPcmEdges(_loud(24000)); // one second
    expect(_sample(out, 0), 0);
    expect(_sample(out, 23999).abs(), lessThan(200));
    expect(_sample(out, 12000), 20000);
    expect(out.length, 48000);
  });

  test('an odd trailing byte is dropped, not played as static', () {
    final odd = Uint8List.fromList(<int>[..._loud(24000), 7]);
    expect(smoothPcmEdges(odd).length, 48000);
  });

  test('a clip too short to fade is left as it is', () {
    final tiny = Uint8List.fromList(<int>[1, 2, 3, 4]);
    expect(smoothPcmEdges(tiny), tiny);
  });

  group('the seam between two chunks', () {
    // A chunk like TTS makes: a tone with a DC offset that is cut mid-wave,
    // so both ends are far from zero.
    Uint8List tone(int samples, double hz, double phase, int rate) {
      final data = ByteData(samples * 2);
      for (var i = 0; i < samples; i++) {
        final v = 9000 * math.sin(2 * math.pi * hz * i / rate + phase) + 3000;
        data.setInt16(i * 2, v.round(), Endian.little);
      }
      return data.buffer.asUint8List();
    }

    /// What the player gets: smoothed, wrapped in a WAV, then decoded again.
    Int16List played(Uint8List pcm, int rate) {
      final wav = pcmToWav(
        smoothPcmEdges(pcm, sampleRate: rate),
        sampleRate: rate,
      );
      final body = Uint8List.sublistView(wav, 44);
      return Int16List.sublistView(body);
    }

    int biggestStep(Int16List a, Int16List b) {
      // The seam is the step from a's last sample to b's first.
      return (b.first - a.last).abs();
    }

    int steepest(Int16List a) {
      var m = 0;
      for (var i = 1; i < a.length; i++) {
        m = math.max(m, (a[i] - a[i - 1]).abs());
      }
      return m;
    }

    test('two chunks cut mid-wave join without a step', () {
      const rate = 24000;
      final rawA = Int16List.sublistView(tone(7200, 180, 0.4, rate));
      final rawB = Int16List.sublistView(tone(9600, 230, 2.1, rate));
      // Unprocessed, the cut is a jump of thousands: that is the click.
      expect(biggestStep(rawA, rawB), greaterThan(2000));

      final a = played(tone(7200, 180, 0.4, rate), rate);
      final b = played(tone(9600, 230, 2.1, rate), rate);
      // No step at the seam beyond what the wave does anywhere inside a chunk.
      expect(
        biggestStep(a, b),
        lessThanOrEqualTo(math.max(steepest(a), steepest(b))),
      );
      expect(biggestStep(a, b), lessThan(200));
      // And the ends really are silent, not just close.
      expect(a.last.abs(), lessThan(50));
      expect(b.first.abs(), lessThan(50));
    });

    test('the same holds at the rate the server reports', () {
      const rate = 16000;
      final a = played(tone(4800, 200, 1, rate), rate);
      final b = played(tone(6400, 150, 0, rate), rate);
      expect(biggestStep(a, b), lessThan(200));
    });

    test('the middle of a chunk is not touched', () {
      const rate = 24000;
      final raw = Int16List.sublistView(tone(7200, 180, 0.4, rate));
      final out = played(tone(7200, 180, 0.4, rate), rate);
      // Past the fades the samples are the original ones, whatever trimming
      // moved the start by (a few ms at most).
      expect(out.length, greaterThan(raw.length - 400));
      final mid = out.length ~/ 2;
      final shift = raw.length - out.length;
      var found = false;
      for (var off = 0; off <= shift && !found; off++) {
        found =
            out[mid] == raw[mid + off] && out[mid + 1] == raw[mid + off + 1];
      }
      expect(found, isTrue);
    });
  });
}
