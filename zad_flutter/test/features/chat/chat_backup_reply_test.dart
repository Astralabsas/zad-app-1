// Plan 3.2: a reply the backup model wrote says so in one quiet line under the
// bubble, and never inside the message text.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/chat/presentation/chat_screen.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/chat/application/voice_input_controller.dart';
import 'package:zad/shared/chat/domain/agent_turn.dart';
import 'package:zad/shared/chat/domain/chat_message.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

import '../../support/quiet_household.dart';

const String _line = 'رد مختصر: بكرة الصبح زاد يرجع بكامل تركيزه';

class _Chat extends ChatController {
  new(this.reply);

  final ChatMessage reply;

  @override
  ChatView build() => ChatView(messages: <ChatMessage>[reply]);
}

class _Voice extends VoiceInputController {
  @override
  VoiceInputView build() => const VoiceInputView();
}

Future<void> _show(WidgetTester tester, Map<String, dynamic> server) async {
  final turn = AgentTurn.fromJson(server);
  final reply = ChatMessage(
    id: 'r',
    text: turn.reply,
    isUser: false,
    createdAt: DateTime.utc(2026, 12, 26, 20),
    backup: turn.backup,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...quietOrbOverrides,
        // A cached reply keeps the line after the app is reopened.
        chatControllerProvider.overrideWith(
          () => _Chat(ChatMessage.fromJson(reply.toJson())),
        ),
        voiceInputControllerProvider.overrideWith(_Voice.new),
        accountTimeZoneProvider.overrideWithValue('Asia/Riyadh'),
      ],
      child: MaterialApp(
        theme: ZadTheme.light(),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: ChatScreen(),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  testWidgets('a backup reply carries the line under the bubble', (
    tester,
  ) async {
    final server = <String, dynamic>{'reply': 'عندك رز.', 'backup': true};
    await _show(tester, server);
    expect(find.text('عندك رز.'), findsOneWidget);
    expect(find.text(_line), findsOneWidget);
  });

  testWidgets('a full reply, or an older server, shows nothing', (
    tester,
  ) async {
    await _show(tester, <String, dynamic>{'reply': 'عندك رز.'});
    expect(find.text('عندك رز.'), findsOneWidget);
    expect(find.text(_line), findsNothing);
  });
}
