/// The family screen's shared life: the live chat, chores, the grocery list,
/// goals and — for a parent — the children's spending.
///
/// Built only while the screen is open (auto-dispose): the chat stream and
/// the presence ping stop when the customer leaves, which is what Kotlin's
/// typing monitor failed to do (it kept polling after the screen closed).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState, WidgetsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart' show newTraceId;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_life_remote.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_chat_state.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// What the tabs draw.
class FamilyLifeView {
  /// Creates a view.
  const new({
    this.messages = const <FamilyMessage>[],
    this.chores = const <Chore>[],
    this.groceries = const <SharedGroceryItem>[],
    this.goals = const <FamilyGoal>[],
    this.trees = const <TasbihaTree>[],
    this.schoolToday = const <SchoolSlot>[],
    this.childrenSpending = const <String, ChildSpending>{},
    this.chat = const FamilyChatState(),
    this.sosAcks = const <String, String>{},
    this.suggestion,
    this.isSuggesting = false,
    this.isZadThinking = false,
    this.isLoading = true,
    this.notice,
    this.noticeSerial = 0,
  });

  /// The chat, oldest first.
  final List<FamilyMessage> messages;

  /// Every chore.
  final List<Chore> chores;

  /// The household's shopping list — the pantry's list, not a second one.
  final List<SharedGroceryItem> groceries;

  /// Savings goals.
  final List<FamilyGoal> goals;

  /// Tasbiha trees.
  final List<TasbihaTree> trees;

  /// A child's lessons today, as the server answered (empty for a parent).
  final List<SchoolSlot> schoolToday;

  /// By child member id; a parent's view only.
  final Map<String, ChildSpending> childrenSpending;

  /// Presence, typing and receipts, from the server's last answer.
  final FamilyChatState chat;

  /// Who confirmed seeing an SOS: message id to the adult's user id.
  final Map<String, String> sosAcks;

  /// A goal زاد suggested, waiting for an admin.
  final GoalSuggestion? suggestion;

  /// Whether زاد is thinking of a goal.
  final bool isSuggesting;

  /// Whether the @Zad assistant is answering a chat question (wait ad cue).
  final bool isZadThinking;

  /// Whether the first read is still out.
  final bool isLoading;

  /// Something to tell the customer once.
  final String? notice;

  /// Bumped with each notice, so the same words twice still show twice.
  final int noticeSerial;

  /// The trees of [userId].
  List<TasbihaTree> treesOf(String userId) =>
      trees.where((t) => t.userId == userId).toList();

  /// A copy with the given fields replaced.
  FamilyLifeView copyWith({
    List<FamilyMessage>? messages,
    List<Chore>? chores,
    List<SharedGroceryItem>? groceries,
    List<FamilyGoal>? goals,
    List<TasbihaTree>? trees,
    List<SchoolSlot>? schoolToday,
    Map<String, ChildSpending>? childrenSpending,
    FamilyChatState? chat,
    Map<String, String>? sosAcks,
    GoalSuggestion? suggestion,
    bool clearSuggestion = false,
    bool? isSuggesting,
    bool? isZadThinking,
    bool? isLoading,
    String? notice,
  }) => FamilyLifeView(
    messages: messages ?? this.messages,
    chores: chores ?? this.chores,
    groceries: groceries ?? this.groceries,
    goals: goals ?? this.goals,
    trees: trees ?? this.trees,
    schoolToday: schoolToday ?? this.schoolToday,
    childrenSpending: childrenSpending ?? this.childrenSpending,
    chat: chat ?? this.chat,
    sosAcks: sosAcks ?? this.sosAcks,
    suggestion: clearSuggestion ? null : (suggestion ?? this.suggestion),
    isSuggesting: isSuggesting ?? this.isSuggesting,
    isZadThinking: isZadThinking ?? this.isZadThinking,
    isLoading: isLoading ?? this.isLoading,
    notice: notice ?? this.notice,
    noticeSerial: notice == null ? noticeSerial : noticeSerial + 1,
  );
}

/// Kotlin's quick replies, in its order, in the sender's language.
List<(ZadIconArt, String)> familyQuickReplies(ZadL10n l) =>
    <(ZadIconArt, String)>[
      (ZadIconArt.heart, l.flqOk),
      (ZadIconArt.car, l.flqSoon),
      (ZadIconArt.cart, l.flqMilk),
      (ZadIconArt.cart, l.flqBread),
      (ZadIconArt.coin, l.flqAllowance),
      (ZadIconArt.pot, l.flqOrderFood),
      (ZadIconArt.star, l.flqWellDone),
      (ZadIconArt.heart, l.flqThanks),
      (ZadIconArt.sun, l.flqBless),
      (ZadIconArt.beads, l.flqTasbih),
    ];

/// Holds the family's shared life and changes it.
class FamilyLifeController extends Notifier<FamilyLifeView> {
  static const Duration _chatPollActive = Duration(seconds: 4);
  static const Duration _chatPollQuiet = Duration(seconds: 20);
  static const Duration _chatActiveWindow = Duration(seconds: 60);
  static const Duration _chatAnswerLimit = Duration(seconds: 45);

  StreamSubscription<List<Map<String, dynamic>>>? _chat;
  Timer? _presence;
  Timer? _chatSync;
  Duration? _chatSyncDelay;
  AppLifecycleListener? _chatLifecycle;
  Timer? _typingIdle;
  bool _chatVisible = false;
  bool _chatForeground = true;
  bool _chatSyncInFlight = false;
  bool _lastChatSyncFailed = false;
  bool _chatStreamReady = false;
  DateTime? _lastChatActivityAt;
  bool _typingSent = false;
  DateTime? _typingAt;
  String? _markedUpTo;
  bool _markedRead = false;

  FamilyLifeRemote get _remote => ref.read(familyLifeRemoteProvider);

  Family? get _family => ref.read(familyControllerProvider).family;

  FamilyMember? get _me {
    final view = ref.read(familyControllerProvider);
    return view.family?.me(view.userId);
  }

  @override
  FamilyLifeView build() {
    final familyId = ref.watch(
      familyControllerProvider.select((v) => v.family?.id),
    );
    ref.onDispose(() {
      unawaited(_chat?.cancel());
      _presence?.cancel();
      _cancelChatSync();
      _detachChatLifecycle();
      _typingIdle?.cancel();
    });
    if (familyId == null) return const FamilyLifeView(isLoading: false);

    _chat = _remote
        .watchMessages(familyId)
        .listen(
          (rows) {
            if (!ref.mounted) return;
            final prevIds = <String>{for (final m in state.messages) m.id};
            final next = <FamilyMessage>[
              for (final r in rows) FamilyMessage.fromJson(r),
            ];
            state = state.copyWith(messages: next);
            if (!_chatStreamReady) {
              _chatStreamReady = true;
              if (next.isNotEmpty) {
                final latestAt = next.last.createdAt;
                if (latestAt != null &&
                    ref.read(nowProvider)().difference(latestAt) <
                        _chatActiveWindow) {
                  _noteChatActivity(latestAt);
                }
              }
            } else if (next.any((m) => !prevIds.contains(m.id))) {
              _noteChatActivity();
            }
            unawaited(_markArrived());
          },
          onError: (Object _) {
            // The chat keeps what it has; the next open resubscribes.
          },
        );
    _presence = Timer.periodic(const Duration(minutes: 1), (_) => _touch());
    unawaited(
      Future<void>.microtask(() {
        if (!ref.mounted) return;
        _touch();
        unawaited(refresh());
      }),
    );
    return const FamilyLifeView();
  }

  void _touch() {
    final me = _me;
    if (me != null) unawaited(_remote.touchLastSeen(me.id).catchError((_) {}));
  }

  /// Reads chores, groceries, goals and trees again; a parent's children's
  /// spending too.
  Future<void> refresh() async {
    final family = _family;
    if (family == null) return;
    try {
      unawaited(refreshGroceries());
      // A child reads their chores and timetable from the server's view, not
      // from the tables (the view is what the visibility matrix lets them see).
      var kidChores = <Map<String, dynamic>>[];
      var kidSlots = <Map<String, dynamic>>[];
      final isKid = _me?.role == FamilyRole.child;
      var kidOk = false;
      if (isKid) {
        try {
          final home = await _remote.fetchKidHome();
          kidChores = <Map<String, dynamic>>[
            for (final c in (home['chores'] as List<dynamic>? ?? const []))
              Map<String, dynamic>.from(c as Map),
          ];
          kidSlots = <Map<String, dynamic>>[
            for (final c
                in (home['timetable_today'] as List<dynamic>? ?? const []))
              Map<String, dynamic>.from(c as Map),
          ];
          kidOk = true;
        } on Object {
          kidOk = false;
        }
      }
      final choresRead = kidOk
          ? Future<List<Map<String, dynamic>>>.value(kidChores)
          : _remote.fetchChores(family.id);
      final results = await Future.wait(<Future<List<Map<String, dynamic>>>>[
        choresRead,
        _remote
            .fetchGoals(family.id)
            .catchError((_) => <Map<String, dynamic>>[]),
        _remote
            .fetchTrees(family.id)
            .catchError((_) => <Map<String, dynamic>>[]),
      ]);
      if (!ref.mounted) return;
      state = state.copyWith(
        chores: <Chore>[for (final r in results[0]) Chore.fromJson(r)],
        schoolToday: <SchoolSlot>[
          for (final r in kidSlots) SchoolSlot.fromJson(r),
        ],
        goals: <FamilyGoal>[for (final r in results[1]) FamilyGoal.fromJson(r)],
        trees: <TasbihaTree>[
          for (final r in results[2]) TasbihaTree.fromJson(r),
        ],
        isLoading: false,
      );
    } on Object {
      if (ref.mounted) {
        state = state.copyWith(isLoading: false, notice: _l.flLoadFailed);
      }
    }
    if (ref.read(familyControllerProvider).isAdmin) {
      unawaited(loadChildrenSpending());
    }
  }

  /// Kotlin's `loadChildrenSpending`: each child's spending this cycle against
  /// their own monthly limit, both as the server gives them to the child.
  Future<void> loadChildrenSpending() async {
    final family = _family;
    if (family == null) return;
    final children = family.members
        .where((m) => m.role == FamilyRole.child)
        .toList();
    if (children.isEmpty) return;
    try {
      final rows = await _remote.fetchChildrenSpent(family.id);
      if (!ref.mounted) return;
      final byUser = <Object?, Map<String, dynamic>>{
        for (final r in rows) r['user_id']: r,
      };
      state = state.copyWith(
        childrenSpending: <String, ChildSpending>{
          for (final child in children)
            if (byUser[child.userId] case final r?)
              child.id: ChildSpending(
                monthlyTotal: (r['spent'] as num?)?.toDouble() ?? 0,
                budgetCeiling: (r['monthly_limit'] as num?)?.toDouble() ?? 0,
              ),
        },
      );
    } on Object {
      // A parent's extra view; its absence is not worth a message.
    }
  }

  // ── Chat: receipts, typing, presence ──────────────────────────────────────

  bool get _isChatActive {
    if (_typingSent || state.chat.typing.isNotEmpty) return true;
    final at = _lastChatActivityAt;
    if (at == null) return false;
    final elapsed = ref.read(nowProvider)().difference(at);
    return !elapsed.isNegative && elapsed < _chatActiveWindow;
  }

  Duration get _chatPollDelay => (!_lastChatSyncFailed && _isChatActive)
      ? _chatPollActive
      : _chatPollQuiet;

  void _noteChatActivity([DateTime? at]) {
    final now = ref.read(nowProvider)();
    final stamp = (at != null && !at.isAfter(now)) ? at : now;
    if (_lastChatActivityAt == null || stamp.isAfter(_lastChatActivityAt!)) {
      _lastChatActivityAt = stamp;
    }
    _scheduleChatSync(onlyIfFaster: true);
  }

  void _cancelChatSync() {
    _chatSync?.cancel();
    _chatSync = null;
    _chatSyncDelay = null;
  }

  void _attachChatLifecycle() {
    _detachChatLifecycle();
    try {
      final life = WidgetsBinding.instance.lifecycleState;
      _chatForeground = life == null || life == AppLifecycleState.resumed;
      _chatLifecycle = AppLifecycleListener(onStateChange: _onLifecycleChanged);
    } on Object {
      // Plain Dart test with no Flutter binding: treat as foreground.
      _chatForeground = true;
    }
  }

  void _detachChatLifecycle() {
    _chatLifecycle?.dispose();
    _chatLifecycle = null;
  }

  void _onLifecycleChanged(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (foreground == _chatForeground) return;
    _chatForeground = foreground;
    if (!_chatVisible) return;
    if (!foreground) {
      _cancelChatSync();
      return;
    }
    unawaited(_markArrived());
    _pollChatState();
  }

  void _scheduleChatSync({bool onlyIfFaster = false}) {
    if (!_chatVisible || !_chatForeground || !ref.mounted) return;
    final delay = _chatPollDelay;
    if (onlyIfFaster) {
      final current = _chatSyncDelay;
      if (current != null && delay >= current) return;
    }
    _chatSync?.cancel();
    _chatSyncDelay = delay;
    _chatSync = Timer(delay, _onChatSyncTick);
  }

  void _onChatSyncTick() {
    _chatSync = null;
    _chatSyncDelay = null;
    if (!_chatVisible || !_chatForeground || !ref.mounted) return;
    if (_chatSyncInFlight) {
      _scheduleChatSync();
      return;
    }
    _pollChatState();
  }

  void _pollChatState() {
    if (!_chatVisible || !_chatForeground || !ref.mounted) return;
    if (_chatSyncInFlight) {
      if (_chatSync == null) _scheduleChatSync();
      return;
    }
    _scheduleChatSync();
    unawaited(refreshChatState());
  }

  /// The chat tab is on screen (true) or gone (false). While it is in the
  /// foreground, the server's chat state is polled every 4 s when active and
  /// every 20 s when quiet (or after a failure); the tab's own timers stop
  /// with it and in the background.
  void setChatVisible({required bool visible}) {
    _chatVisible = visible;
    _cancelChatSync();
    if (visible) {
      _attachChatLifecycle();
      if (_chatForeground) {
        unawaited(_markArrived());
        _pollChatState();
      }
    } else {
      _detachChatLifecycle();
      _stopTyping();
    }
  }

  /// Reads presence, typing and receipts again.
  Future<void> refreshChatState() async {
    final family = _family;
    if (family == null || _chatSyncInFlight) return;
    _chatSyncInFlight = true;
    var failed = false;
    try {
      try {
        // A request that never answers must not stop the polling for good.
        final answer = await _remote
            .chatState(family.id)
            .timeout(_chatAnswerLimit);
        if (!ref.mounted) return;
        state = state.copyWith(chat: FamilyChatState.fromJson(answer));
      } on Object {
        failed = true;
        // The ticks keep their last value; the next poll tries again.
      }
      _lastChatSyncFailed = failed;
      // Who saw the SOS is read even when the chat state failed.
      if (ref.mounted) {
        await _readSosAcks(family.id)
            .timeout(_chatAnswerLimit, onTimeout: () {});
      }
    } finally {
      _chatSyncInFlight = false;
      if (ref.mounted && _chatVisible && _chatForeground) {
        _scheduleChatSync();
      }
    }
  }

  Future<void> _readSosAcks(String familyId) async {
    // Only a family with a call on screen has anything to ask about.
    if (!state.messages.any((m) => m.type == FamilyMessageType.sos)) return;
    try {
      final rows = await _remote.sosAcks(familyId);
      if (!ref.mounted) return;
      state = state.copyWith(
        sosAcks: <String, String>{
          for (final r in rows) '${r['message_id']}': '${r['user_id']}',
        },
      );
    } on Object {
      // The button stays; the next poll tries again.
    }
  }

  /// Says «وصلت» (and «اتقرت» while the chat is open) for what others sent,
  /// once per newest message, or again when the chat has just opened.
  Future<void> _markArrived() async {
    final family = _family;
    final me = _me;
    if (family == null || me == null) return;
    final others = state.messages.where(
      (m) => m.senderId != me.id && !m.isFromZad,
    );
    if (others.isEmpty) return;
    final newest = others.last.id;
    if (_markedUpTo == newest && (_markedRead || !_chatVisible)) return;
    _markedUpTo = newest;
    _markedRead = _chatVisible;
    try {
      await _remote.markChat(family.id, read: _chatVisible);
    } on Object {
      _markedUpTo = null; // try again on the next arrival or poll
    }
  }

  /// The composer's text changed: «بيكتب…» for a few seconds, refreshed at
  /// most every 3 s, and dropped after 5 s without a key.
  void typingChanged({required bool hasText}) {
    final family = _family;
    if (family == null) return;
    if (!hasText) {
      _stopTyping();
      return;
    }
    final now = ref.read(nowProvider)();
    if (!_typingSent || now.difference(_typingAt ?? now).inSeconds >= 3) {
      _typingSent = true;
      _typingAt = now;
      unawaited(_remote.setTyping(family.id, typing: true).catchError((_) {}));
    }
    _scheduleChatSync(onlyIfFaster: true);
    _typingIdle?.cancel();
    _typingIdle = Timer(const Duration(seconds: 5), _stopTyping);
  }

  void _stopTyping() {
    _typingIdle?.cancel();
    _typingIdle = null;
    if (!_typingSent) return;
    _typingSent = false;
    final family = _family;
    if (family != null) {
      unawaited(_remote.setTyping(family.id, typing: false).catchError((_) {}));
    }
  }

  /// Uploads a picture or document and sends it as one message. The path is
  /// `<family id>/<my user id>/<uuid>.<ext>` (what the bucket policy and the
  /// message trigger both demand); the family id comes from my own family,
  /// and the server checks it again.
  Future<bool> sendAttachment({
    required Uint8List bytes,
    required String name,
    required String mime,
    required bool image,
  }) async {
    final family = _family;
    final me = _me;
    final uid = _remote.userId;
    if (family == null || me == null || uid == null) return false;
    if (bytes.isEmpty || bytes.length > ChatAttachment.maxBytes) {
      _say(_l.familyChatAttachTooBig);
      return false;
    }
    final dot = name.lastIndexOf('.');
    final ext = dot > 0 && name.length - dot <= 6
        ? name.substring(dot).toLowerCase()
        : '';
    final path = '${family.id}/$uid/${newTraceId()}$ext';
    try {
      await _remote.uploadAttachment(path, bytes, mime: mime);
      await _remote.sendMessage(
        familyId: family.id,
        senderId: me.id,
        message: name,
        type:
            (image ? FamilyMessageType.image : FamilyMessageType.file).wireName,
        metadata: jsonEncode(<String, dynamic>{
          'path': path,
          'name': name,
          'mime': mime,
          'size': bytes.length,
        }),
      );
      _noteChatActivity();
      _stopTyping();
      return true;
    } on Object {
      _say(_l.familyChatAttachFailed);
      return false;
    }
  }

  /// A short-lived address for an attachment; null when it cannot be had.
  Future<String?> attachmentUrl(String path) async {
    try {
      return await _remote.attachmentUrl(path);
    } on Object {
      return null;
    }
  }

  // ── Chat ──────────────────────────────────────────────────────────────────

  /// Sends a message, then does what Kotlin does with its words: "@زاد" asks
  /// the assistant (or sets a chore, for an admin: "@زاد كلف أحمد يرتب
  /// أوضته"), and "أضف …" puts it on the grocery list.
  Future<bool> send(
    String text, {
    FamilyMessageType type = FamilyMessageType.text,
    String? metadata,
  }) async {
    final family = _family;
    final me = _me;
    final message = text.trim();
    if (family == null || me == null || message.isEmpty) return false;
    try {
      await _remote.sendMessage(
        familyId: family.id,
        senderId: me.id,
        message: message,
        type: type.wireName,
        metadata: metadata,
      );
    } on Object {
      _say(_l.flMessageFailed);
      return false;
    }
    _noteChatActivity();
    _stopTyping();
    if (type != FamilyMessageType.text) return true;

    final mentionsZad = RegExp(
      '@(Zad|زاد)', // l10n: data
      caseSensitive: false,
    );
    if (mentionsZad.hasMatch(message)) {
      final clean = message
          .replaceAll(
            RegExp(r'@(Zad|زاد)\s*', caseSensitive: false), // l10n: data
            '',
          )
          .trim();
      if (wantsGrocery(clean, toZad: true)) {
        await _groceryFromChat(clean);
      } else {
        await _zadTaskOrQuestion(clean);
      }
    } else if (wantsGrocery(message, toZad: false)) {
      await _groceryFromChat(message);
    }
    return true;
  }

  Future<void> _zadSays(String text) async {
    final family = _family;
    if (family == null) return;
    try {
      await _remote.sendMessage(
        familyId: family.id,
        senderId: kZadSenderId,
        message: text,
        type: FamilyMessageType.text.wireName,
      );
      _noteChatActivity();
    } on Object {
      // زاد's reply is a courtesy; the customer's own message already went.
    }
  }

  Future<void> _groceryFromChat(String raw) async {
    final name = groceryName(raw);
    if (name.isEmpty) {
      await _zadSays(_l.flItemUnclear);
      return;
    }
    final added = await addGrocery(name, quiet: true);
    await _zadSays(added ? _l.flItemAdded(name) : _l.flItemError(name));
  }

  Future<void> _zadTaskOrQuestion(String clean) async {
    final family = _family;
    final me = _me;
    if (family == null || me == null) return;
    // l10n: data-begin
    final task = RegExp(r'^(?:كلف|مهمة)\s+(.+)').firstMatch(clean);
    // l10n: data-end
    if (task != null && me.role == FamilyRole.admin) {
      final rest = task.group(1)!.trim();
      final first = rest.split(' ').first;
      final match = family.members
          .where((m) => m.alias == first || m.alias.contains(first))
          .firstOrNull;
      final assignee = match ?? me;
      final title = match != null ? rest.substring(first.length).trim() : rest;
      if (title.isNotEmpty) {
        final ok = await addChore(assignedTo: assignee.id, title: title);
        if (ok) {
          await _zadSays(_l.flTaskAdded(assignee.alias, title));
        }
        return;
      }
    }
    state = state.copyWith(isZadThinking: true);
    try {
      final answer = await _remote.ask(
        'family_assistant',
        ref.read(familyControllerProvider).userId,
        <String, dynamic>{
          // l10n: data-begin
          'message': '${_contextBlock(family, me)}\n\nسؤال العضو: $clean',
          // l10n: data-end
          'role': me.role.wireName,
        },
      );
      if (ref.mounted) state = state.copyWith(isZadThinking: false);
      await _zadSays((answer['text'] as String?) ?? _l.flAiBusy);
    } on Object {
      if (ref.mounted) state = state.copyWith(isZadThinking: false);
      await _zadSays(_l.flAiBusy);
    }
  }

  // Read by the model, not the customer.
  // l10n: data-begin
  /// Kotlin's `buildFamilyContextBlock`: the family's real figures, fenced,
  /// so the assistant answers from them and cannot be redefined by them.
  String _contextBlock(Family family, FamilyMember me) {
    final pendingChores = state.chores.where((c) => !c.isCompleted).toList();
    final pendingGroceries = state.groceries
        .where((g) => !g.isPurchased)
        .toList();
    String aliasOf(String id) =>
        family.members.where((m) => m.id == id).firstOrNull?.alias ?? '?';
    final choresLine = pendingChores.isEmpty
        ? 'لا يوجد'
        : pendingChores
              .take(10)
              .map((c) => '${c.title} (${aliasOf(c.assignedTo)})')
              .join('، ');
    final groceriesLine = pendingGroceries.isEmpty
        ? 'لا يوجد'
        : pendingGroceries.take(15).map((g) => g.itemName).join('، ');
    return <String>[
      _contextHeader,
      'اسم السائل: ${me.alias} | الدور: ${me.role.wireName}',
      'رصيده: ${me.balance}',
      if (me.dailyLimit != null) 'حد الصرف اليومي: ${me.dailyLimit}',
      if (me.weeklyLimit != null) 'حد الصرف الأسبوعي: ${me.weeklyLimit}',
      'عدد أفراد العائلة: ${family.members.length}',
      'المهام المعلقة (${pendingChores.length}): $choresLine',
      'عناصر التسوق المطلوبة (${pendingGroceries.length}): $groceriesLine',
      '=== نهاية البيانات ===',
    ].join('\n');
  }
  // l10n: data-end

  /// A request in the customer's own name: pocket money when [allowance]
  /// (approval adds it to their balance), otherwise a purchase (approval
  /// takes it off).
  Future<bool> requestMoney(
    String what,
    double amount, {
    bool allowance = false,
  }) {
    final request = moneyRequest(
      _l,
      what: what,
      amount: amount,
      allowance: allowance,
    );
    return send(
      request.text,
      type: FamilyMessageType.purchaseRequest,
      metadata: jsonEncode(request.metadata),
    );
  }

  /// The amount from which a request needs two admins; null when off.
  Future<double?> twoOkAbove(String familyId) =>
      _remote.fetchTwoOkAbove(familyId);

  /// Sets that amount (null turns it off). False when the server refused.
  Future<bool> setTwoOkAbove(double? amount) async {
    try {
      final result = await _remote.setTwoOkAbove(amount);
      if (result['ok'] == true) return true;
      _say(switch (result['reason']) {
        'need_two_admins' => _l.twoOkNeedAdmins,
        'not_an_admin' => _l.twoOkAdminOnly,
        _ => _l.twoOkFailed,
      });
    } on Object {
      _say(_l.twoOkFailed);
    }
    return false;
  }

  /// The family's purchase pause, in hours (0 = off).
  Future<int> purchasePause(String familyId) =>
      _remote.fetchPurchasePause(familyId);

  /// An admin turns the 24-hour pause on or off; the new state, or null
  /// when the server refused.
  Future<bool?> setPurchasePause({required bool on}) async {
    try {
      final result = await _remote.setPurchasePause(on: on);
      if (result['ok'] != true) {
        _say(
          result['reason'] == 'not_an_admin'
              ? _l.flPauseAdminOnly
              : _l.flPauseFailed,
        );
        return null;
      }
      return (result['hours'] as num?)?.toInt() == 24;
    } on Object {
      _say(_l.flServerUnreachable);
      return null;
    }
  }

  /// An admin adds pocket money to [member]'s balance, unasked.
  Future<bool> sendAllowance(FamilyMember member, double amount) async {
    try {
      final result = await _remote.sendAllowance(member.id, amount);
      if (result['ok'] != true) {
        _say(switch (result['reason']) {
          'not_an_admin' => _l.flAllowanceAdminOnly,
          'invalid_input' => _l.flAllowanceAmount,
          _ => _l.flAllowanceFailed,
        });
        return false;
      }
      await send(_l.flAllowanceSent(member.alias, _plain(amount)));
      unawaited(ref.read(familyControllerProvider.notifier).refresh());
      return true;
    } on Object {
      _say(_l.flServerUnreachable);
      return false;
    }
  }

  /// A poll: up to six options, closing on its own after [closesIn] (the
  /// server announces the result), or open until closed by hand.
  Future<bool> sendPoll(
    String question,
    List<String> options, {
    Duration? closesIn,
  }) => send(
    question,
    type: FamilyMessageType.poll,
    metadata: jsonEncode(<String, dynamic>{
      'question': question,
      'options': options.take(6).toList(),
      'votes': <String, int>{},
      if (closesIn != null)
        'closes_at': ref
            .read(nowProvider)()
            .toUtc()
            .add(closesIn)
            .toIso8601String(),
    }),
  );

  /// The SOS call.
  Future<bool> sendSos() => send(_l.flSos, type: FamilyMessageType.sos);

  /// «I saw it» on someone's SOS: it stops the escalation to another adult.
  Future<void> ackSos(FamilyMessage sos) async {
    final family = _family;
    if (family == null) return;
    try {
      final result = await _remote.ackSos(sos.id);
      if (!ref.mounted) return;
      if (result['ok'] != true) {
        _say(_l.familyChatSosAckFailed);
        return;
      }
      await _readSosAcks(family.id);
    } on Object {
      _say(_l.familyChatSosAckFailed);
    }
  }

  /// An admin's decision on a request. On approval the server adds an
  /// allowance to the sender's balance or takes a purchase off it (refusing a
  /// purchase the balance cannot cover), and notifies them.
  Future<void> decide(FamilyMessage request, {required bool approve}) async {
    try {
      final result = await _remote.decideRequest(request.id, approve: approve);
      if (result['ok'] != true) {
        _say(switch (result['reason']) {
          'not_an_admin' => _l.flDecideAdminOnly,
          'insufficient_balance' => _l.flDecideNoBalance,
          'needs_second_approval' => _l.twoOkWaiting,
          'cooling_off' => coolingOffMessage(
            _l,
            DateTime.tryParse('${result['ready_at']}'),
            ref.read(nowProvider)(),
          ),
          _ => _l.flDecideFailed,
        });
        return;
      }
      if (result['already'] == true) return;
      await send(
        approve
            ? _l.flApproved(request.message)
            : _l.flRejected(request.message),
      );
      unawaited(ref.read(familyControllerProvider.notifier).refresh());
    } on Object {
      _say(_l.flServerUnreachable);
    }
  }

  /// Pins or unpins.
  Future<void> togglePin(FamilyMessage message) => _patch(
    message.copyWith(isPinned: !message.isPinned),
    () => _remote.setPinned(message.id, pinned: !message.isPinned),
  );

  /// Adds or takes back one [emoji].
  Future<void> react(FamilyMessage message, String emoji) {
    final next = toggledReactions(message.reactions, emoji);
    return _patch(
      message.copyWith(reactions: next),
      () => _remote.setReactions(message.id, next),
    );
  }

  /// Votes on a poll — the member's vote replaces their earlier one. Through
  /// the server only: nobody writes another member's vote.
  Future<void> vote(FamilyMessage poll, int option) async {
    final me = _me;
    if (me == null || poll.pollClosed) return;
    final before = state.messages;
    final meta = <String, dynamic>{
      ...poll.meta,
      'votes': <String, int>{...poll.pollVotes, me.id: option},
    };
    final next = poll.copyWith(metadata: jsonEncode(meta));
    state = state.copyWith(
      messages: <FamilyMessage>[
        for (final m in before)
          if (m.id == poll.id) next else m,
      ],
    );
    String? reason;
    try {
      final result = await _remote.votePoll(poll.id, option);
      if (result['ok'] == true) return;
      reason = '${result['reason']}';
    } on Object {
      reason = null;
    }
    if (!ref.mounted) return;
    state = state.copyWith(
      messages: before,
      notice: reason == 'closed' ? _l.flPollClosed : _l.flVoteFailed,
    );
  }

  /// Closes a poll (its creator or an admin); Zad posts the result.
  Future<void> closePoll(FamilyMessage poll) async {
    try {
      final result = await _remote.closePoll(poll.id);
      if (result['ok'] != true) {
        _say(
          result['reason'] == 'not_allowed'
              ? _l.flPollCloseForbidden
              : _l.flPollCloseFailed,
        );
      }
    } on Object {
      _say(_l.flServerUnreachable);
    }
  }

  Future<void> _patch(FamilyMessage next, Future<void> Function() write) async {
    final before = state.messages;
    state = state.copyWith(
      messages: <FamilyMessage>[
        for (final m in before)
          if (m.id == next.id) next else m,
      ],
    );
    try {
      await write();
    } on Object {
      if (!ref.mounted) return;
      state = state.copyWith(messages: before, notice: _l.flEditNotSaved);
    }
  }

  // ── Chores ────────────────────────────────────────────────────────────────

  /// Sets a chore.
  Future<bool> addChore({
    required String assignedTo,
    required String title,
    String? dueDate,
    double reward = 0,
    int? minutes,
  }) async {
    final family = _family;
    if (family == null || title.trim().isEmpty) return false;
    try {
      await _remote.addChore(
        familyId: family.id,
        assignedTo: assignedTo,
        title: title.trim(),
        dueDate: dueDate,
        reward: reward,
        minutes: minutes,
      );
      await refresh();
      return true;
    } on Object catch (e) {
      _say(
        '$e'.contains('only_admins_set_rewards')
            ? _l.flRewardAdminOnly
            : _l.flChoreNotAdded,
      );
      return false;
    }
  }

  /// This app's strings for the notices below (م٥.٢); Arabic when the
  /// locale cannot be read (a test without the app's providers).
  ZadL10n get _l {
    try {
      return ref.read(zadL10nProvider);
    } on Object {
      return zadL10nArabic;
    }
  }

  /// Every member's chore time and taste, by member id. Empty on failure:
  /// the sheet then starts from the defaults.
  Future<Map<String, ChorePreference>> chorePreferences() async {
    final family = _family;
    if (family == null) return const <String, ChorePreference>{};
    try {
      final rows = await _remote.fetchChorePreferences(family.id);
      return <String, ChorePreference>{
        for (final r in rows)
          (r['member_id'] as String): ChorePreference.fromJson(r),
      };
    } on Object {
      return const <String, ChorePreference>{};
    }
  }

  /// Saves a member's chore time and taste.
  Future<bool> saveChorePreference(ChorePreference pref) async {
    final family = _family;
    if (family == null) return false;
    try {
      await _remote.saveChorePreference(
        familyId: family.id,
        memberId: pref.memberId,
        minutesPerWeek: pref.minutesPerWeek,
        dislikes: pref.dislikes,
        likes: pref.likes,
      );
      _say(_l.choreSaved);
      return true;
    } on Object {
      _say(_l.chorePrefNotSaved);
      return false;
    }
  }

  /// The server's proposed distribution of the open chores; null (and said)
  /// when it could not be read.
  Future<ChorePlan?> planChores() async {
    final family = _family;
    if (family == null) return null;
    try {
      final answer = await _remote.chorePlan(family.id);
      if (answer['ok'] != true) {
        _say(_l.chorePlanFailed);
        return null;
      }
      return ChorePlan.fromJson(answer);
    } on Object {
      _say(_l.choreServerUnreachable);
      return null;
    }
  }

  /// Applies [plan], all of it or none, and reads the chores again.
  Future<bool> applyChorePlan(ChorePlan plan) async {
    final family = _family;
    if (family == null || plan.lines.isEmpty) return false;
    try {
      final result = await _remote.applyChorePlan(family.id, plan.toApply());
      if (result['ok'] != true) {
        _say(switch (result['reason']) {
          'admins_only' => _l.choreAdminsOnly,
          'chore_not_open' => _l.choreNotOpen,
          _ => _l.chorePlanNotApplied,
        });
        return false;
      }
      _say(_l.choreAssignedCount((result['assigned'] as num?)?.toInt() ?? 0));
      await refresh();
      return true;
    } on Object {
      _say(_l.choreServerUnreachable);
      return false;
    }
  }

  // ── E27c: handing a chore over ─────────────────────────────────────────────
  //
  // Every decision (who may hand it over, no money, the answer, the undo) is
  // the server's. These only call it, say its answer in the customer's words
  // and post the chat card.

  /// Hands [title] to [assignee], posts the card in the chat, and reads the
  /// chores again. True when the server accepted it.
  Future<bool> assignChore({
    required FamilyMember assignee,
    required String title,
    String? due,
    int? minutes,
  }) async {
    final family = _family;
    final me = _me;
    if (family == null || me == null) return false;
    try {
      final result = await _remote.assignChore(
        familyId: family.id,
        assigneeMemberId: assignee.id,
        title: title,
        due: due,
        minutes: minutes,
      );
      if (result['ok'] != true) {
        _say(switch (result['reason']) {
          'minor_cannot_assign' => _l.choreAssignMinor,
          'not_allowed' => _l.choreAssignNotAllowed,
          'invalid_title' => _l.choreAssignInvalidTitle,
          _ => _l.choreAssignFailed,
        });
        return false;
      }
      final choreId = result['chore_id'] as String?;
      if (choreId != null) {
        // The card itself is a chat message; the chore's state lives in the
        // chore, so the card never goes stale.
        await send(
          _l.choreAssignMessage(me.alias, assignee.alias, title.trim()),
          type: FamilyMessageType.choreAssign,
          metadata: jsonEncode(<String, dynamic>{'chore_id': choreId}),
        );
      }
      await refresh();
      return true;
    } on Object {
      _say(_l.choreServerUnreachable);
      return false;
    }
  }

  /// The assignee's answer to a handed-over chore.
  Future<bool> respondToChore(
    Chore chore, {
    required bool accept,
    String? reason,
  }) async {
    try {
      final result = await _remote.respondChore(
        chore.id,
        accept: accept,
        reason: reason,
      );
      if (result['ok'] != true) {
        _say(switch (result['reason']) {
          'not_yours' => _l.choreRespondNotYours,
          'not_pending' => _l.choreRespondNotPending,
          _ => _l.choreRespondFailed,
        });
        await refresh();
        return false;
      }
      await refresh();
      return true;
    } on Object {
      _say(_l.choreServerUnreachable);
      return false;
    }
  }

  /// Takes back the hand-over that made [chore] (via `zad_agent_undo`).
  /// True when it worked; the server's refusal is said otherwise.
  Future<bool> undoChoreAssign(Chore chore) async {
    try {
      final actionId = await _remote.choreAssignActionId(chore.id);
      final result = actionId == null
          ? <String, dynamic>{'error': 'no_action_to_undo'}
          : await _remote.undoAction(actionId);
      await refresh();
      if (result['ok'] == true) return true;
      _say(switch (result['error']) {
        'chore_already_answered' || 'chore_completed' => _l.choreUndoAnswered,
        _ => _l.choreUndoFailed,
      });
      return false;
    } on Object {
      _say(_l.choreServerUnreachable);
      return false;
    }
  }

  /// The members ranked for [title], in the server's words; null (and said)
  /// when it could not be read. Nothing is assigned.
  Future<List<ChoreSuggestion>?> suggestForChore(
    String title, {
    int? minutes,
  }) async {
    final family = _family;
    if (family == null) return null;
    try {
      final rows = await _remote.suggestChore(
        familyId: family.id,
        title: title,
        minutes: minutes,
      );
      return <ChoreSuggestion>[
        for (final r in rows) ChoreSuggestion.fromJson(r),
      ];
    } on Object {
      _say(_l.choreSuggestFailed);
      return null;
    }
  }

  /// Sets a member's kind and birth year (the server decides who may).
  Future<bool> setMemberTraits(
    FamilyMember member, {
    String? kind,
    int? birthYear,
    bool clearKind = false,
    bool clearBirthYear = false,
  }) async {
    final family = _family;
    if (family == null) return false;
    try {
      final result = await _remote.setMemberTraits(
        familyId: family.id,
        memberId: member.id,
        kind: kind,
        birthYear: birthYear,
        clearKind: clearKind,
        clearBirthYear: clearBirthYear,
      );
      if (result['ok'] != true) {
        _say(switch (result['reason']) {
          'not_allowed' => _l.memberTraitsNotAllowed,
          _ => _l.memberTraitsFailed,
        });
        return false;
      }
      unawaited(ref.read(familyControllerProvider.notifier).refresh());
      _say(_l.memberTraitsSaved);
      return true;
    } on Object {
      _say(_l.choreServerUnreachable);
      return false;
    }
  }

  /// Ticks a chore done (the server pays its reward once), or — an admin
  /// only — reopens it and takes the reward back.
  Future<void> toggleChore(Chore chore) async {
    // A refill task closes only by recording the refill (the server refuses
    // the plain tick), so say where instead of failing.
    if (chore.medicine != null && !chore.isCompleted) {
      _say(_l.medTaskUseCard);
      return;
    }
    try {
      final result = chore.isCompleted
          ? await _remote.reopenChore(chore.id)
          : await _remote.completeChore(chore.id);
      if (result['ok'] != true) {
        _say(switch (result['reason']) {
          'not_an_admin' => _l.flUndoAdminOnly,
          'not_yours' => _l.flChoreNotYours,
          _ => _l.flChoreUpdateFailed,
        });
        return;
      }
      final paid = (result['paid'] as num?)?.toDouble() ?? 0;
      if (!chore.isCompleted && paid > 0) {
        _say(_l.flChorePaid('$paid'));
      }
      await refresh();
      unawaited(ref.read(familyControllerProvider.notifier).refresh());
    } on Object {
      _say(_l.flServerUnreachable);
    }
  }

  // ── Groceries ─────────────────────────────────────────────────────────────
  //
  // The household's shopping list (owner, 2026-10-11): the same rows, cache
  // and outbox as the pantry's list, shared through `family_id` on the server.
  // This tab used to keep `shared_grocery_list`, a second list that the brain
  // never read and a scanned receipt never ticked off.

  /// Reads the household's list again; the cached one shows if that fails.
  /// Also what a live change to the list calls (live_sync.dart).
  Future<void> refreshGroceries() async {
    try {
      await ref.read(shoppingControllerProvider.notifier).refresh();
    } on Object {
      // No list on this device yet, or no network: keep what is shown.
    }
    _showGroceries();
  }

  void _showGroceries() {
    if (!ref.mounted) return;
    try {
      final items = ref.read(shoppingControllerProvider).items;
      state = state.copyWith(
        groceries: <SharedGroceryItem>[
          for (final i in items) SharedGroceryItem.fromShopping(i),
        ],
      );
    } on Object {
      // The list is not reachable here (signed out mid-way): leave it.
    }
  }

  /// Adds a line to the household's list. Queued like any other line, so it
  /// is added offline too.
  Future<bool> addGrocery(String name, {bool quiet = false}) async {
    final clean = name.trim();
    if (_family == null || _me == null || clean.isEmpty) return false;
    try {
      await ref.read(shoppingControllerProvider.notifier).add(clean);
      _showGroceries();
      return true;
    } on Object {
      if (!quiet) _say(_l.flItemNotAdded);
      return false;
    }
  }

  /// Ticks or unticks a line.
  Future<void> toggleGrocery(SharedGroceryItem item) async {
    try {
      final list = ref.read(shoppingControllerProvider.notifier);
      if (item.isPurchased) {
        await list.toggle(item.id, purchased: false);
      } else {
        await list.buy(<String>[item.id]);
      }
      _showGroceries();
    } on Object {
      if (ref.mounted) state = state.copyWith(notice: _l.flEditNotSaved);
    }
  }

  // ── Limits and goals ──────────────────────────────────────────────────────

  /// A parent's daily and weekly caps for [member]; null clears one.
  Future<bool> setSpendLimits(
    FamilyMember member, {
    double? daily,
    double? weekly,
  }) async {
    try {
      final row = await _remote.setSpendLimits(
        member.id,
        daily: daily,
        weekly: weekly,
      );
      if (row == null) {
        _say(_l.flLimitsAdminOnly);
        return false;
      }
      await ref.read(familyControllerProvider.notifier).refresh();
      return true;
    } on Object {
      _say(_l.flLimitsNotSaved);
      return false;
    }
  }

  /// Asks زاد for a family savings goal — on a tap, never on open.
  Future<void> suggestGoal() async {
    final family = _family;
    if (family == null || state.isSuggesting) return;
    state = state.copyWith(isSuggesting: true);
    try {
      final kids = family.members.where((m) => m.role != FamilyRole.admin);
      final answer = await _remote.ask(
        'family_goals_suggest',
        ref.read(familyControllerProvider).userId,
        <String, dynamic>{
          'members': family.members
              .map((m) => '${m.alias}(${m.role.wireName})')
              .join(', '),
          'total_balance': kids.fold<double>(0, (a, m) => a + m.balance),
          'completed_tasks': state.chores.where((c) => c.isCompleted).length,
          'tasbiha_score': state.trees.fold<int>(0, (a, t) => a + t.score),
        },
      );
      if (!ref.mounted) return;
      final suggestion = GoalSuggestion.fromJson(answer);
      state = suggestion.targetAmount > 0
          ? state.copyWith(isSuggesting: false, suggestion: suggestion)
          : state.copyWith(isSuggesting: false, notice: _l.flGoalNoSuggestion);
    } on Object {
      if (ref.mounted) {
        state = state.copyWith(
          isSuggesting: false,
          notice: _l.flGoalNoSuggestion,
        );
      }
    }
  }

  /// Drops the suggestion.
  void clearSuggestion() => state = state.copyWith(clearSuggestion: true);

  /// Makes the suggestion this month's goal.
  Future<void> approveSuggestion() async {
    final family = _family;
    final suggestion = state.suggestion;
    if (family == null || suggestion == null) return;
    final now = ref.read(nowProvider)();
    try {
      await _remote.addGoal(
        familyId: family.id,
        target: suggestion.targetAmount,
        monthYear: '${now.year}-${now.month.toString().padLeft(2, '0')}',
        reward: suggestion.rewardSuggestion.isEmpty
            ? null
            : suggestion.rewardSuggestion,
      );
      state = state.copyWith(clearSuggestion: true);
      await refresh();
    } on Object {
      _say(_l.flGoalNotSaved);
    }
  }

  /// Tells the customer something once (a picker's refusal, from the screen).
  void showNotice(String words) => _say(words);

  void _say(String words) {
    if (ref.mounted) state = state.copyWith(notice: words);
  }
}

// What the message asks for, in the three languages the app speaks. Arabic
// matches anywhere, as Kotlin did; English and Turkish only as a command (the
// verb first in English, last in Turkish), because «need» and «al» turn up in
// ordinary talk. Without «@Zad» only add / ekle count.
final RegExp _arabicGrocery = RegExp('(أضف|نقص|شراء)'); // l10n: data
final RegExp _addCommand = RegExp(
  r'^(?:please\s+)?add\s+|\s+ekle[.!]*$',
  caseSensitive: false,
);
final RegExp _zadCommand = RegExp(
  r'^(?:please\s+)?(?:add|buy|(?:we\s+|i\s+)?need)\s+|'
  r'\s+(?:ekle|al|lazım)[.!]*$', // l10n: data
  caseSensitive: false,
);
final RegExp _listWords = RegExp(
  r'\s+(?:to|on)\s+(?:the\s+|our\s+|my\s+)?(?:(?:shopping|grocery)\s+)?list\b|'
  r'^(?:alışveriş\s+)?listeye\s+', // l10n: data
  caseSensitive: false,
);

/// Whether [text] asks for something on the grocery list; [toZad] when it was
/// addressed to the assistant.
bool wantsGrocery(String text, {required bool toZad}) =>
    _arabicGrocery.hasMatch(text) ||
    (toZad ? _zadCommand : _addCommand).hasMatch(text.trim());

/// The item named in such a message.
String groceryName(String text) {
  final t = text.trim();
  if (_arabicGrocery.hasMatch(t) || !_zadCommand.hasMatch(t)) {
    return t
        .replaceAll(
          RegExp('(أضف|نقص|احتاج|شراء|إلى القائمة|للقائمة)'), // l10n: data
          '',
        )
        .trim();
  }
  return t
      .replaceAll(_listWords, '')
      .replaceAll(_zadCommand, '')
      .replaceAll(RegExp(r'[.!]+$'), '')
      .trim();
}

// l10n: data-begin
const String _contextHeader =
    '=== بيانات العائلة الحقيقية (استخدمها في إجابتك، متختلقش أرقام تانية) ===';
// l10n: data-end

String _plain(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

/// The remote.
final familyLifeRemoteProvider = Provider<FamilyLifeRemote>(
  (ref) => FamilyLifeRemote(ref.watch(supabaseClientProvider)),
);

/// The family's shared life, while the family screen is open.
final NotifierProvider<FamilyLifeController, FamilyLifeView>
familyLifeControllerProvider =
    NotifierProvider.autoDispose<FamilyLifeController, FamilyLifeView>(
      FamilyLifeController.new,
    );
