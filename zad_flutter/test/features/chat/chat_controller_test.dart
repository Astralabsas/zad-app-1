// The conversation, and the two claims it must not make.
//
// The first is about time. What the customer typed is theirs and is already
// saved, so it is on screen before a byte goes out — a composer that waits for
// the server loses the text on a bad connection and makes a slow turn look
// like a dropped one. These drive the stream by hand to prove the message is
// there while nothing has arrived.
//
// The second is about who wrote what. The agent's tools run on the server
// inside the turn; `executed` is a receipt for writes that already happened.
// Replaying them through the repositories would double every row the agent
// records, so the controller refreshes the screens instead — and the test that
// matters is the one asserting no transaction was written locally.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/budget/data/budget_repository.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/chat/application/voice_input_controller.dart';
import 'package:zad/shared/chat/data/agent_remote.dart';
import 'package:zad/shared/chat/data/chat_repository.dart';
import 'package:zad/shared/chat/domain/agent_screen.dart';
import 'package:zad/shared/chat/domain/agent_turn.dart';
import 'package:zad/shared/chat/domain/chat_message.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/quota/application/out_of_attempts_signal.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/transactions/data/transactions_remote.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';
import 'package:zad/shared/voice/application/voice_output_controller.dart';
import 'package:zad/shared/voice/data/voice_player.dart';
import 'package:zad/shared/voice/data/voice_synthesizer.dart';

class _FakeAgent implements AgentRemote {
  /// Driven by the test, so a turn can be observed mid-flight.
  StreamController<AgentEvent>? live;

  List<AgentHistoryEntry>? sentHistory;
  String? sentMessage;
  bool? sentVoiceMode;
  String? sentLanguage;
  final sentRequestIds = <String?>[];
  final sentConfirmWrites = <bool>[];

  /// How many turns have been opened.
  int turns = 0;

  AgentExecuted confirmation = const AgentExecuted(
    tool: 'log_transaction',
    summary: 'اتسجلت',
  );
  Exception? confirmFailsWith;
  int confirms = 0;
  final sentPendingIds = <String?>[];

  @override
  Stream<AgentEvent> turn({
    required String message,
    required List<AgentHistoryEntry> history,
    bool voiceMode = false,
    String? requestId,
    bool confirmWrites = false,
    String? language,
  }) {
    sentRequestIds.add(requestId);
    sentConfirmWrites.add(confirmWrites);
    turns++;
    sentMessage = message;
    sentHistory = history;
    sentVoiceMode = voiceMode;
    sentLanguage = language;
    return (live = StreamController<AgentEvent>()).stream;
  }

  @override
  Future<AgentExecuted> confirm({
    required String tool,
    required Map<String, dynamic> input,
    String? pendingId,
  }) async {
    confirms++;
    sentPendingIds.add(pendingId);
    if (confirmFailsWith case final e?) throw e;
    return confirmation;
  }

  bool undoAnswer = true;
  final undone = <String>[];

  @override
  Future<bool> undo(String actionId) async {
    undone.add(actionId);
    return undoAnswer;
  }
}

class _Synth implements VoiceSynthesizer {
  final spoken = <String>[];

  @override
  Future<SpokenAudio> synthesize(String text, {String? feelingFrom}) async {
    spoken.add(text);
    return (pcm: Uint8List(2), provider: 'gemini');
  }
}

class _SilentPlayer implements VoicePlayer {
  @override
  Future<void> play(Uint8List wav) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class _Mic extends VoiceInputController {
  @override
  VoiceInputView build() => const VoiceInputView();
}

class _CountingBudget implements BudgetRemote {
  int fetches = 0;

  @override
  Future<Map<String, dynamic>> fetch({
    required String userId,
    required String timeZone,
  }) {
    fetches++;
    return Future<Map<String, dynamic>>.error(const SocketException('offline'));
  }
}

class _NoTransactions implements TransactionsRemote {
  @override
  Future<Map<String, dynamic>?> updateReturning(
    Map<String, dynamic> patch,
  ) async => null;

  @override
  Future<void> delete(String id) async {}

  @override
  Future<bool> exists(String id) async => false;

  @override
  Future<List<Map<String, dynamic>>> fetchPeriod({
    required String userId,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async => <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>?> upsertReturning(
    Map<String, dynamic> row,
  ) async => row;
}

void main() {
  late Directory dir;
  late Box<String> documents;
  late Box<String> transactions;
  late Box<String> outboxBox;
  late Box<String> chat;
  late _FakeAgent agent;
  late _CountingBudget budget;
  late _Synth synth;

  final now = DateTime.parse('2026-09-20T09:00:00Z');
  var ids = 0;
  // Box names are unique per test. `Hive.deleteFromDisk()` leaves the closed
  // handles in Hive's own registry, so reopening the same name in the next
  // test hands back a box that is already closed — which surfaces as
  // "HiveError: Box has already been closed" from whichever line touches it
  // first, several frames away from the cause.
  var run = 0;

  setUp(() async {
    run++;
    dir = await Directory.systemTemp.createTemp('zad_chat_test');
    Hive.init(dir.path);
    documents = await Hive.openBox<String>('documents$run');
    transactions = await Hive.openBox<String>('transactions$run');
    outboxBox = await Hive.openBox<String>('outbox$run');
    chat = await Hive.openBox<String>('chat$run');
    agent = _FakeAgent();
    budget = _CountingBudget();
    synth = _Synth();
    ids = 0;
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  ProviderContainer containerWith({
    bool kids = false,
    bool ads = true,
    Locale? locale,
  }) {
    late TransactionsRepository txns;
    final outbox = Outbox(
      box: outboxBox,
      send: (entry) => txns.sendQueued(entry),
      clock: () => now,
    );
    txns = TransactionsRepository(
      cache: transactions,
      remote: _NoTransactions(),
      outbox: () => outbox,
      newId: () => 'txn-1',
      signedInUserId: () => 'user-1',
    );

    return ProviderContainer(
      overrides: [
        if (locale != null) appLocaleProvider.overrideWithValue(locale),
        localStoreProvider.overrideWithValue(
          ZadLocalStore(
            outbox: outboxBox,
            transactions: transactions,
            documents: documents,
            chat: chat,
            inventory: chat,
            shopping: chat,
            pharmacy: chat,
            subscriptions: chat,
            device: chat,
          ),
        ),
        nowProvider.overrideWithValue(() => now),
        signedInUserIdProvider.overrideWithValue(() => 'user-1'),
        serverTimeZoneArgumentProvider.overrideWithValue(() => ''),
        transactionsRepositoryProvider.overrideWithValue(txns),
        agentRemoteProvider.overrideWithValue(agent),
        voiceSynthesizerProvider.overrideWithValue(synth),
        voicePlayerProvider.overrideWithValue(_SilentPlayer()),
        voiceInputControllerProvider.overrideWith(_Mic.new),
        kidsModeActiveProvider.overrideWithValue(kids),
        adsAllowedProvider.overrideWithValue(ads),
        chatRepositoryProvider.overrideWithValue(
          ChatRepository(box: chat, newId: () => 'm${ids++}'),
        ),
        budgetRepositoryProvider.overrideWithValue(
          BudgetRepository(
            cache: documents,
            remote: budget,
            signedInUserId: () => 'user-1',
          ),
        ),
      ],
    );
  }

  /// Pumps the event loop until [ready], instead of guessing how many
  /// microtasks a Hive write takes.
  Future<void> until(bool Function() ready) async {
    // By the clock: on a busy machine 200 turns can pass before the disk does.
    final waited = Stopwatch()..start();
    while (!ready() && waited.elapsed < const Duration(seconds: 5)) {
      await Future<void>.delayed(Duration.zero);
    }
    if (!ready()) throw StateError('condition never became true');
  }

  /// A turn that answers in one JSON frame — the path every tool turn takes.
  AgentDone done({
    String reply = 'تمام.',
    List<AgentExecuted> executed = const <AgentExecuted>[],
    List<AgentProposal> proposals = const <AgentProposal>[],
    String? specialist,
  }) => AgentDone(
    AgentTurn(
      reply: reply,
      executed: executed,
      proposals: proposals,
      specialist: specialist,
    ),
  );

  group('asked aloud, answered aloud', () {
    Future<void> turn(ProviderContainer c, {required bool viaVoice}) async {
      final pending = c
          .read(chatControllerProvider.notifier)
          .send('عندي كام في الميزانية؟', viaVoice: viaVoice);
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(done(reply: 'فاضلك ألف جنيه.'));
      await agent.live!.close();
      await pending;
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    test('a spoken message goes in voice mode and the reply is read', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      await turn(container, viaVoice: true);
      expect(agent.sentVoiceMode, isTrue);
      expect(synth.spoken, <String>['فاضلك ألف جنيه.']);
    });

    test('a streamed reply starts speaking before it has finished', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final pending = container
          .read(chatControllerProvider.notifier)
          .send('عندي كام في الميزانية؟', viaVoice: true);
      await until(() => agent.live?.isClosed == false);
      const opening =
          'فاضلك في الميزانية ألف ومية جنيه، وده كويس جداً '
          'بالنسبة لنص الشهر ده لو فضلنا ماشيين كده على طول. ';
      agent.live!
        ..add(const AgentChunk(opening))
        ..add(const AgentChunk('وكمان'));
      await until(() => synth.spoken.isNotEmpty);
      expect(synth.spoken.single, startsWith('فاضلك في الميزانية'));

      agent.live!
        ..add(const AgentChunk(' خلي بالك من الأكل برا.'))
        ..add(
          done(
            reply:
                '$opening'
                'وكمان خلي بالك من الأكل برا.',
          ),
        );
      await agent.live!.close();
      await pending;
      await until(() => synth.spoken.length == 2);
      expect(synth.spoken.last, 'وكمان خلي بالك من الأكل برا.');
    });

    test('a typed message is neither', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      await turn(container, viaVoice: false);
      expect(agent.sentVoiceMode, isFalse);
      expect(synth.spoken, isEmpty);
    });
  });

  group('the agent opens screens', () {
    test('a turn with app_commands asks for the first one, once', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final seen = <AgentCommandRequest?>[];
      container.listen(
        agentCommandProvider,
        (_, next) => seen.add(next),
        fireImmediately: true,
      );

      final pending = container
          .read(chatControllerProvider.notifier)
          .send('وريني مواعيدي بكرة');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(
        AgentDone(
          AgentTurn.fromJson(<String, dynamic>{
            'reply': 'فتحتلك المواعيد.',
            'app_commands': <Map<String, dynamic>>[
              <String, dynamic>{'screen': 'appointments', 'action': 'open'},
              <String, dynamic>{'screen': 'pharmacy', 'action': 'open'},
            ],
          }),
        ),
      );
      await agent.live!.close();
      await pending;

      expect(seen, hasLength(2)); // null, then the one request
      expect(seen.last!.command.screen, AgentScreen.appointments);
    });

    test('kids mode opens nothing', () async {
      final container = containerWith(kids: true);
      addTearDown(container.dispose);

      final pending = container
          .read(chatControllerProvider.notifier)
          .send('وريني الديون اللي عليا');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(
        AgentDone(
          AgentTurn.fromJson(<String, dynamic>{
            'reply': 'تمام.',
            'app_commands': <Map<String, dynamic>>[
              <String, dynamic>{'screen': 'debts', 'action': 'open'},
            ],
          }),
        ),
      );
      await agent.live!.close();
      await pending;

      expect(container.read(agentCommandProvider), isNull);
    });

    test('the same command twice is two requests', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      const cmd = AgentAppCommand(
        screen: AgentScreen.shopping,
        action: AgentScreenAction.open,
      );
      final notifier = container.read(agentCommandProvider.notifier)
        ..request(cmd);
      final first = container.read(agentCommandProvider)!.serial;
      notifier.request(cmd);
      expect(container.read(agentCommandProvider)!.serial, first + 1);
    });

    test('a turn without commands asks for nothing', () async {
      final container = containerWith();
      addTearDown(container.dispose);

      final pending = container
          .read(chatControllerProvider.notifier)
          .send('صرفت ٥٠');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(done());
      await agent.live!.close();
      await pending;

      expect(container.read(agentCommandProvider), isNull);
    });
  });

  group('the message is on screen before the server answers', () {
    test('the customer text is in state and in the box immediately', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);

      // Not awaited: the turn is still open, which is exactly the moment
      // under test.
      // Not awaited, and not pumped either: the state update happens before
      // `send` reaches its first `await`, so the message is on screen in the
      // same turn the customer pressed the button. A delay here would hide
      // exactly the property under test.
      final pending = controller.send('صرفت ٥٠ قهوة');

      final view = container.read(chatControllerProvider);
      expect(view.messages.first.text, 'صرفت ٥٠ قهوة');
      expect(view.messages.first.isUser, isTrue);
      expect(view.isAwaitingReply, isTrue);
      // And a place for the reply to land, so the wait has a shape.
      expect(view.messages.last.isUser, isFalse);
      expect(view.messages.last.isStreaming, isTrue);
      // Saved, not merely displayed.
      expect(
        container.read(chatRepositoryProvider).all().first.text,
        'صرفت ٥٠ قهوة',
      );

      await until(() => agent.live?.isClosed == false);
      agent.live!.add(done());
      await agent.live!.close();
      await pending;
    });

    test('an empty message is not sent', () async {
      final container = containerWith();
      addTearDown(container.dispose);

      await container.read(chatControllerProvider.notifier).send('   ');

      expect(container.read(chatControllerProvider).messages, isEmpty);
      expect(agent.sentMessage, isNull);
    });
  });

  group('receiving a reply', () {
    test(
      'checking shows, a chunk clears it, stream_reset clears the text',
      () async {
        final container = containerWith();
        addTearDown(container.dispose);
        final controller = container.read(chatControllerProvider.notifier);

        final pending = controller.send('سجل ٥٠ جنيه');
        await until(() => agent.live?.isClosed == false);

        agent.live!.add(const AgentChecking());
        await until(() => container.read(chatControllerProvider).checking);

        agent.live!.add(const AgentChunk('فكّرتك'));
        await until(() => !container.read(chatControllerProvider).checking);
        expect(
          container.read(chatControllerProvider).messages.last.text,
          'فكّرتك',
        );

        agent.live!.add(const AgentReset());
        await until(
          () =>
              container.read(chatControllerProvider).messages.last.text.isEmpty,
        );

        agent.live!.add(const AgentChunk('سجلتها'));
        await until(
          () => container
              .read(chatControllerProvider)
              .messages
              .last
              .text
              .isNotEmpty,
        );
        expect(
          container.read(chatControllerProvider).messages.last.text,
          'سجلتها',
        );

        agent.live!.add(done(reply: 'سجلتها'));
        await agent.live!.close();
        await pending;
        expect(container.read(chatControllerProvider).checking, isFalse);
        expect(
          container.read(chatControllerProvider).messages.last.text,
          'سجلتها',
        );
      },
    );

    test('chunks accumulate into the bubble', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);

      final pending = controller.send('عامل إيه؟');
      await until(() => agent.live?.isClosed == false);

      agent.live!.add(const AgentChunk('أهلاً '));
      await until(
        () => container
            .read(chatControllerProvider)
            .messages
            .last
            .text
            .isNotEmpty,
      );
      expect(
        container.read(chatControllerProvider).messages.last.text,
        'أهلاً ',
      );

      agent.live!.add(const AgentChunk('بيك'));
      await until(
        () => container
            .read(chatControllerProvider)
            .messages
            .last
            .text
            .isNotEmpty,
      );
      expect(
        container.read(chatControllerProvider).messages.last.text,
        'أهلاً بيك',
      );

      agent.live!.add(done(reply: 'أهلاً بيك'));
      await agent.live!.close();
      await pending;

      final last = container.read(chatControllerProvider).messages.last;
      expect(last.status, ChatStatus.done);
      expect(container.read(chatControllerProvider).isAwaitingReply, isFalse);
    });

    test('a JSON-only turn still lands — that is every tool turn', () async {
      // The server sends SSE only for a long, clean, tool-free reply. Anything
      // that ran a tool comes back as one JSON object with no chunks at all,
      // and a client built only for the stream would show an empty bubble on
      // exactly the turns that did something.
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);

      final pending = controller.send('سجل ٥٠ قهوة');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(
        done(
          reply: 'سجلتها.',
          executed: const <AgentExecuted>[
            AgentExecuted(tool: 'log_transaction', summary: 'مصروف ٥٠'),
          ],
        ),
      );
      await agent.live!.close();
      await pending;

      final last = container.read(chatControllerProvider).messages.last;
      expect(last.text, 'سجلتها.');
      expect(last.executed.single.summary, 'مصروف ٥٠');
    });

    test(
      'the history sent is what was said before, not this message',
      () async {
        final container = containerWith();
        addTearDown(container.dispose);
        final controller = container.read(chatControllerProvider.notifier);

        var pending = controller.send('الأولى');
        await until(() => agent.live?.isClosed == false);
        agent.live!.add(done(reply: 'رد الأولى'));
        await agent.live!.close();
        await pending;

        pending = controller.send('التانية');
        await until(() => agent.live?.isClosed == false);

        expect(agent.sentMessage, 'التانية');
        expect(agent.sentHistory, hasLength(2));
        expect(agent.sentHistory!.first.role, 'user');
        expect(agent.sentHistory!.first.text, 'الأولى');
        expect(agent.sentHistory!.last.role, 'assistant');

        agent.live!.add(done());
        await agent.live!.close();
        await pending;
      },
    );
  });

  group('a turn that did not arrive', () {
    test('keeps the words, marks them, and drops the empty bubble', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);

      final pending = controller.send('سؤال');
      await until(() => agent.live?.isClosed == false);
      agent.live!.addError(const SocketException('offline'));
      await agent.live!.close();
      await pending;

      final view = container.read(chatControllerProvider);
      expect(view.messages, hasLength(1), reason: 'the blank reply is gone');
      expect(view.messages.single.text, 'سؤال');
      expect(view.messages.single.status, ChatStatus.failed);
      expect(view.isAwaitingReply, isFalse);
      expect(view.error, isNotNull);
    });

    test('an empty turn reads as a failure, not as an empty bubble', () async {
      // A reply with no text, no execution and no proposal is, from the
      // customer's side, the same as the agent having fallen over.
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);

      final pending = controller.send('سؤال');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(done(reply: ''));
      await agent.live!.close();
      await pending;

      final view = container.read(chatControllerProvider);
      expect(view.messages.single.status, ChatStatus.failed);
    });

    test('retry resends without the customer retyping', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);

      var pending = controller.send('سؤال');
      await until(() => agent.live?.isClosed == false);
      agent.live!.addError(const SocketException('offline'));
      await agent.live!.close();
      await pending;

      final failedId = container
          .read(chatControllerProvider)
          .messages
          .single
          .id;
      pending = controller.retry(failedId);
      await until(() => agent.live?.isClosed == false);

      expect(agent.sentMessage, 'سؤال');
      agent.live!.add(done(reply: 'أهلاً'));
      await agent.live!.close();
      await pending;

      final view = container.read(chatControllerProvider);
      expect(view.messages.first.status, ChatStatus.done);
      // One question, not two.
      expect(view.messages.where((m) => m.isUser), hasLength(1));
      // The same request id both times, so the server charges it once.
      expect(agent.sentRequestIds, <String>[failedId, failedId]);
      // The retry may follow a write: the server proposes instead.
      expect(agent.sentConfirmWrites, <bool>[false, true]);
    });
  });

  group('the daily free cap: an ad pays for the same question', () {
    const capped = AgentTurn(
      reply: 'خلصت رسايل النهارده',
      lock: AgentLock(reason: AgentLock.needsAdCredit),
    );
    const instant = <Duration>[Duration.zero, Duration.zero];
    Future<void> noWait(Duration _) async {}

    Future<void> answer(AgentTurn turn) async {
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(AgentDone(turn));
      await agent.live!.close();
    }

    test('the lock is kept on the reply', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);
      final sent = controller.send('سؤال');
      await answer(capped);
      await sent;
      expect(
        container.read(chatControllerProvider).messages.last.lock?.isDailyCap,
        isTrue,
      );
    });

    test('not offered where ads are not allowed', () async {
      final container = containerWith(ads: false);
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);
      final sent = controller.send('سؤال');
      await answer(capped);
      await sent;
      final reply = container.read(chatControllerProvider).messages.last;
      expect(reply.lock, isNull);
      expect(reply.text, 'خلصت رسايل النهارده');
    });

    test('after the ad the question goes again, not retyped', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);
      final sent = controller.send('سؤال');
      await answer(capped);
      await sent;
      final lockedId = container.read(chatControllerProvider).messages.last.id;

      final resent = controller.resendAfterAd(
        lockedId,
        delays: instant,
        wait: noWait,
      );
      await until(() => agent.turns == 2);
      await answer(const AgentTurn(reply: 'أهلاً'));
      await resent;

      expect(agent.sentMessage, 'سؤال');
      final messages = container.read(chatControllerProvider).messages;
      // One question and its real answer; the locked pair is gone.
      expect(messages.map((m) => m.text), <String>['سؤال', 'أهلاً']);
      expect(messages.last.lock, isNull);
    });

    test(
      'a refused turn raises the ad sheet once; its resend does not',
      () async {
        final container = containerWith();
        addTearDown(container.dispose);
        final raised = <OutOfAttempts>[];
        container.listen(outOfAttemptsSignalProvider, (_, next) {
          if (next != null) raised.add(next);
        });
        final controller = container.read(chatControllerProvider.notifier);
        final sent = controller.send('سؤال');
        await answer(capped);
        await sent;
        expect(raised.single.kind, AdKind.chat);
        expect(agent.turns, 1);

        // The reward granted: the same question once, and even refused again it
        // asks for no second sheet and sends nothing more.
        final resent = raised.single.resend();
        await until(() => agent.turns == 2);
        await answer(capped);
        await resent;
        expect(agent.sentMessage, 'سؤال');
        expect(agent.turns, 2);
        expect(raised, hasLength(1));
      },
    );

    test('where ads are not allowed no sheet is raised', () async {
      final container = containerWith(ads: false);
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);
      final sent = controller.send('سؤال');
      await answer(capped);
      await sent;
      expect(container.read(outOfAttemptsSignalProvider), isNull);
    });

    test('the reward not there yet: asks once more, then stops', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);
      final sent = controller.send('سؤال');
      await answer(capped);
      await sent;
      final lockedId = container.read(chatControllerProvider).messages.last.id;

      final resent = controller.resendAfterAd(
        lockedId,
        delays: instant,
        wait: noWait,
      );
      await until(() => agent.turns == 2);
      await answer(capped);
      await until(() => agent.turns == 3);
      await answer(capped);
      await resent;

      expect(agent.turns, 3);
      final messages = container.read(chatControllerProvider).messages;
      expect(messages, hasLength(2));
      expect(messages.last.lock?.isDailyCap, isTrue);
    });
  });

  group('tools the server already ran', () {
    test('are not replayed through the repositories', () async {
      // The write happened inside the turn. Recording it again here would
      // double every transaction the agent logs.
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);

      final pending = controller.send('سجل ٥٠ قهوة');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(
        done(
          executed: const <AgentExecuted>[
            AgentExecuted(tool: 'log_transaction', summary: 'مصروف ٥٠'),
          ],
        ),
      );
      await agent.live!.close();
      await pending;

      expect(
        container.read(transactionsRepositoryProvider).allCached(),
        isEmpty,
      );
      expect(outboxBox.values, isEmpty);
    });

    test('a money tool makes the budget ask the server again', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      container.read(chatControllerProvider);
      final before = budget.fetches;

      final pending = container
          .read(chatControllerProvider.notifier)
          .send('سجل ٥٠ قهوة');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(
        done(
          executed: const <AgentExecuted>[
            AgentExecuted(tool: 'log_transaction', summary: 'مصروف ٥٠'),
          ],
        ),
      );
      await agent.live!.close();
      await pending;
      await Future<void>.delayed(Duration.zero);

      expect(budget.fetches, greaterThan(before));
    });

    test('a reply that touched nothing leaves the budget alone', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      container.read(chatControllerProvider);
      await Future<void>.delayed(Duration.zero);
      final before = budget.fetches;

      final pending = container
          .read(chatControllerProvider.notifier)
          .send('عامل إيه؟');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(done(reply: 'تمام الحمد لله.'));
      await agent.live!.close();
      await pending;
      await Future<void>.delayed(Duration.zero);

      expect(budget.fetches, before);
    });
  });

  group('a proposal is a question, not a write', () {
    test('confirming asks the server and swaps it for a receipt', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);

      final pending = controller.send('اشتريت عيش بـ١٠');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(
        done(
          reply: 'أسجلها؟',
          proposals: const <AgentProposal>[
            AgentProposal(tool: 'log_transaction', summary: 'مصروف ١٠ عيش'),
          ],
        ),
      );
      await agent.live!.close();
      await pending;

      final message = container.read(chatControllerProvider).messages.last;
      expect(message.proposals, hasLength(1));

      expect(
        await controller.confirm(message.id, message.proposals.single),
        isTrue,
      );

      final after = container.read(chatControllerProvider).messages.last;
      expect(agent.confirms, 1);
      expect(after.proposals, isEmpty, reason: 'it was answered');
      expect(after.executed.single.summary, 'اتسجلت');
      // Still the server's write, not this client's.
      expect(
        container.read(transactionsRepositoryProvider).allCached(),
        isEmpty,
      );
    });

    test('answering one of two same-tool cards keeps the other', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);

      final pending = controller.send('ابني يوسف ٧ وبنتي ليلى ٤');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(
        done(
          reply: 'أضيفهم؟',
          proposals: const <AgentProposal>[
            AgentProposal(
              tool: 'add_household_person',
              summary: 'يوسف',
              input: <String, dynamic>{'name': 'يوسف'},
            ),
            AgentProposal(
              tool: 'add_household_person',
              summary: 'ليلى',
              input: <String, dynamic>{'name': 'ليلى'},
            ),
          ],
        ),
      );
      await agent.live!.close();
      await pending;

      final message = container.read(chatControllerProvider).messages.last;
      await controller.confirm(message.id, message.proposals.first);

      final after = container.read(chatControllerProvider).messages.last;
      expect(after.proposals.single.summary, 'ليلى');
    });

    test('a refusal leaves the proposal answered, not pending', () async {
      agent.confirmation = const AgentExecuted(
        tool: 'log_transaction',
        summary: 'مرفوض: مبلغ غير معقول',
        ok: false,
      );
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);

      final pending = controller.send('سجل مليون');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(
        done(
          proposals: const <AgentProposal>[
            AgentProposal(tool: 'log_transaction', summary: 'مصروف مليون'),
          ],
        ),
      );
      await agent.live!.close();
      await pending;

      final message = container.read(chatControllerProvider).messages.last;
      expect(
        await controller.confirm(message.id, message.proposals.single),
        isFalse,
      );

      final after = container.read(chatControllerProvider).messages.last;
      expect(after.proposals, isEmpty);
      expect(after.executed.single.ok, isFalse);
    });

    test('the card keeps its pending_id through the cache', () {
      final card = AgentProposal.fromJson(<String, dynamic>{
        'tool': 'log_transaction',
        'summary': 'مصروف ١٠',
        'input': <String, dynamic>{'amount': 10},
        'pending_id': 'p-1',
      })!;
      expect(card.pendingId, 'p-1');
      final message = ChatMessage.fromJson(
        ChatMessage(
          id: 'm',
          isUser: false,
          text: 'أسجلها؟',
          createdAt: DateTime.utc(2026),
          proposals: <AgentProposal>[card],
        ).toJson(),
      );
      expect(message.proposals.single.pendingId, 'p-1');

      // A card cached before the server sent one still loads, and sends none.
      final old = AgentProposal.fromJson(<String, dynamic>{
        'tool': 'log_transaction',
        'summary': 'مصروف ١٠',
      })!;
      expect(old.pendingId, isNull);
      expect(old.toJson().containsKey('pending_id'), isFalse);
    });

    test('confirm sends the pending_id; an already handled card is answered',
        () async {
      agent.confirmation = const AgentExecuted(
        tool: 'log_transaction',
        summary: 'اتعمل قبل كده',
        ok: false,
        error: 'card_already_handled',
      );
      final container = containerWith();
      addTearDown(container.dispose);
      final controller = container.read(chatControllerProvider.notifier);

      final pending = controller.send('اشتريت عيش بـ١٠');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(
        done(
          proposals: const <AgentProposal>[
            AgentProposal(
              tool: 'log_transaction',
              summary: 'مصروف ١٠ عيش',
              pendingId: 'p-42',
            ),
          ],
        ),
      );
      await agent.live!.close();
      await pending;

      final message = container.read(chatControllerProvider).messages.last;
      expect(message.proposals.single.pendingId, 'p-42');
      expect(
        await controller.confirm(message.id, message.proposals.single),
        isFalse,
      );

      expect(agent.sentPendingIds, <String?>['p-42']);
      final after = container.read(chatControllerProvider).messages.last;
      expect(after.proposals, isEmpty, reason: 'not offered again');
      expect(after.executed.single.error, 'card_already_handled');
      // Survives the cache, so the message is still localized after restart.
      expect(
        AgentExecuted.fromJson(after.executed.single.toJson())!.error,
        'card_already_handled',
      );
    });
  });

  group('undo', () {
    const wrote = AgentExecuted(
      tool: 'log_transaction',
      summary: 'اتسجلت',
      undoId: 'action-1',
    );

    Future<ChatMessage> turn(ProviderContainer c) async {
      final pending = c
          .read(chatControllerProvider.notifier)
          .send('صرفت ٥٠ قهوة');
      await until(() => agent.live?.isClosed == false);
      agent.live!.add(done(executed: const <AgentExecuted>[wrote]));
      await agent.live!.close();
      await pending;
      return c.read(chatControllerProvider).messages.last;
    }

    test('the receipt is marked only once the server took it back', () async {
      final container = containerWith();
      addTearDown(container.dispose);
      final message = await turn(container);
      final controller = container.read(chatControllerProvider.notifier);

      agent.undoAnswer = false;
      expect(await controller.undo(message.id, wrote), isFalse);
      var after = container.read(chatControllerProvider).messages.last;
      expect(after.executed.single.undone, isFalse);

      agent.undoAnswer = true;
      expect(await controller.undo(message.id, wrote), isTrue);
      after = container.read(chatControllerProvider).messages.last;
      expect(after.executed.single.undone, isTrue);
      expect(agent.undone, <String>['action-1', 'action-1']);
    });

    test('the server id and the undone mark survive the cache', () {
      final read = AgentExecuted.fromJson(<String, dynamic>{
        'tool': 'log_transaction',
        'summary': 'x',
        'undo_id': 'action-1',
      })!;
      expect(read.undoId, 'action-1');
      expect(AgentExecuted.fromJson(read.asUndone().toJson())!.undone, isTrue);
    });
  });

  group('locale lock & household sync', () {
    test(
      'forwards the resolved app locale language to AgentRemote.turn',
      () async {
        final container = containerWith(locale: const Locale('en'));
        addTearDown(container.dispose);

        final pending = container
            .read(chatControllerProvider.notifier)
            .send('Paid 120 TRY for lunch');
        await until(() => agent.live?.isClosed == false);
        expect(agent.sentLanguage, 'en');
        agent.live!.add(done());
        await agent.live!.close();
        await pending;
      },
    );

    test(
      'bumps pharmacySyncVersionProvider when a pharmacy tool runs',
      () async {
        final container = containerWith();
        addTearDown(container.dispose);
        expect(container.read(pharmacySyncVersionProvider), 0);

        final pending = container
            .read(chatControllerProvider.notifier)
            .send('add Concor for Mony');
        await until(() => agent.live?.isClosed == false);
        agent.live!.add(
          done(
            executed: const <AgentExecuted>[
              AgentExecuted(tool: 'add_pharmacy_item', summary: 'Added Concor'),
            ],
          ),
        );
        await agent.live!.close();
        await pending;
        expect(container.read(pharmacySyncVersionProvider), 1);
      },
    );
  });
}
