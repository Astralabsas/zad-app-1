// The mic sheet: what it sends is a voice turn, and a turn that fails says
// so instead of speaking the previous answer again.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/voice/presentation/zad_voice_sheet.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/chat/application/voice_input_controller.dart';
import 'package:zad/shared/chat/domain/chat_message.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/voice/application/barge_in.dart';
import 'package:zad/shared/voice/application/voice_output_controller.dart';
import 'package:zad/shared/voice/data/voice_openers.dart';
import 'package:zad/shared/voice/data/voice_player.dart';
import 'package:zad/shared/voice/data/voice_synthesizer.dart';

class _Chat extends ChatController {
  final sent = <(String, bool)>[];

  @override
  ChatView build() => ChatView(
    messages: <ChatMessage>[
      ChatMessage(
        id: 'old',
        text: 'الرد القديم',
        isUser: false,
        createdAt: DateTime.utc(2026, 9, 27),
      ),
    ],
  );

  @override
  Future<void> send(String raw, {bool viaVoice = false}) async {
    sent.add((raw, viaVoice));
    state = state.copyWith(
      messages: <ChatMessage>[
        ...state.messages,
        ChatMessage(
          id: 'mine',
          text: raw,
          isUser: true,
          createdAt: DateTime.utc(2026, 9, 27, 1),
        ),
      ],
      isAwaitingReply: true,
    );
  }

  void fail() => state = state.copyWith(
    isAwaitingReply: false,
    error: StateError('offline'),
  );

  void answer(String id) => state = state.copyWith(
    isAwaitingReply: false,
    messages: <ChatMessage>[
      ...state.messages,
      ChatMessage(
        id: id,
        text: 'رد $id',
        isUser: false,
        createdAt: DateTime.utc(2026, 9, 27, 2),
      ),
    ],
  );
}

class _Mic extends VoiceInputController {
  @override
  VoiceInputView build() => const VoiceInputView();
}

/// Counts what the sheet asks of the microphone.
class _CountingMic extends VoiceInputController {
  int starts = 0;
  int stops = 0;

  @override
  VoiceInputView build() => const VoiceInputView();

  @override
  Future<void> start() async {
    starts++;
    state = const VoiceInputView(stage: VoiceStage.recording);
  }

  @override
  Future<void> stopAndTranscribe() async {
    stops++;
    state = const VoiceInputView();
  }

  int cancels = 0;

  void hear(double level) =>
      state = VoiceInputView(stage: VoiceStage.recording, amplitude: level);

  @override
  Future<void> cancel() async {
    cancels++;
    state = const VoiceInputView();
  }
}

/// Zad's voice, speaking at a level the test chooses.
class _Out extends VoiceOutputController {
  int stops = 0;

  @override
  VoiceOutputView build() => const VoiceOutputView();

  void speak_({double level = 0.2}) =>
      state = VoiceOutputView(stage: VoiceOutputStage.speaking, level: level);

  void fail_() => state = const VoiceOutputView(failed: true);

  @override
  Future<void> stop() async {
    stops++;
    state = const VoiceOutputView();
  }
}

class _Synth implements VoiceSynthesizer {
  final requested = <String>[];

  @override
  Future<SpokenAudio> synthesize(String text, {String? feelingFrom}) {
    requested.add(text);
    return Completer<SpokenAudio>().future;
  }
}

/// Every opener already kept: the sheet's warm-up asks for nothing.
class _Kept implements VoiceOpenerStore {
  @override
  Future<Uint8List?> read(String key) async => Uint8List(4);

  @override
  Future<void> write(String key, Uint8List pcm) async {}
}

class _Player implements VoicePlayer {
  @override
  Future<void> play(Uint8List wav) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  late _Chat chat;
  late _Synth synth;
  late Directory dir;
  late ZadLocalStore store;

  // The orb and the persona read the device box; opened here, never inside
  // testWidgets, where a Hive write never completes.
  setUp(() async {
    chat = _Chat();
    synth = _Synth();
    dir = await Directory.systemTemp.createTemp('zad_voice_sheet_test');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(
    WidgetTester tester, {
    _CountingMic? mic,
    DateTime Function()? now,
    _Out? out,
    bool bargeIn = false,
    bool child = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatControllerProvider.overrideWith(() => chat),
          voiceInputControllerProvider.overrideWith(
            mic == null ? _Mic.new : () => mic,
          ),
          voiceSynthesizerProvider.overrideWithValue(synth),
          if (out != null)
            voiceOutputControllerProvider.overrideWith(() => out),
          bargeInSwitchProvider.overrideWithValue(bargeIn),
          isChildRoleProvider.overrideWithValue(child),
          kidsModeActiveProvider.overrideWithValue(false),
          voicePlayerProvider.overrideWithValue(_Player()),
          voiceOpenersProvider.overrideWith(
            (ref) => VoiceOpeners(ref.watch(voiceSynthesizerProvider), _Kept()),
          ),
          localStoreProvider.overrideWithValue(store),
          if (now != null) nowProvider.overrideWithValue(now),
          // The ad still mounts with ads off; it just takes no room and
          // never touches the SDK.
          adsAllowedProvider.overrideWithValue(false),
        ],
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: ZadVoiceSheet()),
          ),
        ),
      ),
    );
  }

  testWidgets('a tap starts the recording and the next tap sends it', (
    tester,
  ) async {
    final mic = _CountingMic();
    final clock = DateTime.utc(2026, 12, 13, 12);
    await pump(tester, mic: mic, now: () => clock);
    final button = find.byIcon(Icons.mic);

    // A tap: down and up at once. Recording must go on, not be cut to nothing.
    final tap = await tester.startGesture(tester.getCenter(button));
    await tap.up();
    await tester.pump();
    expect((mic.starts, mic.stops), (1, 0));

    // The second tap ends it and the clip goes to the server.
    final second = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await second.up();
    await tester.pump();
    expect((mic.starts, mic.stops), (1, 1));
  });

  testWidgets('a held press is sent when the finger lifts', (tester) async {
    final mic = _CountingMic();
    var clock = DateTime.utc(2026, 12, 13, 12);
    await pump(tester, mic: mic, now: () => clock);

    final hold = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.mic)),
    );
    clock = clock.add(const Duration(seconds: 1));
    await hold.up();
    await tester.pump();

    expect((mic.starts, mic.stops), (1, 1));
  });

  testWidgets('a question from the sheet goes out as a voice turn', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('حلل مصاريفي'));
    await tester.pump();

    expect(chat.sent, <(String, bool)>[('حلل مصاريفي', true)]);
  });

  testWidgets('a failed turn says so and never re-speaks the last answer', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('حلل مصاريفي'));
    await tester.pump();

    chat.fail();
    await tester.pump();

    expect(find.textContaining('ماقدرتش أوصل لعقل زاد'), findsOneWidget);
    expect(synth.requested, isEmpty, reason: 'nothing spoken, old reply least');
  });

  testWidgets('a reply whose voice failed says so under the sheet', (
    tester,
  ) async {
    final out = _Out();
    await pump(tester, out: out);
    await tester.tap(find.text('حلل مصاريفي'));
    await tester.pump();
    chat.answer('new');
    await tester.pump();
    out.fail_();
    await tester.pump();

    expect(find.text('رد new'), findsOneWidget);
    expect(find.textContaining('الصوت مش متاح دلوقتي'), findsOneWidget);
  });

  testWidgets('waiting for the answer reads as thinking, not as talking', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('حلل مصاريفي'));
    await tester.pump();
    // What the chat does for a voice turn: the reply's speech is set up at
    // once, before a word of it exists.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ZadVoiceSheet)),
    );
    container
        .read(voiceOutputControllerProvider.notifier)
        .speakStreaming(opener: true);
    await tester.pump();
    await tester.pump();

    expect(find.text('زاد بيتكلم…'), findsNothing);
    expect(find.text('بيفكر…'), findsOneWidget);
  });

  testWidgets('every answer from the mic carries its own inline ad', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byType(ZadInlineAd), findsNothing);

    await tester.tap(find.text('حلل مصاريفي'));
    await tester.pump();
    chat.answer('r1');
    await tester.pump();
    expect(find.byType(ZadInlineAd), findsOneWidget);
    final first = tester.widget(find.byType(ZadInlineAd)).key;

    await tester.tap(find.text('اقترح وجبة'));
    await tester.pump();
    chat.answer('r2');
    await tester.pump();
    expect(find.byType(ZadInlineAd), findsOneWidget);
    expect(
      tester.widget(find.byType(ZadInlineAd)).key,
      isNot(first),
      reason: 'a new answer asks for a new ad',
    );
  });

  testWidgets('the wait carries one ad, and the answer takes it over', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('حلل مصاريفي'));
    await tester.pump();
    expect(find.text('بيفكر…'), findsOneWidget);
    expect(find.byType(ZadAiWaitAd), findsOneWidget);

    chat.answer('r1');
    await tester.pump();
    expect(find.byType(ZadInlineAd), findsOneWidget, reason: 'not two');
  });

  testWidgets('a failed turn shows no ad', (tester) async {
    await pump(tester);
    await tester.tap(find.text('حلل مصاريفي'));
    await tester.pump();
    chat.fail();
    await tester.pump();

    expect(find.byType(ZadInlineAd), findsNothing);
  });

  group('barge-in', () {
    Future<void> frames(
      WidgetTester t,
      _CountingMic mic,
      double l,
      int n,
    ) async {
      for (var i = 0; i < n; i++) {
        mic.hear(l);
        await t.pump();
      }
    }

    testWidgets('speech over playback stops it and keeps listening', (
      tester,
    ) async {
      final mic = _CountingMic();
      final out = _Out();
      await pump(tester, mic: mic, out: out, bargeIn: true);
      out.speak_();
      await tester.pump();
      expect(mic.starts, 1, reason: 'the mic opens to hear an interruption');

      await frames(tester, mic, 0.1, 6);
      expect(out.stops, 0);
      await frames(tester, mic, 0.9, 4);

      expect(out.stops, 1);
      expect(mic.cancels, 0, reason: 'the recording goes on as the answer');
    });

    testWidgets("zad's own level alone does not interrupt", (tester) async {
      final mic = _CountingMic();
      final out = _Out();
      await pump(tester, mic: mic, out: out, bargeIn: true);
      out.speak_(level: 0.9);
      await tester.pump();

      await frames(tester, mic, 0.95, 20);

      expect(out.stops, 0);
    });

    testWidgets('the mic closes when zad finishes on its own', (tester) async {
      final mic = _CountingMic();
      final out = _Out();
      await pump(tester, mic: mic, out: out, bargeIn: true);
      out.speak_();
      await tester.pump();
      out.state = const VoiceOutputView();
      await tester.pump();

      expect(mic.cancels, 1);
    });

    testWidgets('a tap interrupts', (tester) async {
      final mic = _CountingMic();
      final out = _Out();
      await pump(tester, mic: mic, out: out);
      out.speak_();
      await tester.pump();
      expect(mic.starts, 0, reason: 'switch off: no listening');

      final tap = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.mic)),
      );
      await tap.up();
      await tester.pump();

      expect(out.stops, greaterThanOrEqualTo(1));
      expect(mic.starts, 1);
    });

    testWidgets('a child account is never listened to', (tester) async {
      final mic = _CountingMic();
      final out = _Out();
      await pump(tester, mic: mic, out: out, bargeIn: true, child: true);
      out.speak_();
      await tester.pump();

      expect(mic.starts, 0);
    });
  });
}
