/// The brain's insights on Home.
///
/// Reading them is a database call, never a model call, and Home is the most
/// re-entered screen there is — so a return within five minutes reuses what
/// was fetched, like the bell's list.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/insights/data/insights_repository.dart';
import 'package:zad/shared/insights/domain/insight.dart';

/// What Home draws.
class InsightsView {
  /// Creates a view.
  const new({required this.pending});

  /// Every pending insight still undecided on this phone.
  final List<ZadInsight> pending;

  /// The ones Home shows.
  List<ZadInsight> get onHome => homeInsights(pending);

  /// The ones the notification center shows.
  List<ZadInsight> get onBell => bellInsights(pending);
}

/// Holds the insights.
class InsightsController extends Notifier<InsightsView> {
  /// How long a re-entry reuses what it fetched.
  static const Duration cooldown = Duration(minutes: 5);

  DateTime? _lastFetch;
  bool _fetching = false;

  /// Cards already reported shown in this run, so a rebuild does not touch
  /// the queue again.
  final Set<String> _reportedSeen = <String>{};

  @override
  InsightsView build() {
    unawaited(Future<void>.microtask(() => ref.mounted ? refresh() : null));
    return InsightsView(pending: ref.read(insightsRepositoryProvider).cached());
  }

  /// Reads them again, unless inside the cooldown and [force] is false.
  Future<void> refresh({bool force = false}) async {
    if (_fetching || !ref.mounted) return;
    final now = ref.read(nowProvider)();
    final last = _lastFetch;
    if (!force && last != null && now.difference(last) < cooldown) return;
    _fetching = true;
    try {
      final pending = await ref.read(insightsRepositoryProvider).refresh();
      if (!ref.mounted) return;
      _lastFetch = now;
      state = InsightsView(pending: pending);
    } on Object {
      // Home keeps what it had; the cards are a bonus, not the balance.
    } finally {
      _fetching = false;
    }
  }

  /// Dismisses [insight], with [reason] for an insight.
  Future<void> dismiss(ZadInsight insight, {DismissReason? reason}) async {
    await ref.read(insightsRepositoryProvider).dismiss(insight, reason: reason);
    _afterDecision();
  }

  /// Marks [insight] done without an answer — a family need added to the
  /// shopping list from the brief.
  Future<void> markActed(ZadInsight insight) async {
    await ref.read(insightsRepositoryProvider).markActed(insight);
    _afterDecision();
  }

  /// A life event's card (ZAD_PLAN ٢.٨) is decided by the server's
  /// `life_event_decide` — yes books the appointment with its reminder, with
  /// no model turn. That call throws when it fails, and the card stays.
  ///
  /// Any other question, Kotlin's `answerBrainQuestion`: the card is marked
  /// acted, and the answer reaches zad-brain as an event (`trigger: event`) —
  /// the same pipeline as the daily run, which may raise a fresh card. Insights
  /// are read again afterwards so it can show.
  ///
  /// Returns the server's clash lines when a life event's «أيوة» would overlap
  /// another appointment: nothing was booked and the card stays. Asking again
  /// with [confirmConflict] books it anyway.
  Future<List<String>> answer(
    ZadInsight question,
    String text, {
    bool confirmConflict = false,
  }) async {
    if (text.trim().isEmpty) return const <String>[];
    if (lifeEventIdOf(question) case final id?) {
      final res = await invokeEdge(
        ref.read(supabaseClientProvider),
        'zad-brain',
        body: <String, dynamic>{
          'action': 'life_event_decide',
          'life_event_id': id,
          'yes': text.trim() == kYesAnswer,
          'ask_conflict': true,
          if (confirmConflict) 'confirm_conflict': true,
        },
      );
      final data = res.data;
      if (data is Map && data['status'] == 'conflict') {
        return [for (final l in (data['say'] as List? ?? const [])) '$l'];
      }
      await ref.read(insightsRepositoryProvider).markActed(question);
      _afterDecision();
      return const <String>[];
    }
    await ref.read(insightsRepositoryProvider).markActed(question);
    _afterDecision();
    final client = ref.read(supabaseClientProvider);
    final userId = client.auth.currentUser?.id;
    if (userId == null) return const <String>[];
    // For the brain only; the customer never sees it.
    // l10n: data-begin
    final message = StringBuffer(
      'العميل جاوب على سؤال: "${question.title} — ${question.body}"',
    );
    if (question.aboutItem case final item?) message.write(' (بخصوص: $item)');
    message.write('. الإجابة: $text');
    // l10n: data-end
    try {
      await invokeEdge(
        client,
        'zad-brain',
        body: <String, dynamic>{
          'user_id': userId,
          'trigger': 'event',
          'user_message': message.toString(),
        },
      );
    } on Object {
      // Kotlin logs and moves on; the answer is already recorded as acted.
    }
    if (ref.mounted) unawaited(refresh(force: true));
    return const <String>[];
  }

  /// Records that [shown] were on screen — Home's cards, the notification
  /// center's — so the brain can tell "ignored" from "never saw it". Each
  /// card once; the first time is the one kept.
  Future<void> markSeen(List<ZadInsight> shown) async {
    final fresh = [
      for (final i in shown)
        if (i.seenAt == null && !_reportedSeen.contains(i.id)) i,
    ];
    if (fresh.isEmpty || !ref.mounted) return;
    _reportedSeen.addAll(fresh.map((i) => i.id));
    try {
      final queued = await ref
          .read(insightsRepositoryProvider)
          .markSeen(fresh, ref.read(nowProvider)());
      if (queued > 0 && ref.mounted) {
        unawaited(
          ref.read(outboxProvider).flush().then((_) {}, onError: (Object _) {}),
        );
      }
    } on Object {
      // Not queued: let a later showing try again. The cards are on screen
      // either way.
      _reportedSeen.removeAll(fresh.map((i) => i.id));
    }
  }

  void _afterDecision() {
    if (!ref.mounted) return;
    state = InsightsView(
      pending: ref.read(insightsRepositoryProvider).cached(),
    );
    unawaited(
      ref.read(outboxProvider).flush().then((_) {}, onError: (Object _) {}),
    );
  }
}

/// The insights.
final insightsControllerProvider =
    NotifierProvider<InsightsController, InsightsView>(InsightsController.new);
