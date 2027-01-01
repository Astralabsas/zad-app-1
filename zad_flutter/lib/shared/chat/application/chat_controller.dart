/// The conversation's state.
///
/// Two rules shape everything here.
///
/// The customer's message goes on screen and into the box **before** anything
/// is sent. It is their sentence; it is already saved; and the turn behind it
/// can take twenty seconds. A composer that clears only once the server
/// answers loses the text on a bad connection and makes a slow reply look like
/// a dropped one.
///
/// And the agent's tools run on the server. `executed` is a receipt for writes
/// that have already happened inside the turn — this controller never replays
/// them through the repositories, because that would write everything twice.
/// What it does instead is ask the screens holding figures to look again, since
/// the row landed without them.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/brain/data/home_signals_controller.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/application/category_budgets_controller.dart';
import 'package:zad/shared/chat/data/agent_remote.dart';
import 'package:zad/shared/chat/data/chat_repository.dart';
import 'package:zad/shared/chat/domain/agent_screen.dart';
import 'package:zad/shared/chat/domain/agent_turn.dart';
import 'package:zad/shared/chat/domain/chat_message.dart';
import 'package:zad/shared/chat/domain/screen_matcher.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/quota/application/out_of_attempts_signal.dart';
import 'package:zad/shared/quota/application/retry_after_ad.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/voice/application/voice_output_controller.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

/// What the chat screen draws.
class ChatView {
  /// Creates a view.
  const new({
    this.messages = const <ChatMessage>[],
    this.isAwaitingReply = false,
    this.confirming = const <String>{},
    this.checking = false,
    this.error,
  });

  /// The conversation, oldest first.
  final List<ChatMessage> messages;

  /// Whether a turn is in flight.
  final bool isAwaitingReply;

  /// Proposals with a confirmation in flight, by tool name, so one button can
  /// be disabled without freezing the rest of the reply.
  final Set<String> confirming;

  /// The server is holding the first reply while it checks it is final text
  /// (`{status: "checking"}`); the empty bubble then reads «جاري التحقق…».
  final bool checking;

  /// The last failure worth a word.
  final Object? error;

  /// Whether there is nothing to show.
  bool get isEmpty => messages.isEmpty;

  /// A copy with the given fields replaced.
  ChatView copyWith({
    List<ChatMessage>? messages,
    bool? isAwaitingReply,
    Set<String>? confirming,
    bool? checking,
    Object? error,
    bool clearError = false,
  }) => ChatView(
    messages: messages ?? this.messages,
    isAwaitingReply: isAwaitingReply ?? this.isAwaitingReply,
    confirming: confirming ?? this.confirming,
    checking: checking ?? this.checking,
    error: clearError ? null : (error ?? this.error),
  );
}

/// Runs the conversation.
class ChatController extends Notifier<ChatView> {
  StreamSubscription<AgentEvent>? _turn;
  // The turn in flight, so a caller that no longer wants its answer (the chef
  // step's cancel) can drop it whole instead of letting it land in the chat.
  ({String mineId, String replyId, Completer<void> done})? _active;
  bool _discarded = false;

  @override
  ChatView build() {
    ref.onDispose(() => unawaited(_turn?.cancel()));
    // Synchronous, from the box. The screen opens on the conversation.
    return ChatView(messages: ref.read(chatRepositoryProvider).all());
  }

  // Mirrors `isAwaitingReply` into [chatAwaitingReplyProvider], so the
  // shell's strip can show «زاد بيفكر…» without building this controller
  // and the box behind it.
  @override
  set state(ChatView value) {
    super.state = value;
    final awaiting = ref.read(chatAwaitingReplyProvider.notifier);
    if (awaiting.state != value.isAwaitingReply) {
      awaiting.state = value.isAwaitingReply;
    }
  }

  /// Sends one message. [viaVoice] marks one the customer spoke: the server
  /// keeps the reply short enough to hear (`voice_mode`), and Zad reads it
  /// aloud when it arrives — Kotlin's voice turn.
  Future<void> send(String raw, {bool viaVoice = false}) async {
    if (openScreenLocally(raw)) return;
    await _send(raw, viaVoice: viaVoice);
  }

  /// True when [raw] is only a screen name («افتح الصيدلية»): the screen is
  /// requested here and no turn goes to the brain.
  bool openScreenLocally(String raw) {
    final screen = matchScreenUtterance(raw);
    if (screen == null) return false;
    ref
        .read(agentCommandProvider.notifier)
        .request(
          AgentAppCommand(screen: screen, action: AgentScreenAction.open),
        );
    return true;
  }

  /// [id] is the failed message being retried, so it keeps its request id.
  Future<void> _send(
    String raw, {
    bool viaVoice = false,
    String? id,
    bool confirmWrites = false,
  }) async {
    final text = raw.trim();
    if (text.isEmpty || !ref.mounted || state.isAwaitingReply) return;

    final repository = ref.read(chatRepositoryProvider);
    final now = ref.read(nowProvider)();

    // The history is taken *before* this message is appended: the server wants
    // what was said previously, and the message itself travels in its own
    // field.
    final history = repository.history();

    final mine = repository.draft(
      text: text,
      isUser: true,
      at: now,
      status: ChatStatus.sending,
      id: id,
    );
    final placeholder = ChatMessage(
      id: '${mine.id}:reply',
      text: '',
      isUser: false,
      createdAt: now,
      status: ChatStatus.sending,
    );

    // On screen first, in the same turn the customer pressed send — before the
    // disk write below and long before a byte goes out.
    state = state.copyWith(
      messages: <ChatMessage>[...state.messages, mine, placeholder],
      isAwaitingReply: true,
      clearError: true,
    );

    await repository.save(mine);
    if (!ref.mounted) return;

    await _run(
      mine: mine,
      placeholder: placeholder,
      history: history,
      viaVoice: viaVoice,
      confirmWrites: confirmWrites,
    );
    _sayIfOut(placeholder.id, viaVoice: viaVoice);
  }

  /// True while [resendAfterAd] sends: that refusal raises no new sheet.
  bool _afterAd = false;

  /// Opens the ad sheet for a fresh turn refused for want of attempts.
  void _sayIfOut(String replyId, {required bool viaVoice}) {
    if (!ref.mounted || _afterAd) return;
    final reply = state.messages.lastOrNull;
    if (reply == null || reply.id != replyId) return;
    if (!(reply.lock?.adCanHelp ?? false)) return;
    ref
        .read(outOfAttemptsSignalProvider.notifier)
        .raise(
          AdKind.chat,
          () => resendAfterAd(
            replyId,
            viaVoice: viaVoice,
            delays: const <Duration>[Duration.zero],
          ),
        );
  }

  /// Sends a failed message again, without making the customer retype it.
  Future<void> retry(String messageId) async {
    final message = state.messages.firstWhere(
      (m) => m.id == messageId,
      orElse: () => throw StateError('no message $messageId to retry'),
    );
    if (!message.isUser || state.isAwaitingReply) return;

    await ref.read(chatRepositoryProvider).remove(messageId);
    if (!ref.mounted) return;
    state = state.copyWith(
      messages: state.messages.where((m) => m.id != messageId).toList(),
    );
    // The same id: the server may have run and charged the first try without
    // the answer arriving, and a retry of it must not be charged again.
    // And its writes may already be done: the server answers with a card to
    // confirm instead of writing again (F4, `confirm_writes`).
    await _send(message.text, id: message.id, confirmWrites: true);
  }

  /// After an ad paid for the reply that came back locked
  /// ([lockedReplyId]), asks the same question again — the customer does not
  /// retype it. The locked reply and the question are replaced by the new
  /// turn; if the reward has not reached the server yet it tries once more
  /// ([retryAfterAd]).
  Future<void> resendAfterAd(
    String lockedReplyId, {
    bool viaVoice = false,
    List<Duration> delays = adRetryDelays,
    Future<void> Function(Duration)? wait,
  }) async {
    if (!ref.mounted || state.isAwaitingReply) return;
    var replyId = lockedReplyId;
    final firstAsk = _askBefore(replyId);
    if (firstAsk == null) return;
    final text = firstAsk.text;
    await retryAfterAd<ChatMessage?>(
      delays: delays,
      wait: wait ?? _pause,
      refusedResult: (reply) => reply?.lock != null,
      run: () async {
        if (!ref.mounted || state.isAwaitingReply) return null;
        final ask = _askBefore(replyId);
        if (ask == null) return null;
        final repository = ref.read(chatRepositoryProvider);
        await repository.remove(ask.id);
        await repository.remove(replyId);
        if (!ref.mounted) return null;
        state = state.copyWith(
          messages: state.messages
              .where((m) => m.id != ask.id && m.id != replyId)
              .toList(),
        );
        _afterAd = true;
        try {
          await send(text, viaVoice: viaVoice);
        } finally {
          _afterAd = false;
        }
        if (!ref.mounted) return null;
        final reply = state.messages.lastOrNull;
        if (reply != null && !reply.isUser) replyId = reply.id;
        return reply;
      },
    );
  }

  static Future<void> _pause(Duration d) => Future<void>.delayed(d);

  /// The question that [replyId] answered.
  ChatMessage? _askBefore(String replyId) {
    final i = state.messages.indexWhere((m) => m.id == replyId);
    if (i <= 0 || state.messages[i].isUser) return null;
    final ask = state.messages[i - 1];
    return ask.isUser ? ask : null;
  }

  void _setChecking(bool value) {
    if (state.checking != value) state = state.copyWith(checking: value);
  }

  Future<void> _run({
    required ChatMessage mine,
    required ChatMessage placeholder,
    required List<AgentHistoryEntry> history,
    bool viaVoice = false,
    bool confirmWrites = false,
  }) async {
    final repository = ref.read(chatRepositoryProvider);
    final completer = Completer<void>();
    var streamed = placeholder;
    // Asked aloud, answered aloud — and started as soon as the first sentence
    // arrives, not after the whole reply has.
    final voice = viaVoice
        ? ref
              .read(voiceOutputControllerProvider.notifier)
              .speakStreaming(messageId: placeholder.id, opener: true)
        : null;

    await _turn?.cancel();
    _discarded = false;
    _active = (mineId: mine.id, replyId: placeholder.id, done: completer);
    _turn = ref
        .read(agentRemoteProvider)
        .turn(
          message: mine.text,
          history: history,
          voiceMode: viaVoice,
          requestId: mine.id,
          confirmWrites: confirmWrites,
          language: resolveTurnLanguageCode(
            explicit: ref.read(appLocaleProvider).languageCode,
            accountLanguage: ref.read(accountLanguageProvider)?.saved,
          ),
        )
        .listen(
          (event) {
            if (!ref.mounted) return;
            switch (event) {
              case AgentChecking():
                _setChecking(true);
              case AgentReset():
                // stream_reset: a retry replaces the reply. Spoken words
                // cannot be taken back; the bubble can.
                streamed = streamed.copyWith(text: '');
                _setChecking(false);
                _replace(streamed);
              case AgentChunk(:final text):
                if (state.checking) _setChecking(false);
                streamed = streamed.copyWith(text: streamed.text + text);
                _replace(streamed);
                voice?.add(text);
              case AgentDone(:final turn):
                _setChecking(false);
                streamed = _settle(streamed, turn);
            }
          },
          onError: (Object error) {
            if (!completer.isCompleted) completer.completeError(error);
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
          cancelOnError: true,
        );

    try {
      await completer.future;
      if (!ref.mounted) return;
      if (_discarded) {
        _discarded = false;
        voice?.cancel();
        return;
      }

      // A stream that finished without ever settling said nothing at all. From
      // the customer's side that is the same as a failure, and it has to read
      // like one rather than leaving an empty bubble on screen.
      if (streamed.status == ChatStatus.sending) {
        throw StateError('the agent returned an empty turn');
      }

      await repository.save(mine.copyWith(status: ChatStatus.done));
      await repository.save(streamed);
      if (!ref.mounted) return;

      // The JSON path (every turn that ran a tool) streams nothing; its reply
      // is spoken whole. Either way the turn is over when the reply is on
      // screen, not when Zad stops talking.
      if (voice != null) {
        if (!voice.heardAnything) voice.add(streamed.text);
        voice.finish();
      }

      state = state.copyWith(
        messages: state.messages
            .map(
              (m) => m.id == mine.id ? m.copyWith(status: ChatStatus.done) : m,
            )
            .toList(),
        isAwaitingReply: false,
      );
    } on Object catch (error) {
      // The reply only says «خطأ غير متوقع»; the log keeps the real cause.
      debugPrint('ZADCHAT-ERR|$error');
      voice?.cancel();
      if (!ref.mounted) return;

      // The customer's words stay, marked, so they can be sent again. The
      // empty reply goes — a blank bubble is worse than no bubble.
      await repository.save(mine.copyWith(status: ChatStatus.failed));
      state = state.copyWith(
        messages: state.messages
            .where((m) => m.id != placeholder.id)
            .map(
              (m) =>
                  m.id == mine.id ? m.copyWith(status: ChatStatus.failed) : m,
            )
            .toList(),
        isAwaitingReply: false,
        error: error,
      );
    }
  }

  /// Drops the turn in flight as if it was never asked: the stream stops, the
  /// question and its placeholder leave the screen and the box, and a reply
  /// that is still on its way is never shown. For a side question (the chef
  /// step's «واقف في حاجة؟») whose asker cancelled.
  Future<void> discardTurn() async {
    final active = _active;
    if (!ref.mounted || active == null || !state.isAwaitingReply) return;
    _discarded = true;
    _active = null;
    await _turn?.cancel();
    _turn = null;
    final repository = ref.read(chatRepositoryProvider);
    await repository.remove(active.mineId);
    await repository.remove(active.replyId);
    if (!ref.mounted) return;
    state = state.copyWith(
      messages: state.messages
          .where((m) => m.id != active.mineId && m.id != active.replyId)
          .toList(),
      isAwaitingReply: false,
    );
    if (!active.done.isCompleted) active.done.complete();
  }

  /// Applies the final frame to the reply on screen.
  ChatMessage _settle(ChatMessage streamed, AgentTurn turn) {
    final settled = streamed.copyWith(
      // The server's own reply wins over what was streamed: on the JSON path
      // nothing was streamed at all, and that is the path every turn that ran
      // a tool takes.
      text: turn.reply.isNotEmpty ? turn.reply : streamed.text,
      status: turn.isEmpty ? ChatStatus.sending : ChatStatus.done,
      executed: turn.executed,
      proposals: turn.proposals,
      memoryAvailable: turn.memoryAvailable,
      specialist: turn.specialist,
      backup: turn.backup,
      // The daily-cap lock offers an ad, so it is not offered where ads are
      // not allowed (kids, a plan without ads): the written reply stands alone.
      lock: (turn.lock?.isDailyCap ?? false) && !ref.read(adsAllowedProvider)
          ? null
          : turn.lock,
    );
    _replace(settled);
    if (turn.touchedMoney) _refreshMoney();
    if (turn.touchedHousehold) _refreshHousehold();
    if (!turn.touchedMoney &&
        !turn.touchedHousehold &&
        turn.executed.any((e) => e.ok)) {
      _refreshOverview();
    }
    // Only the first: two screens pushed from one reply would bury the first
    // under the second before anybody saw it.
    // Kids mode opens nothing: a child reaches no money screen by asking the
    // agent any more than by tapping (Kotlin's kidsModeEffective guard).
    if (turn.appCommands.isNotEmpty && !ref.read(kidsModeActiveProvider)) {
      ref.read(agentCommandProvider.notifier).request(turn.appCommands.first);
    }
    return settled;
  }

  void _replace(ChatMessage message) {
    if (!ref.mounted) return;
    state = state.copyWith(
      messages: state.messages
          .map((m) => m.id == message.id ? message : m)
          .toList(),
    );
  }

  /// Says yes to one of the agent's proposals.
  ///
  /// The tool runs on the server, through the same validation every other tool
  /// goes through. Nothing here writes the row.
  Future<bool> confirm(String messageId, AgentProposal proposal) async {
    if (!ref.mounted || state.confirming.contains(proposal.tool)) return false;

    state = state.copyWith(
      confirming: <String>{...state.confirming, proposal.tool},
      clearError: true,
    );

    try {
      final receipt = await ref
          .read(agentRemoteProvider)
          .confirm(
            tool: proposal.tool,
            input: proposal.input,
            pendingId: proposal.pendingId,
          );
      if (!ref.mounted) return receipt.ok;

      final message = state.messages.firstWhere((m) => m.id == messageId);
      final updated = message.copyWith(
        executed: <AgentExecuted>[...message.executed, receipt],
        // Gone whether it was accepted or refused. A proposal that is still on
        // screen after it has been answered invites a second answer.
        // Only the answered one: two people in one reply are two cards.
        // A card the server already settled (card_already_handled,
        // card_expired, card_missing) goes too: asking again cannot succeed.
        proposals: message.proposals
            .where(
              (p) =>
                  p.tool != proposal.tool ||
                  // A bundle is confirmed with the lines left after the
                  // customer's removals, so its input differs from the card.
                  (proposal.tool != 'bundle' &&
                      jsonEncode(p.input) != jsonEncode(proposal.input)),
            )
            .toList(),
      );
      await ref.read(chatRepositoryProvider).save(updated);
      if (!ref.mounted) return receipt.ok;

      state = state.copyWith(
        messages: state.messages
            .map((m) => m.id == messageId ? updated : m)
            .toList(),
        confirming: {...state.confirming}..remove(proposal.tool),
      );

      if (receipt.ok && receipt.touchedMoney) _refreshMoney();
      if (receipt.ok && receipt.touchedHousehold) _refreshHousehold();
      return receipt.ok;
    } on Object catch (error) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        confirming: {...state.confirming}..remove(proposal.tool),
        error: error,
      );
      return false;
    }
  }

  /// Takes back one of the writes under a reply.
  ///
  /// The receipt is marked only after the server says the row is back; on a
  /// refusal or a failure the button stays and this answers false.
  Future<bool> undo(String messageId, AgentExecuted receipt) async {
    final actionId = receipt.undoId;
    if (!ref.mounted || actionId == null || receipt.undone) return false;
    try {
      final ok = await ref.read(agentRemoteProvider).undo(actionId);
      if (!ok || !ref.mounted) return ok;
      final message = state.messages.firstWhere((m) => m.id == messageId);
      final updated = message.copyWith(
        executed: <AgentExecuted>[
          for (final e in message.executed)
            if (e.undoId == actionId) e.asUndone() else e,
        ],
      );
      await ref.read(chatRepositoryProvider).save(updated);
      if (!ref.mounted) return true;
      _replace(updated);
      if (receipt.touchedMoney) _refreshMoney();
      if (receipt.touchedHousehold) _refreshHousehold();
      return true;
    } on Object {
      return false;
    }
  }

  /// Starts the conversation over.
  Future<void> clear() async {
    await ref.read(chatRepositoryProvider).clear();
    if (ref.mounted) state = const ChatView();
  }

  /// Asks the money screens to look again.
  ///
  /// Invalidated rather than refreshed: `invalidate` marks them stale without
  /// building them, so this cannot fail because some other screen's dependency
  /// is unavailable, and it cannot force a network call from inside a chat
  /// turn either. The budget is refreshed outright because it is the figure
  /// most likely to be on screen behind the chat.
  void _refreshMoney() {
    ref
      ..invalidate(transactionsControllerProvider)
      ..invalidate(categoryBudgetsProvider);
    unawaited(ref.read(budgetControllerProvider.notifier).refresh(force: true));
    _refreshOverview();
  }

  /// «ضيف لبن للمخزون» ran on the server; the pantry, shopping list,
  /// pharmacy, subscriptions, home signals, family and world views on screen
  /// still show the old rows. Marked stale the same way as the money, so each
  /// one reads again the next time it is watched — without a network call from
  /// inside the turn.
  void _refreshHousehold() {
    ref
      ..invalidate(pantryControllerProvider)
      ..invalidate(shoppingControllerProvider)
      ..invalidate(pharmacyControllerProvider)
      ..invalidate(subscriptionsControllerProvider)
      ..invalidate(homeSignalsControllerProvider)
      ..invalidate(familyControllerProvider);
    if (ref.exists(pharmacySyncVersionProvider)) {
      ref.read(pharmacySyncVersionProvider.notifier).bump();
    }
    refreshWorldViewsRef(ref);
  }

  void _refreshOverview() {
    if (ref.exists(homeSignalsControllerProvider)) {
      unawaited(
        ref.read(homeSignalsControllerProvider.notifier).refresh(force: true),
      );
    }
    refreshWorldViewsRef(ref);
  }
}

/// The conversation.
final chatControllerProvider = NotifierProvider<ChatController, ChatView>(
  ChatController.new,
);

/// Whether a chat turn is waiting for its reply. [ChatController] writes it,
/// so watching it never builds the conversation.
final chatAwaitingReplyProvider = NotifierProvider<ChatAwaitingReply, bool>(
  ChatAwaitingReply.new,
);

/// Holds [chatAwaitingReplyProvider]'s value.
class ChatAwaitingReply extends Notifier<bool> {
  @override
  bool build() => false;
}

/// A question another screen wants to put in the composer.
///
/// Only put there, never sent: the customer reads it, edits it if they like,
/// and sends it themselves — the same rule as the voice transcript. Nothing
/// outside the chat starts a model call on its own.
class ChatPrefill extends Notifier<String?> {
  @override
  String? build() => null;

  /// Offers [text] to the composer; a blank offer is no offer.
  void offer(String text) {
    final t = text.trim();
    if (t.isNotEmpty) state = t;
  }

  /// The composer has it.
  void taken() => state = null;
}

/// The question waiting for the composer, if any.
final chatPrefillProvider = NotifierProvider<ChatPrefill, String?>(
  ChatPrefill.new,
);

/// A screen the agent asked to open, stamped so that the same command twice
/// in a row is still two requests.
typedef AgentCommandRequest = ({int serial, AgentAppCommand command});

/// The screen the agent last asked for. The chat screen listens and opens it
/// — a listener, not a read, so a request made while the chat was closed is
/// not carried out later, out of context, when it reopens.
class AgentCommands extends Notifier<AgentCommandRequest?> {
  var _serial = 0;

  @override
  AgentCommandRequest? build() => null;

  /// Asks for [command].
  void request(AgentAppCommand command) =>
      state = (serial: ++_serial, command: command);
}

/// The agent's latest screen request.
final agentCommandProvider =
    NotifierProvider<AgentCommands, AgentCommandRequest?>(AgentCommands.new);
