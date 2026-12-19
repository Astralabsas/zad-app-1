/// What changed on the server while the app is open — a Telegram expense, a
/// bank notification confirmed, a medicine deleted from the bot — on screen
/// without a pull.
///
/// The publication was there since August (`supabase_realtime` carries the
/// tables below); the app never listened, so a figure changed only when the
/// customer reopened a screen (the plan's wave two, 2026-10-10). One channel
/// for the account, every table filtered to its own rows; RLS still decides
/// what reaches it. The pantry and the shopping list are the household's
/// (wave five, 2026-10-11), so in a family they are heard by `family_id` too:
/// filtered by the account alone, the other parent's changes never arrived.
///
/// A burst (a receipt writes ten pantry rows) is one refresh per table:
/// events are held [LiveSync.settle] and the refresh runs once. Only screens
/// already built are refreshed — a change never opens anything.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/data/home_signals_controller.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/data/upcoming_outings.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/application/medicine_tasks_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/insights/application/insights_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/notifications/application/notifications_controller.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/proposals/application/proposals_controller.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

/// The tables listened to, and the column that names the account on each.
const Map<String, String> kLiveTables = <String, String>{
  'zad_transactions': 'user_id',
  'zad_transaction_proposals': 'user_id',
  'zad_inventory': 'user_id',
  'zad_shopping_list': 'user_id',
  'zad_pharmacy_items': 'user_id',
  'zad_subscriptions': 'user_id',
  'zad_obligations': 'user_id',
  'zad_users': 'id',
  // What the brain writes in the background: the notification centre, its
  // insights, and the doses it marks (wave five).
  'app_notifications': 'user_id',
  'zad_insights': 'user_id',
  'zad_pharmacy_doses': 'user_id',
  'zad_home_state': 'user_id',
  'zad_appointments': 'user_id',
  'zad_household_members': 'user_id',
  'zad_family_shares': 'owner_id',
  'zad_memory': 'user_id',
};

/// The tables shared with the household through `family_id`, heard by the
/// family as well as by the account.
const Set<String> kHouseholdTables = <String>{
  'zad_inventory',
  'zad_shopping_list',
  // The chores: the medicine refill task the server opens for the guardian,
  // and its answer, reach the card and the pharmacy screen as they happen.
  'family_chores',
  'family_members',
  'zad_family_shares',
};

/// Where change events come from.
abstract interface class LiveChanges {
  /// One table name per change to [userId]'s rows, and to [familyId]'s rows
  /// of the [kHouseholdTables]. Cancelling the subscription leaves the
  /// channel.
  Stream<String> watch(String userId, {String? familyId});
}

/// Guards a Realtime channel against noisy `channelError`/`timedOut` loops.
///
/// On `channelError` (e.g. a table like `zad_family_shares` not enabled in the
/// server's Realtime publication for an account), detaches once and stops
/// retrying so the app falls back to normal screen-open / pull refresh without
/// log spam or unhandled errors.
class LiveChannelGuard {
  /// Creates a guard that calls [onDetach] when retries should stop.
  new({
    required void Function() onDetach,
    void Function(String message)? onLog,
    this.maxTimeouts = 2,
  }) : _onDetach = onDetach,
       _onLog = onLog;

  final void Function() _onDetach;
  final void Function(String message)? _onLog;

  /// Consecutive timeouts tolerated before detaching the channel.
  final int maxTimeouts;

  bool _detached = false;
  int _timeouts = 0;

  /// Whether this guard has already detached the channel.
  bool get isDetached => _detached;

  /// Handles one status update from `RealtimeChannel.subscribe`.
  void onStatus(RealtimeSubscribeStatus status, [Object? error]) {
    if (_detached) return;
    switch (status) {
      case RealtimeSubscribeStatus.subscribed:
        _timeouts = 0;
      case RealtimeSubscribeStatus.channelError:
        _detachOnce(status, error);
      case RealtimeSubscribeStatus.timedOut:
        _timeouts++;
        if (_timeouts >= maxTimeouts) _detachOnce(status, error);
      case RealtimeSubscribeStatus.closed:
        break;
    }
  }

  void _detachOnce(RealtimeSubscribeStatus status, Object? error) {
    if (_detached) return;
    _detached = true;
    final detail = error == null ? '' : ': $error';
    _onLog?.call('[live] $status$detail (falling back to manual refresh)');
    _onDetach();
  }
}

/// The Supabase channel.
class SupabaseLiveChanges implements LiveChanges {
  /// Creates the source over a client.
  const new(this._client, {Set<String> Function()? familyMemberIds})
    : _familyMemberIds = familyMemberIds;

  final SupabaseClient _client;
  final Set<String> Function()? _familyMemberIds;

  @override
  Stream<String> watch(String userId, {String? familyId}) {
    late final RealtimeChannel channel;
    late final StreamController<String> out;
    var removed = false;

    Future<void> removeSafely() async {
      if (removed) return;
      removed = true;
      try {
        await _client.removeChannel(channel);
      } on Object {
        // Channel already closed or refused; manual refresh still works.
      }
    }

    out = StreamController<String>(
      onListen: () {
        channel = _client.channel('zad-live-$userId');
        void listen(String table, String column, String value) {
          channel.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: column,
              value: value,
            ),
            callback: (_) {
              if (!out.isClosed) out.add(table);
            },
          );
        }

        for (final MapEntry(key: table, value: column) in kLiveTables.entries) {
          listen(table, column, userId);
        }
        // Consent shares target either owner_id or viewer_id.
        listen('zad_family_shares', 'viewer_id', userId);
        if (familyId != null && familyId.isNotEmpty) {
          for (final table in kHouseholdTables) {
            listen(table, 'family_id', familyId);
          }
          for (final memberId
              in _familyMemberIds?.call() ?? const <String>{}) {
            if (memberId.isEmpty || memberId == userId) continue;
            listen('zad_pharmacy_items', 'user_id', memberId);
            listen('zad_pharmacy_doses', 'user_id', memberId);
          }
        }
        final guard = LiveChannelGuard(
          onDetach: () => unawaited(removeSafely()),
          onLog: debugPrint,
        );
        channel.subscribe(guard.onStatus);
      },
      onCancel: () async {
        await removeSafely();
        if (!out.isClosed) await out.close();
      },
    );
    return out.stream;
  }
}

/// Turns change events into refreshes, one per table per burst.
class LiveSync {
  /// Creates the sync.
  new({
    required LiveChanges changes,
    required Future<void> Function(String table) onChange,
    this.settle = const Duration(seconds: 1),
  }) : _changes = changes,
       _onChange = onChange;

  final LiveChanges _changes;
  final Future<void> Function(String table) _onChange;

  /// How long a burst is gathered before the one refresh.
  final Duration settle;

  StreamSubscription<String>? _subscription;
  final Map<String, Timer> _pending = <String, Timer>{};

  /// Whether it is listening.
  bool get isRunning => _subscription != null;

  /// Starts listening for [userId] and, in a family, its household rows.
  /// Again for the same account and family does nothing unless [force] is true;
  /// for another account, or after joining or leaving a family, the first
  /// stops.
  void start(String userId, {String? familyId, bool force = false}) {
    if (!force && _userId == userId && _familyId == familyId && isRunning) {
      return;
    }
    unawaited(stop());
    _userId = userId;
    _familyId = familyId;
    _subscription = _changes
        .watch(userId, familyId: familyId)
        .listen(
          _heard,
          onError: (Object e) {
            debugPrint('[live] stream error (ignored): $e');
          },
        );
  }

  String? _userId;
  String? _familyId;

  void _heard(String table) {
    _pending[table]?.cancel();
    _pending[table] = Timer(settle, () {
      _pending.remove(table);
      unawaited(
        _onChange(table).catchError((Object e) {
          debugPrint('[live] refresh after $table failed: $e');
        }),
      );
    });
  }

  /// Stops listening and drops what was gathered.
  Future<void> stop() async {
    for (final timer in _pending.values) {
      timer.cancel();
    }
    _pending.clear();
    _userId = null;
    _familyId = null;
    // Detached before the await: start() calls this unawaited and then sets
    // the next subscription, which must not be the one cleared here.
    final cancelling = _subscription?.cancel();
    _subscription = null;
    await cancelling;
  }
}

/// Refreshes the built screens that read [table].
Future<void> refreshAfterLiveChange(Ref ref, String table) async {
  Future<void> budget() async {
    if (ref.exists(budgetControllerProvider)) {
      await ref.read(budgetControllerProvider.notifier).refresh(force: true);
    }
  }

  Future<void> homeSignals() async {
    if (ref.exists(homeSignalsControllerProvider)) {
      await ref
          .read(homeSignalsControllerProvider.notifier)
          .refresh(force: true);
    }
  }

  switch (table) {
    case 'zad_transactions':
      if (ref.exists(transactionsControllerProvider)) {
        await ref
            .read(transactionsControllerProvider.notifier)
            .refresh(force: true);
      }
      await budget();
      await homeSignals();
      refreshWorldViewsRef(ref);
    case 'zad_transaction_proposals':
      if (ref.exists(proposalsControllerProvider)) {
        await ref
            .read(proposalsControllerProvider.notifier)
            .refresh(force: true);
      }
    case 'zad_inventory':
      if (ref.exists(pantryControllerProvider)) {
        await ref.read(pantryControllerProvider.notifier).refresh(force: true);
      }
      await homeSignals();
      refreshWorldViewsRef(ref);
    case 'zad_shopping_list':
      // The family tab shows the same list; refreshing it refreshes both.
      if (ref.exists(familyLifeControllerProvider)) {
        await ref
            .read(familyLifeControllerProvider.notifier)
            .refreshGroceries();
      } else if (ref.exists(shoppingControllerProvider)) {
        await ref.read(shoppingControllerProvider.notifier).refresh();
      }
    case 'family_chores':
      if (ref.exists(familyLifeControllerProvider)) {
        await ref.read(familyLifeControllerProvider.notifier).refresh();
      }
      if (ref.exists(medicineTasksControllerProvider)) {
        await ref.read(medicineTasksControllerProvider.notifier).refresh();
      }
    case 'zad_pharmacy_items' || 'zad_pharmacy_doses':
      if (ref.exists(pharmacyControllerProvider)) {
        await ref.read(pharmacyControllerProvider.notifier).refresh();
      }
      if (ref.exists(pharmacySyncVersionProvider)) {
        ref.read(pharmacySyncVersionProvider.notifier).bump();
      }
      await homeSignals();
      refreshWorldViewsRef(ref);
    case 'app_notifications':
      if (ref.exists(notificationsControllerProvider)) {
        await ref
            .read(notificationsControllerProvider.notifier)
            .refresh(force: true);
      }
    case 'zad_insights':
      if (ref.exists(insightsControllerProvider)) {
        await ref
            .read(insightsControllerProvider.notifier)
            .refresh(force: true);
      }
    case 'zad_subscriptions':
      if (ref.exists(subscriptionsControllerProvider)) {
        await ref
            .read(subscriptionsControllerProvider.notifier)
            .refresh(force: true);
      }
      await budget();
      refreshWorldViewsRef(ref);
    case 'zad_obligations':
      await budget();
      refreshWorldViewsRef(ref);
    case 'zad_users':
      if (ref.exists(settingsControllerProvider)) {
        await ref
            .read(settingsControllerProvider.notifier)
            .refresh(force: true);
      }
      await budget();
    case 'zad_home_state':
      await homeSignals();
      refreshWorldViewsRef(ref);
    case 'zad_appointments':
      await ref.read(localRemindersProvider).syncAppointments();
      if (ref.exists(upcomingOutingsProvider)) {
        ref.invalidate(upcomingOutingsProvider);
      }
      await homeSignals();
      refreshWorldViewsRef(ref);
    case 'zad_household_members':
      await homeSignals();
      if (ref.exists(familyControllerProvider)) {
        await ref.read(familyControllerProvider.notifier).refresh();
      }
      refreshWorldViewsRef(ref);
    case 'zad_family_shares' || 'family_members':
      if (ref.exists(familyControllerProvider)) {
        await ref.read(familyControllerProvider.notifier).refresh();
      }
      if (ref.exists(familyLifeControllerProvider)) {
        await ref.read(familyLifeControllerProvider.notifier).refresh();
      }
      if (ref.exists(pharmacySyncVersionProvider)) {
        ref.read(pharmacySyncVersionProvider.notifier).bump();
      }
      refreshWorldViewsRef(ref);
    case 'zad_memory':
      if (ref.exists(memoryControllerProvider)) {
        await ref.read(memoryControllerProvider.notifier).refresh();
      }
  }
}

/// The account's live sync. Started by the shell, which exists only while
/// somebody is signed in.
final Provider<LiveSync> liveSyncProvider = Provider<LiveSync>((ref) {
  final sync = LiveSync(
    changes: SupabaseLiveChanges(
      ref.read(supabaseClientProvider),
      familyMemberIds: () => <String>{
        for (final m
            in ref.read(familyControllerProvider).family?.members ??
                const <FamilyMember>[])
          if (m.userId.isNotEmpty) m.userId,
      },
    ),
    onChange: (table) => refreshAfterLiveChange(ref, table),
  );
  ref.onDispose(() => unawaited(sync.stop()));
  return sync;
});
