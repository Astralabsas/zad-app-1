// The chat's server answer (zad_family_chat_state) as the app reads it:
// ticks, presence that stays null when the server hides it, attachments,
// and how FamilyLifeController polls it (4 s active, 20 s quiet/backoff,
// paused in background, single-flight, stopped on tab leave).
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_life_remote.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_chat_state.dart';
import 'package:zad/shared/family/domain/family_life.dart';

class _Family extends FamilyController {
  @override
  FamilyView build() => const FamilyView(
    status: InFamily(
      Family(
        id: 'f1',
        inviteCode: 'ZAD-1',
        members: <FamilyMember>[
          FamilyMember(
            id: 'm1',
            userId: 'me',
            role: FamilyRole.member,
            alias: 'ماما',
          ),
          FamilyMember(
            id: 'm2',
            userId: 'dad',
            role: FamilyRole.admin,
            alias: 'بابا',
          ),
        ],
      ),
    ),
    userId: 'me',
  );

  @override
  Future<void> refresh() async {}
}

class _ChatServer implements FamilyLifeRemote {
  final StreamController<List<Map<String, dynamic>>> messages =
      StreamController<List<Map<String, dynamic>>>.broadcast();
  int chatStateCalls = 0;
  Future<Map<String, dynamic>> Function()? onChatState;

  @override
  Stream<List<Map<String, dynamic>>> watchMessages(String familyId) =>
      messages.stream;

  @override
  Future<Map<String, dynamic>> chatState(String familyId) {
    chatStateCalls++;
    final handler = onChatState;
    if (handler != null) return handler();
    return Future<Map<String, dynamic>>.value(const <String, dynamic>{});
  }

  @override
  Future<void> sendMessage({
    required String familyId,
    required String senderId,
    required String message,
    required String type,
    String? metadata,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName.toString().contains('fetch')) {
      return Future<List<Map<String, dynamic>>>.value(<Map<String, dynamic>>[]);
    }
    return Future<void>.value();
  }
}

void _go(WidgetTester tester, List<AppLifecycleState> states) =>
    states.forEach(tester.binding.handleAppLifecycleStateChanged);

void _toBackground(WidgetTester tester) => _go(tester, const [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
]);

void _toForeground(WidgetTester tester) => _go(tester, const [
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
]);

void main() {
  test('ticks: sent, delivered, read only when everyone visible read it', () {
    expect(const MessageReceipt(recipients: 2).ticks, ReceiptTicks.sent);
    expect(
      const MessageReceipt(recipients: 2, delivered: 1).ticks,
      ReceiptTicks.delivered,
    );
    expect(
      const MessageReceipt(recipients: 2, delivered: 2, read: 1).ticks,
      ReceiptTicks.delivered,
    );
    expect(
      const MessageReceipt(recipients: 2, delivered: 2, read: 2).ticks,
      ReceiptTicks.read,
    );
    // Nobody can see it (a lone member): never «read».
    expect(const MessageReceipt().ticks, ReceiptTicks.sent);
  });

  test(
    'fromJson reads presence, typing and receipts; null presence stays null',
    () {
      final state = FamilyChatState.fromJson(const <String, dynamic>{
        'presence': <Map<String, dynamic>>[
          <String, dynamic>{
            'member_id': 'm2',
            'last_seen_at': '2026-11-29T10:00:00Z',
          },
          <String, dynamic>{'member_id': 'm3', 'last_seen_at': null},
        ],
        'typing': <String>['m2'],
        'receipts': <String, dynamic>{
          'x1': <String, dynamic>{
            'recipients': 2,
            'delivered': 2,
            'read': 1,
            'readers': <Map<String, dynamic>>[
              <String, dynamic>{
                'member_id': 'm2',
                'read_at': '2026-11-29T10:01:00Z',
              },
              <String, dynamic>{'member_id': 'm3', 'read_at': null},
            ],
          },
        },
      });
      expect(state.lastSeen['m2'], DateTime.utc(2026, 11, 29, 10));
      expect(state.lastSeen.containsKey('m3'), isTrue);
      expect(state.lastSeen['m3'], isNull);
      expect(state.typing, <String>{'m2'});
      final receipt = state.receipts['x1']!;
      expect(receipt.read, 1);
      expect(receipt.readers.first.readAt, isNotNull);
      expect(receipt.readers.last.readAt, isNull);
    },
  );

  test('an empty or odd answer is an empty state, not a crash', () {
    final state = FamilyChatState.fromJson(const <String, dynamic>{
      'presence': 'x',
      'receipts': <String, dynamic>{'a': 3},
    });
    expect(state.lastSeen, isEmpty);
    expect(state.receipts, isEmpty);
  });

  test(
    'an image message reads its attachment; text and broken ones do not',
    () {
      const ok = FamilyMessage(
        id: '1',
        senderId: 'm1',
        message: 'x.jpg',
        type: FamilyMessageType.image,
        metadata:
            '{"path":"f/u/a.jpg","name":"x.jpg","mime":"image/jpeg","size":10}',
      );
      expect(ok.attachment?.path, 'f/u/a.jpg');
      expect(ok.attachment?.size, 10);
      expect(
        const FamilyMessage(
          id: '2',
          senderId: 'm1',
          message: 'hi',
          type: FamilyMessageType.text,
          metadata: '{"path":"f/u/a.jpg","name":"x"}',
        ).attachment,
        isNull,
      );
      expect(
        const FamilyMessage(
          id: '3',
          senderId: 'm1',
          message: 'x',
          type: FamilyMessageType.file,
          metadata: 'not json',
        ).attachment,
        isNull,
      );
      expect(FamilyMessageType.fromWire('FILE'), FamilyMessageType.file);
    },
  );

  group('FamilyLifeController chat polling', () {
    Future<void> runPollTest(
      WidgetTester tester,
      Future<void> Function(
        FamilyLifeController life,
        _ChatServer server,
        Future<void> Function(Duration) advance,
      )
      body,
    ) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      var clock = DateTime.utc(2026, 12, 1, 10);
      final server = _ChatServer();
      final container = ProviderContainer(
        overrides: [
          nowProvider.overrideWithValue(() => clock),
          familyControllerProvider.overrideWith(_Family.new),
          familyLifeRemoteProvider.overrideWithValue(server),
        ],
      );
      try {
        container.listen(familyLifeControllerProvider, (_, _) {});
        await tester.pump();
        final life = container.read(familyLifeControllerProvider.notifier);
        Future<void> advance(Duration d) async {
          // Second by second: the clock and the timers move together.
          for (var i = 0; i < d.inSeconds; i++) {
            clock = clock.add(const Duration(seconds: 1));
            await tester.pump(const Duration(seconds: 1));
          }
        }

        await body(life, server, advance);
      } finally {
        container.dispose();
        await server.messages.close();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      }
    }

    testWidgets('quiet chat asks every 20 s', (tester) async {
      await runPollTest(tester, (life, server, advance) async {
        life.setChatVisible(visible: true);
        await tester.pump();
        expect(server.chatStateCalls, 1);

        await advance(const Duration(seconds: 19));
        expect(server.chatStateCalls, 1);

        await advance(const Duration(seconds: 1));
        expect(server.chatStateCalls, 2);

        await advance(const Duration(seconds: 20));
        expect(server.chatStateCalls, 3);
      });
    });

    testWidgets('a typing answer brings it to 4 s, and failure waits 20 s', (
      tester,
    ) async {
      await runPollTest(tester, (life, server, advance) async {
        server.onChatState = () async => const <String, dynamic>{
          'typing': <String>['m2'],
        };
        life.setChatVisible(visible: true);
        await tester.pump();
        expect(server.chatStateCalls, 1);

        await advance(const Duration(seconds: 4));
        expect(server.chatStateCalls, 2);

        // Failure backs off to 20 s even while typing is still active.
        server.onChatState = () => Future<Map<String, dynamic>>.error('down');
        await advance(const Duration(seconds: 4));
        expect(server.chatStateCalls, 3);

        await advance(const Duration(seconds: 19));
        expect(server.chatStateCalls, 3);

        // Next try succeeds and typing is still set -> back to 4 s.
        server.onChatState = () async => const <String, dynamic>{
          'typing': <String>['m2'],
        };
        await advance(const Duration(seconds: 1));
        expect(server.chatStateCalls, 4);

        await advance(const Duration(seconds: 4));
        expect(server.chatStateCalls, 5);

        // Typing ends -> returns to 20 s quiet cadence.
        server.onChatState = () async => const <String, dynamic>{};
        await advance(const Duration(seconds: 4));
        expect(server.chatStateCalls, 6);

        await advance(const Duration(seconds: 19));
        expect(server.chatStateCalls, 6);

        await advance(const Duration(seconds: 1));
        expect(server.chatStateCalls, 7);
      });
    });

    testWidgets('sent message activates 4 s polling for 60 s', (tester) async {
      await runPollTest(tester, (life, server, advance) async {
        life.setChatVisible(visible: true);
        await tester.pump();
        expect(server.chatStateCalls, 1);

        await life.send('أهلاً');
        await tester.pump();

        await advance(const Duration(seconds: 4));
        expect(server.chatStateCalls, 2);

        // Advance past the 60 s activity window -> back to 20 s.
        await advance(const Duration(seconds: 56));
        final countAt60 = server.chatStateCalls;
        await advance(const Duration(seconds: 19));
        expect(server.chatStateCalls, countAt60);
        await advance(const Duration(seconds: 1));
        expect(server.chatStateCalls, countAt60 + 1);
      });
    });

    testWidgets('background asks nothing and return asks once', (tester) async {
      await runPollTest(tester, (life, server, advance) async {
        life.setChatVisible(visible: true);
        await tester.pump();
        expect(server.chatStateCalls, 1);

        _toBackground(tester);
        await advance(const Duration(seconds: 60));
        expect(server.chatStateCalls, 1);

        _toForeground(tester);
        await tester.pump();
        expect(server.chatStateCalls, 2);

        // Resumes quiet 20 s cadence after returning.
        await advance(const Duration(seconds: 19));
        expect(server.chatStateCalls, 2);
        await advance(const Duration(seconds: 1));
        expect(server.chatStateCalls, 3);
      });
    });

    testWidgets('an unanswered request is not doubled', (tester) async {
      await runPollTest(tester, (life, server, advance) async {
        var pending = Completer<Map<String, dynamic>>();
        server.onChatState = () => pending.future;

        life.setChatVisible(visible: true);
        await tester.pump();
        expect(server.chatStateCalls, 1);

        await advance(const Duration(seconds: 40));
        expect(server.chatStateCalls, 1);

        // Even a foreground return does not start a second concurrent request.
        _toBackground(tester);
        _toForeground(tester);
        await tester.pump();
        expect(server.chatStateCalls, 1);

        // Once it answers, normal polling resumes.
        pending.complete(const <String, dynamic>{});
        await tester.pump();
        pending = Completer<Map<String, dynamic>>();
        await advance(const Duration(seconds: 20));
        expect(server.chatStateCalls, 2);
        pending.complete(const <String, dynamic>{});
        await tester.pump();
      });
    });

    testWidgets('a request that never answers does not stop the polling', (
      tester,
    ) async {
      await runPollTest(tester, (life, server, advance) async {
        server.onChatState = () => Completer<Map<String, dynamic>>().future;
        life.setChatVisible(visible: true);
        await tester.pump();
        expect(server.chatStateCalls, 1);

        server.onChatState = null;
        await advance(const Duration(seconds: 45));
        await advance(const Duration(seconds: 20));
        expect(server.chatStateCalls, 2);
        life.setChatVisible(visible: false);
      });
    });

    testWidgets('leaving the tab stops polling', (tester) async {
      await runPollTest(tester, (life, server, advance) async {
        life.setChatVisible(visible: true);
        await tester.pump();
        expect(server.chatStateCalls, 1);

        life.setChatVisible(visible: false);
        await advance(const Duration(seconds: 60));
        expect(server.chatStateCalls, 1);

        _toBackground(tester);
        _toForeground(tester);
        await tester.pump();
        expect(server.chatStateCalls, 1);
      });
    });
  });
}
