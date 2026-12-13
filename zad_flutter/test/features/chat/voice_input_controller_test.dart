// The microphone button's state machine.
//
// The habit this is built to break is pressing again because nothing looked
// different. So the states have to be distinct and they have to be reached —
// a clip too short must land on a nudge rather than on silence, a refused
// permission must say so, and the transcript must arrive in the composer
// rather than being sent on the customer's behalf.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/shared/chat/application/voice_input_controller.dart';
import 'package:zad/shared/chat/data/transcriber.dart';
import 'package:zad/shared/chat/data/voice_recorder.dart';
import 'package:zad/shared/quota/application/out_of_attempts_signal.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';

class _FakeRecorder implements VoiceRecorder {
  bool permitted = true;
  bool started = false;
  bool disposed = false;
  int cancels = 0;
  int starts = 0;

  VoiceClip clip = VoiceClip(
    bytes: Uint8List(4096),
    duration: const Duration(seconds: 2),
  );
  Exception? stopThrows;

  final StreamController<double> levels = StreamController<double>.broadcast();

  @override
  Future<bool> hasPermission() async => permitted;

  @override
  Future<void> start() async {
    starts++;
    started = true;
  }

  @override
  Future<VoiceClip> stop() async {
    started = false;
    if (stopThrows case final e?) throw e;
    return clip;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    started = false;
  }

  @override
  Stream<double> amplitude() => levels.stream;

  @override
  Future<void> dispose() async {
    disposed = true;
    await levels.close();
  }
}

/// Opens its microphone only when told to, like a permission dialog does.
class _SlowStartRecorder extends _FakeRecorder {
  new(this._gate);

  final Future<void> _gate;

  @override
  Future<bool> hasPermission() async {
    await _gate;
    return true;
  }
}

class _FakeTranscriber implements Transcriber {
  String? answer = 'سجل خمسين قهوة';
  Exception? failWith;
  int calls = 0;

  @override
  Future<String?> transcribe(VoiceClip clip) async {
    calls++;
    if (failWith case final e?) throw e;
    return answer;
  }
}

void main() {
  late _FakeRecorder recorder;
  late _FakeTranscriber transcriber;

  setUp(() {
    recorder = _FakeRecorder();
    transcriber = _FakeTranscriber();
  });

  ProviderContainer containerWith() => ProviderContainer(
    overrides: [
      voiceRecorderProvider.overrideWithValue(recorder),
      transcriberProvider.overrideWithValue(transcriber),
    ],
  );

  group('starting', () {
    test('records, and says so', () async {
      final container = containerWith();
      addTearDown(container.dispose);

      await container.read(voiceInputControllerProvider.notifier).start();

      final view = container.read(voiceInputControllerProvider);
      expect(view.stage, VoiceStage.recording);
      expect(recorder.started, isTrue);
    });

    test('a release during the microphone opening is kept', () async {
      // The bug that kept the clip from ever reaching the server: the finger
      // came up while `start` was still awaiting the permission or the native
      // session, `stopAndTranscribe` saw «not recording yet» and returned, and
      // the recorder then ran with nobody left to stop it.
      final gate = Completer<void>();
      final slow = _SlowStartRecorder(gate.future);
      final container = ProviderContainer(
        overrides: [
          voiceRecorderProvider.overrideWithValue(slow),
          transcriberProvider.overrideWithValue(transcriber),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);

      final pressed = controller.start();
      final released = controller.stopAndTranscribe();
      gate.complete();
      await pressed;
      await released;

      expect(slow.started, isFalse, reason: 'the recorder must be stopped');
      expect(transcriber.calls, 1, reason: 'the clip must reach the server');
      expect(
        container.read(voiceInputControllerProvider).transcript,
        'سجل خمسين قهوة',
      );
    });

    test('a second press while recording does nothing', () async {
      // The habit itself. Two sessions is the bug; ignoring the second press
      // is the fix, and the visual state is what stops it being pressed.
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);

      await controller.start();
      await controller.start();

      expect(recorder.starts, 1);
    });

    test('a refused microphone is named, not silent', () async {
      recorder.permitted = false;
      final container = containerWith();
      addTearDown(container.dispose);

      await container.read(voiceInputControllerProvider.notifier).start();

      expect(
        container.read(voiceInputControllerProvider).stage,
        VoiceStage.denied,
      );
      expect(recorder.started, isFalse);
    });

    test('the waveform follows the microphone', () async {
      final container = containerWith();
      addTearDown(container.dispose);

      await container.read(voiceInputControllerProvider.notifier).start();
      recorder.levels.add(0.6);
      await Future<void>.delayed(Duration.zero);

      expect(
        container.read(voiceInputControllerProvider).amplitude,
        closeTo(0.6, 0.001),
      );
    });
  });

  group('finishing', () {
    test('the transcript is offered, not sent', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);

      await controller.start();
      await controller.stopAndTranscribe();

      final view = container.read(voiceInputControllerProvider);
      expect(view.transcript, 'سجل خمسين قهوة');
      expect(view.stage, VoiceStage.idle);
    });

    test('taking the transcript clears it, so it cannot land twice', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);

      await controller.start();
      await controller.stopAndTranscribe();
      controller.transcriptTaken();

      expect(container.read(voiceInputControllerProvider).transcript, isNull);
    });

    test('a clip that was too short becomes a nudge, not an error', () async {
      recorder.stopThrows = const VoiceClipDiscarded(VoiceDiscard.tooShort);
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);

      await controller.start();
      await controller.stopAndTranscribe();

      expect(
        container.read(voiceInputControllerProvider).stage,
        VoiceStage.tooShort,
      );
      // And nothing was paid for: no round trip on a button press.
      expect(transcriber.calls, 0);
    });

    test('silence heard by Whisper reads the same as a short clip', () async {
      transcriber.answer = '   ';
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);

      await controller.start();
      await controller.stopAndTranscribe();

      // The fix is the same — say it again, closer — so the words are too.
      expect(
        container.read(voiceInputControllerProvider).stage,
        VoiceStage.tooShort,
      );
    });

    test('a transcription failure is its own state', () async {
      transcriber.failWith = Exception('offline');
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);

      await controller.start();
      await controller.stopAndTranscribe();

      expect(
        container.read(voiceInputControllerProvider).stage,
        VoiceStage.failed,
      );
    });

    test('the three free voice questions used is not a failure', () async {
      transcriber.failWith = const FunctionException(
        status: 402,
        details: <String, dynamic>{'error': 'no_voice_today', 'message': 'x'},
      );
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);

      await controller.start();
      await controller.stopAndTranscribe();

      expect(
        container.read(voiceInputControllerProvider).stage,
        VoiceStage.outOfVoiceToday,
      );
    });

    test('any other 402 is still a failure', () async {
      transcriber.failWith = const FunctionException(
        status: 402,
        details: <String, dynamic>{'error': 'no_attempts'},
      );
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);

      await controller.start();
      await controller.stopAndTranscribe();

      expect(
        container.read(voiceInputControllerProvider).stage,
        VoiceStage.failed,
      );
    });

    test('stopping when nothing is recording does nothing', () async {
      final container = containerWith();
      addTearDown(container.dispose);

      await container
          .read(voiceInputControllerProvider.notifier)
          .stopAndTranscribe();

      expect(transcriber.calls, 0);
      expect(
        container.read(voiceInputControllerProvider).stage,
        VoiceStage.idle,
      );
    });
  });

  group('out of attempts: an ad pays for the same clip', () {
    const refusal = FunctionException(
      status: 402,
      details: <String, dynamic>{
        'error': 'no_attempts',
        'message': 'رصيدك خلص',
      },
    );
    const instant = <Duration>[Duration.zero, Duration.zero];
    Future<void> noWait(Duration _) async {}

    test('a 402 no_attempts keeps the clip and says so', () async {
      transcriber.failWith = refusal;
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);

      await controller.start();
      await controller.stopAndTranscribe();

      expect(
        container.read(voiceInputControllerProvider).stage,
        VoiceStage.outOfAttempts,
      );
    });

    test('after the ad the same clip is transcribed, once more', () async {
      transcriber.failWith = refusal;
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);
      await controller.start();
      await controller.stopAndTranscribe();
      expect(transcriber.calls, 1);

      transcriber.failWith = null;
      await controller.transcribeAgain(delays: instant, wait: noWait);

      expect(transcriber.calls, 2);
      final view = container.read(voiceInputControllerProvider);
      expect(view.stage, VoiceStage.idle);
      expect(view.transcript, 'سجل خمسين قهوة');
    });

    test('the reward not there yet: tries again, then stays out', () async {
      transcriber.failWith = refusal;
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);
      await controller.start();
      await controller.stopAndTranscribe();

      await controller.transcribeAgain(delays: instant, wait: noWait);

      // One refused first time + both retries.
      expect(transcriber.calls, 3);
      expect(
        container.read(voiceInputControllerProvider).stage,
        VoiceStage.outOfAttempts,
      );
    });

    test(
      'a refused clip raises the ad sheet once; its resend does not',
      () async {
        transcriber.failWith = refusal;
        final container = containerWith();
        addTearDown(container.dispose);
        final raised = <OutOfAttempts>[];
        container.listen(outOfAttemptsSignalProvider, (_, next) {
          if (next != null) raised.add(next);
        });
        final controller = container.read(
          voiceInputControllerProvider.notifier,
        );
        await controller.start();
        await controller.stopAndTranscribe();
        expect(raised.single.kind, AdKind.voice);

        await raised.single.resend();
        // The first try and one more, still refused: nothing else on its own.
        expect(transcriber.calls, 2);
        expect(raised, hasLength(1));
      },
    );

    test('nothing to retry when the clip was never refused', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      await container
          .read(voiceInputControllerProvider.notifier)
          .transcribeAgain(delays: instant, wait: noWait);
      expect(transcriber.calls, 0);
    });
  });

  group('leaving', () {
    test('cancelling stops the capture and keeps nothing', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(voiceInputControllerProvider.notifier);

      await controller.start();
      await controller.cancel();

      expect(recorder.cancels, 1);
      expect(recorder.started, isFalse);
      expect(transcriber.calls, 0);
      expect(
        container.read(voiceInputControllerProvider).stage,
        VoiceStage.idle,
      );
    });

    test('disposing the screen releases the microphone', () async {
      // A back gesture, a tab switch, a sign-out — all of them dispose the
      // provider, and none of them should leave a capture session running
      // behind a screen that has gone.
      final container = containerWith();
      await container.read(voiceInputControllerProvider.notifier).start();

      container.dispose();
      await Future<void>.delayed(Duration.zero);

      expect(recorder.disposed, isTrue);
    });
  });
}
