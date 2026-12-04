// The chat's WhatsApp-style extras: ticks that follow the server's receipts,
// «بيكتب…», presence that shows only what the server lets this viewer see,
// and the typing signal from the composer.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_chat_screen.dart';
import 'package:zad/features/family/presentation/family_chat_tab.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_chat_state.dart';
import 'package:zad/shared/family/domain/family_life.dart';

import '../../support/quiet_household.dart';

final DateTime _now = DateTime.utc(2026, 11, 29, 12);

class _Family extends FamilyController {
  new(this.family);
  final Family family;
  @override
  FamilyView build() => FamilyView(status: InFamily(family), userId: 'me');
  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  new(this.chat);
  final FamilyChatState chat;
  final List<bool> typing = <bool>[];
  final List<bool> visible = <bool>[];

  @override
  FamilyLifeView build() => FamilyLifeView(
    isLoading: false,
    chat: chat,
    messages: const <FamilyMessage>[
      FamilyMessage(
        id: 'mine',
        senderId: 'm1',
        message: 'رسالتي',
        type: FamilyMessageType.text,
      ),
    ],
  );

  @override
  Future<void> refresh() async {}

  @override
  void setChatVisible({required bool visible}) => this.visible.add(visible);

  @override
  void typingChanged({required bool hasText}) => typing.add(hasText);
}

FamilyMember _member(String id, FamilyRole role) => FamilyMember(
  id: id,
  userId: id == 'm1' ? 'me' : 'u$id',
  role: role,
  alias: id == 'm2'
      ? 'بسمة'
      : id == 'm3'
      ? 'جمال'
      : id,
);

void main() {
  late Directory dir;
  late ZadLocalStore store;
  late _Life life;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_chat_extras');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(
    WidgetTester tester,
    FamilyChatState chat, {
    bool screen = false,
  }) async {
    final me = _member('m1', FamilyRole.admin);
    final family = Family(
      id: 'f1',
      inviteCode: 'ZAD-1A2B3C4D5E',
      members: <FamilyMember>[
        me,
        _member('m2', FamilyRole.member),
        _member('m3', FamilyRole.member),
      ],
    );
    life = _Life(chat);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          nowProvider.overrideWithValue(() => _now),
          familyControllerProvider.overrideWith(() => _Family(family)),
          familyLifeControllerProvider.overrideWith(() => life),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          localStoreProvider.overrideWithValue(store),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: screen
              ? const FamilyChatScreen()
              : Scaffold(
                  body: FamilyChatTab(family: family, me: me),
                ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Semantics tickOf(WidgetTester tester) => tester.widget<Semantics>(
    find
        .ancestor(
          of: find.byKey(const ValueKey<String>('chat-ticks')),
          matching: find.byType(Semantics),
        )
        .first,
  );

  testWidgets('my message shows the tick the server reported', (tester) async {
    await pump(tester, const FamilyChatState());
    expect(tickOf(tester).properties.label, 'اتبعتت');
    await tester.pumpWidget(const SizedBox());

    await pump(
      tester,
      const FamilyChatState(
        receipts: <String, MessageReceipt>{
          'mine': MessageReceipt(recipients: 2, delivered: 2, read: 1),
        },
      ),
    );
    expect(tickOf(tester).properties.label, 'وصلت');
    await tester.pumpWidget(const SizedBox());

    await pump(
      tester,
      const FamilyChatState(
        receipts: <String, MessageReceipt>{
          'mine': MessageReceipt(recipients: 2, delivered: 2, read: 2),
        },
      ),
    );
    expect(tickOf(tester).properties.label, 'اتقرت');
  });

  testWidgets('tapping the ticks lists who read it and who only got it', (
    tester,
  ) async {
    await pump(
      tester,
      FamilyChatState(
        receipts: <String, MessageReceipt>{
          'mine': MessageReceipt(
            recipients: 2,
            delivered: 2,
            read: 1,
            readers: <MessageReader>[
              MessageReader(memberId: 'm2', readAt: _now),
              const MessageReader(memberId: 'm3'),
            ],
          ),
        },
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-ticks')));
    await tester.pumpAndSettle();
    expect(find.text('قرأها'), findsOneWidget);
    expect(find.text('وصلت لـ'), findsOneWidget);
    expect(find.text('بسمة'), findsOneWidget);
    expect(find.text('جمال'), findsOneWidget);
  });

  testWidgets('who is typing shows a line, and nobody typing shows none', (
    tester,
  ) async {
    await pump(tester, const FamilyChatState());
    expect(find.byKey(const ValueKey<String>('typing-line')), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await pump(tester, const FamilyChatState(typing: <String>{'m2'}));
    expect(find.text('بسمة بيكتب…'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await pump(tester, const FamilyChatState(typing: <String>{'m2', 'm3'}));
    expect(find.text('2 بيكتبوا…'), findsOneWidget);
  });

  testWidgets('the header counts only members the server answered for', (
    tester,
  ) async {
    await pump(
      tester,
      FamilyChatState(
        lastSeen: <String, DateTime?>{
          'm2': _now.subtract(const Duration(seconds: 30)),
          'm3': null, // hidden by the visibility rules
        },
      ),
      screen: true,
    );
    expect(find.text('واحد متصل دلوقتي'), findsOneWidget);
    // One dot, on the one member seen: nobody else gets one.
    expect(
      find.byKey(const ValueKey<String>('roster-presence-dot')),
      findsOneWidget,
    );
  });

  testWidgets('the header says nothing about presence when nobody is on', (
    tester,
  ) async {
    await pump(
      tester,
      FamilyChatState(
        lastSeen: <String, DateTime?>{
          'm2': _now.subtract(const Duration(minutes: 30)),
        },
      ),
      screen: true,
    );
    expect(find.textContaining('متصل'), findsNothing);
  });

  testWidgets('the header says who is typing', (tester) async {
    await pump(
      tester,
      const FamilyChatState(typing: <String>{'m2'}),
      screen: true,
    );
    // The header's line and the conversation's own line.
    expect(find.text('بسمة بيكتب…'), findsWidgets);
  });

  testWidgets('the tab turns the chat sync on, and off with the tab', (
    tester,
  ) async {
    await pump(tester, const FamilyChatState());
    expect(life.visible, <bool>[true]);
    await tester.pumpWidget(const SizedBox());
    expect(life.visible, <bool>[true, false]);
  });

  testWidgets('typing in the composer signals «بيكتب»; clearing stops it', (
    tester,
  ) async {
    await pump(tester, const FamilyChatState());
    await tester.enterText(find.byType(TextField), 'أهلا');
    await tester.pump();
    expect(life.typing.last, isTrue);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(life.typing.last, isFalse);
  });
}
