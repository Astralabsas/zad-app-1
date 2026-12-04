// One voice for a whole reply: the first chunk back decides the provider and
// model, a chunk answered in another voice is asked again in that one, and a
// chunk that fails once is asked again in the same voice.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/chat/application/voice_input_controller.dart';
import 'package:zad/shared/voice/application/voice_output_controller.dart';
import 'package:zad/shared/voice/data/voice_player.dart';
import 'package:zad/shared/voice/data/voice_synthesizer.dart';

typedef _Ask = ({String text, VoiceLock? lock});

class _Synth implements LockingVoiceSynthesizer {
  final asked = <_Ask>[];
  final answers = <Completer<LockedAudio>>[];

  @override
  Future<SpokenAudio> synthesize(String text, {String? feelingFrom}) async =>
      (await synthesizeLocked(text)).audio;

  @override
  Future<LockedAudio> synthesizeLocked(
    String text, {
    String? feelingFrom,
    VoiceLock? lock,
  }) {
    asked.add((text: text, lock: lock));
    final c = Completer<LockedAudio>();
    answers.add(c);
    return c.future;
  }

  void answer(int i, String provider, String? model, {int rate = 24000}) {
    answers[i].complete((
      audio: (
        pcm: Uint8List.fromList(utf8.encode('pcm$i')),
        provider: provider,
      ),
      lock: (provider: provider, model: model),
      rate: rate,
    ));
  }
}

class _Player implements VoicePlayer {
  final played = <Uint8List>[];
  Completer<void>? current;

  @override
  Future<void> play(Uint8List wav) {
    played.add(wav);
    return (current = Completer<void>()).future;
  }

  void finish() {
    if (current case final c? when !c.isCompleted) c.complete();
  }

  @override
  Future<void> stop() async {
    if (current case final c? when !c.isCompleted) c.complete();
  }

  @override
  Future<void> dispose() async {}
}

class _Chat extends ChatController {
  @override
  ChatView build() => const ChatView();
}

class _Mic extends VoiceInputController {
  @override
  VoiceInputView build() => const VoiceInputView();
}

String _pcmOf(Uint8List wav) => utf8.decode(wav.sublist(44));

int _rateOf(Uint8List wav) =>
    ByteData.sublistView(wav).getUint32(24, Endian.little);

void main() {
  late _Synth synth;
  late _Player player;
  late ProviderContainer c;

  setUp(() {
    synth = _Synth();
    player = _Player();
    c = ProviderContainer(
      overrides: [
        voiceSynthesizerProvider.overrideWithValue(synth),
        voicePlayerProvider.overrideWithValue(player),
        voiceInputControllerProvider.overrideWith(_Mic.new),
        chatControllerProvider.overrideWith(_Chat.new),
      ],
    );
    addTearDown(c.dispose);
  });

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  const reply =
      'أول جملة طويلة شوية عشان تبقى لوحدها في حتة. '
      'تاني جملة طويلة شوية برضه عشان تبقى لوحدها في حتة تانية خالص '
      'ومش تتلم مع الأولى في نفس الطلب أبداً لأنها طويلة كفاية فعلاً '
      'زيادة عن اللزوم يعني وكمان شوية كمان شوية عشان نعدي المية.';

  test(
    'a chunk answered in another voice is asked again in the first',
    () async {
      final speaking = c
          .read(voiceOutputControllerProvider.notifier)
          .speak(reply);
      await settle();
      expect(synth.asked.length, 2, reason: 'two chunks ahead, no lock yet');
      expect(synth.asked.every((a) => a.lock == null), isTrue);

      synth.answer(0, 'gemini', 'model-a');
      await settle();
      // The second chunk comes back from Azure: not this reply's voice.
      synth.answer(1, 'azure', null);
      await settle();

      expect(synth.asked.length, 3);
      expect(synth.asked[2].text, synth.asked[1].text);
      expect(synth.asked[2].lock, (provider: 'gemini', model: 'model-a'));

      synth.answer(2, 'gemini', 'model-a');
      await settle();
      player.finish();
      await settle();
      expect(player.played.map(_pcmOf), <String>['pcm0', 'pcm2']);
      player.finish();
      await speaking;
    },
  );

  test('a chunk that fails once is asked again in the same voice', () async {
    final speaking = c
        .read(voiceOutputControllerProvider.notifier)
        .speak(reply);
    await settle();
    synth.answer(0, 'gemini', 'model-a');
    await settle();
    synth.answers[1].completeError(StateError('502'));
    await settle();
    expect(synth.asked.length, 3);
    expect(synth.asked[2].lock, (provider: 'gemini', model: 'model-a'));
    synth.answer(2, 'gemini', 'model-a');
    await settle();
    player.finish();
    await settle();
    expect(player.played.map(_pcmOf), <String>['pcm0', 'pcm2']);
    player.finish();
    await speaking;
  });

  test('the WAV header carries the rate the server reported', () async {
    final speaking = c
        .read(voiceOutputControllerProvider.notifier)
        .speak(reply);
    await settle();
    synth.answer(0, 'gemini', 'model-a', rate: 16000);
    await settle();
    expect(_rateOf(player.played.single), 16000);
    synth.answer(1, 'gemini', 'model-a', rate: 16000);
    player.finish();
    await settle();
    player.finish();
    await speaking;
  });
}
