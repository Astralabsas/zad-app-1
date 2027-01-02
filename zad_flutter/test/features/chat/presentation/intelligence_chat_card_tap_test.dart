// Every tappable thing on the brain screen's chat card, tapped.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/chat/presentation/intelligence_chat_card.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/application/interstitials.dart';
import 'package:zad/shared/chat/application/voice_input_controller.dart';
import 'package:zad/shared/chat/data/agent_remote.dart';
import 'package:zad/shared/chat/data/voice_recorder.dart';
import 'package:zad/shared/chat/domain/agent_turn.dart';
import 'package:zad/shared/chat/domain/chat_message.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/voice/application/voice_output_controller.dart';
import 'package:zad/shared/voice/data/voice_openers.dart';
import 'package:zad/shared/voice/data/voice_player.dart';
import 'package:zad/shared/voice/data/voice_synthesizer.dart';

import '../../../support/tap_app.dart';

const _reply = 'تمام، سجلتها.';
const _ttsKey = 'zad_voice:auto_tts';
const _prompts = <String>[
  'اقترح وصفة من الثلاجة',
  'حلّل مصاريفي الشهر ده',
  'إيه اللي ناقصني أشتريه؟',
  'أوفّر أكتر إزاي الشهر ده؟',
  'اكتشف اشتراكاتي',
  'وجبة صحية سريعة',
];

class _Synth implements VoiceSynthesizer {
  final List<String> spoken = <String>[];

  @override
  Future<SpokenAudio> synthesize(String text, {String? feelingFrom}) async {
    spoken.add(text);
    return (pcm: Uint8List(4), provider: 'gemini');
  }
}

class _Player implements VoicePlayer {
  int played = 0;

  @override
  Future<void> play(Uint8List wav) async => played++;

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class _NoOpeners implements VoiceOpeners {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('none');
}

class _Recorder implements VoiceRecorder {
  final List<String> calls = <String>[];

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<void> start() async => calls.add('start');

  @override
  Future<VoiceClip> stop() async {
    calls.add('stop');
    return VoiceClip(
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
      duration: const Duration(seconds: 1),
    );
  }

  @override
  Future<void> cancel() async {}

  @override
  Stream<double> amplitude() => const Stream<double>.empty();

  @override
  Future<void> dispose() async {}
}

class _NoBreaks implements Interstitials {
  @override
  Future<bool> atBreak(InterstitialBreak kind) async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

http.Response _json(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
);

void main() {
  late Box<String> chat;
  late Box<String> device;
  late _Synth synth;
  late _Player player;
  late _Recorder recorder;
  late List<(String, Map<String, dynamic>)> calls;

  setUpAll(tz_data.initializeTimeZones);

  // In memory: a file-backed Hive write never completes under the fake clock.
  setUp(() async {
    chat = await Hive.openBox<String>('tap_chat', bytes: Uint8List(0));
    device = await Hive.openBox<String>('tap_device', bytes: Uint8List(0));
    synth = _Synth();
    player = _Player();
    recorder = _Recorder();
    calls = <(String, Map<String, dynamic>)>[];
  });

  tearDown(Hive.close);

  Future<void> mount(WidgetTester tester, Widget child) async {
    final server = MockClient((request) async {
      final name = request.url.pathSegments.last;
      // Table reads the screen makes on its own (campaigns).
      if (!request.url.path.startsWith('/functions/')) {
        return _json(<Object>[]);
      }
      calls.add((name, jsonDecode(request.body) as Map<String, dynamic>));
      return _json(
        name == 'zad-brain'
            ? <String, Object>{'ok': true, 'reply': _reply}
            : <String, Object>{'transcript': 'صرفت خمسين'},
      );
    });
    final client = SupabaseClient(
      'http://test.local',
      'anon',
      httpClient: server,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    // The mesh badge and the mascot loop for ever, so the helper's
    // pumpAndSettle needs tickers off; they go back on after it, because
    // Riverpod pauses a widget's providers while they are off.
    final tickers = ValueNotifier<bool>(false);
    await pumpTapApp(
      tester,
      ValueListenableBuilder<bool>(
        valueListenable: tickers,
        builder: (_, enabled, _) => TickerMode(
          enabled: enabled,
          child: Scaffold(body: child),
        ),
      ),
      size: const Size(360, 1600),
      overrides: [
        localStoreProvider.overrideWithValue(
          ZadLocalStore(
            outbox: chat,
            transactions: chat,
            documents: chat,
            chat: chat,
            inventory: chat,
            shopping: chat,
            pharmacy: chat,
            subscriptions: chat,
            device: device,
          ),
        ),
        supabaseClientProvider.overrideWithValue(client),
        agentRemoteProvider.overrideWithValue(
          SupabaseAgentRemote(client, clientFactory: () => server),
        ),
        voiceRecorderProvider.overrideWithValue(recorder),
        voiceSynthesizerProvider.overrideWithValue(synth),
        voicePlayerProvider.overrideWithValue(player),
        voiceOpenersProvider.overrideWithValue(_NoOpeners()),
        accountTimeZoneProvider.overrideWithValue('Asia/Riyadh'),
        adsAllowedProvider.overrideWithValue(false),
        interstitialsProvider.overrideWithValue(_NoBreaks()),
      ],
    );
    tickers.value = true;
    await tester.pump();
  }

  // Long enough for a dialog, the card's unfolding and the list's scroll.
  Future<void> frames(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  // The functions client decodes off the test's fake clock.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await frames(tester);
    }
  }

  Future<void> seed(String id, {List<AgentMemory> memory = const []}) =>
      chat.put(
        id,
        jsonEncode(
          ChatMessage(
            id: id,
            text: 'text $id',
            isUser: false,
            createdAt: DateTime.utc(2026, 11, 14, 10),
            memoryAvailable: memory,
          ).toJson(),
        ),
      );

  void expectTurn(String message, {required bool voice}) {
    final (name, body) = calls.singleWhere((c) => c.$1 == 'zad-brain');
    expect(name, 'zad-brain');
    expect(body['action'], 'agent_turn_stream');
    expect(body['message'], message);
    expect(body['voice_mode'], voice);
    expect(body['language'], 'ar');
  }

  testWidgets('the header calls onToggle and the card opens and folds', (
    tester,
  ) async {
    var expanded = false;
    var toggles = 0;
    await mount(
      tester,
      StatefulBuilder(
        builder: (context, setState) => ChatSectionCard(
          expanded: expanded,
          onToggle: () => setState(() {
            toggles++;
            expanded = !expanded;
          }),
        ),
      ),
    );
    expect(find.byType(ChatTab), findsNothing);

    await tester.tap(find.byIcon(Icons.expand_more));
    await frames(tester);
    expect(toggles, 1);
    expect(find.byType(ChatTab), findsOneWidget);

    await tester.tap(find.byIcon(Icons.expand_less));
    await frames(tester);
    expect(toggles, 2);
    expect(find.byType(ChatTab), findsNothing);
  });

  for (final prompt in _prompts) {
    testWidgets('the quick prompt «$prompt» is sent to the brain', (
      tester,
    ) async {
      await mount(tester, const ChatTab());
      await tester.tap(find.text(prompt));
      await settle(tester);

      expectTurn(prompt, voice: false);
      expect(find.text(prompt), findsOneWidget);
      expect(find.text(_reply), findsOneWidget);
    });
  }

  testWidgets('send posts the typed text, empties the field, reads the reply', (
    tester,
  ) async {
    await mount(tester, const ChatTab());
    await tester.enterText(find.byType(TextField), '  ضيف لبن  ');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await settle(tester);

    expectTurn('ضيف لبن', voice: false);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.text('ضيف لبن'), findsOneWidget);
    expect(find.text(_reply), findsOneWidget);
    expect(synth.spoken.join(), contains('سجلتها'));
    expect(recorder.calls, isEmpty);
  });

  testWidgets('the microphone records, then sends what was heard', (
    tester,
  ) async {
    await mount(tester, const ChatTab());
    await tester.tap(find.byIcon(Icons.mic_none));
    await settle(tester);
    expect(recorder.calls, <String>['start']);
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(calls, isEmpty);

    await tester.tap(find.byIcon(Icons.mic));
    await settle(tester);
    expect(recorder.calls, <String>['start', 'stop']);
    final (name, body) = calls.first;
    expect(name, 'zad-core-intelligence');
    expect(body['action'], 'voice_agent');
    expect(body['payload'], <String, dynamic>{
      'audio_base64': base64Encode(<int>[1, 2, 3]),
      'mime_type': 'audio/m4a',
    });
    expectTurn('صرفت خمسين', voice: true);
    expect(find.text('صرفت خمسين'), findsOneWidget);
    expect(find.byIcon(Icons.mic_none), findsOneWidget);
    expect(synth.spoken.join(), contains('سجلتها'));
  });

  testWidgets('the auto-read switch is saved and silences typed replies', (
    tester,
  ) async {
    await mount(tester, const ChatTab());
    await tester.tap(find.byTooltip('Auto TTS'));
    await tester.pump();
    expect(device.get(_ttsKey), 'false');
    expect(find.byIcon(Icons.volume_off), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ضيف لبن');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await settle(tester);
    expect(find.text(_reply), findsOneWidget);
    expect(synth.spoken, isEmpty);

    await tester.tap(find.byTooltip('Auto TTS'));
    await tester.pump();
    expect(device.get(_ttsKey), 'true');
    expect(find.byIcon(Icons.volume_off), findsNothing);
  });

  testWidgets('«استمع» speaks that bubble', (tester) async {
    await seed('r1');
    await mount(tester, const ChatTab());
    await tester.tap(
      find.byWidgetPredicate((w) => w is Icon && w.semanticLabel == 'استمع'),
    );
    await settle(tester);

    expect(synth.spoken, <String>['text r1']);
    expect(player.played, 1);
    expect(calls, isEmpty);
  });

  testWidgets('the memory line shows the notes and hides them', (tester) async {
    await seed('r1', memory: const <AgentMemory>[AgentMemory(note: 'بيحب')]);
    await mount(tester, const ChatTab());
    expect(find.text('• بيحب'), findsNothing);

    await tester.tap(find.byIcon(Icons.psychology));
    await tester.pump();
    expect(find.text('• بيحب'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.psychology));
    await tester.pump();
    expect(find.text('• بيحب'), findsNothing);
  });

  testWidgets('clear asks first: cancel keeps, confirm empties', (
    tester,
  ) async {
    await seed('r1');
    await mount(tester, const ChatTab());

    await tester.tap(find.text('مسح المحادثة'));
    await frames(tester);
    await tester.tap(find.text('إلغاء'));
    await frames(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('text r1'), findsOneWidget);
    expect(chat.length, 1);

    await tester.tap(find.text('مسح المحادثة'));
    await frames(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, 'مسح المحادثة'),
      ),
    );
    await settle(tester);
    expect(find.text('text r1'), findsNothing);
    expect(chat.isEmpty, isTrue);
    expect(find.text(_prompts.first), findsOneWidget);
  });
}
