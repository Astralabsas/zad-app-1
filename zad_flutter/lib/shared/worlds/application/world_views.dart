/// The `zad_view_*` RPCs the worlds' status cards read.
///
/// Fail-soft by design: a view is garnish on a screen that works without it,
/// so an RPC that is missing (not deployed yet), slow or refused reads as null
/// and the card renders nothing. It never throws into a screen.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/generated/zad_views.g.dart'
    show ZadHomeView, ZadHouseView, ZadMoneyView;
import 'package:zad/shared/worlds/domain/family_home.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/domain/today_view.dart';
import 'package:zad/shared/worlds/domain/world_view.dart';

/// Calls one RPC and returns its JSON.
typedef WorldRpc = Future<Object?> Function(
  String fn,
  Map<String, dynamic>? params,
);

/// The real call. Tests override this with a fake.
final worldRpcProvider = Provider<WorldRpc>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return (fn, params) async {
    final res = await client.rpc<Object?>(fn, params: params);
    return res;
  };
});

/// How long an answer is reused before it is asked for again.
const Duration kWorldViewTtl = Duration(seconds: 30);

/// Asks the RPCs, remembering each answer for [kWorldViewTtl].
class WorldViewsRepository {
  /// Creates the repository.
  new(this._rpc, this._now);

  final WorldRpc _rpc;
  final DateTime Function() _now;
  final Map<String, (DateTime, Object?)> _cache =
      <String, (DateTime, Object?)>{};

  /// The raw answer, or null when the call failed.
  Future<Object?> fetch(
    String fn, {
    Map<String, dynamic>? params,
    bool force = false,
  }) async {
    final key = '$fn|${params ?? ''}';
    final hit = _cache[key];
    if (!force && hit != null && _now().difference(hit.$1) < kWorldViewTtl) {
      return hit.$2;
    }
    try {
      final res = await _rpc(fn, params);
      _cache[key] = (_now(), res);
      return res;
    } on Object {
      return null;
    }
  }

  /// Forgets every answer, so the next read goes to the server.
  void clear() => _cache.clear();
}

/// The repository.
final worldViewsRepositoryProvider = Provider<WorldViewsRepository>(
  (ref) =>
      WorldViewsRepository(ref.watch(worldRpcProvider), ref.watch(nowProvider)),
);

/// `zad_view_pantry()`; null on any failure or `ok: false`.
final FutureProvider<WorldView?> pantryViewProvider =
    FutureProvider.autoDispose<WorldView?>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch('zad_view_pantry');
      return WorldView.tryParse(raw);
    });

/// `zad_view_pharmacy()`; null on any failure, `ok: false` or a minor.
final FutureProvider<WorldView?> pharmacyViewProvider =
    FutureProvider.autoDispose<WorldView?>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch('zad_view_pharmacy');
      return WorldView.tryParse(raw);
    });

/// `zad_view_money()`; null on any failure or `ok: false`.
final FutureProvider<ZadMoneyView?> moneyViewProvider =
    FutureProvider.autoDispose<ZadMoneyView?>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch('zad_view_money');
      if (raw is! Map || raw['ok'] == false) return null;
      try {
        return ZadMoneyView.fromJson(Map<String, dynamic>.from(raw));
      } on Object {
        return null;
      }
    });

/// `zad_view_home()`; null on any failure or `ok: false`.
final FutureProvider<ZadHomeView?> homeViewProvider =
    FutureProvider.autoDispose<ZadHomeView?>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch('zad_view_home');
      if (raw is! Map || raw['ok'] == false) return null;
      try {
        return ZadHomeView.fromJson(Map<String, dynamic>.from(raw));
      } on Object {
        return null;
      }
    });

/// `zad_view_house()`; null on any failure or `ok: false`.
final FutureProvider<ZadHouseView?> houseViewProvider =
    FutureProvider.autoDispose<ZadHouseView?>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch('zad_view_house');
      if (raw is! Map || raw['ok'] == false) return null;
      try {
        return ZadHouseView.fromJson(Map<String, dynamic>.from(raw));
      } on Object {
        return null;
      }
    });

/// `zad_view_family_roster()`; null on any failure, `ok: false` or an empty
/// roster — the members tab then keeps its own list.
final FutureProvider<FamilyRoster?> familyRosterProvider =
    FutureProvider.autoDispose<FamilyRoster?>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch('zad_view_family_roster');
      return FamilyRoster.tryParse(raw);
    });

/// `zad_view_family_home()`; null on any failure or `ok: false` — the family
/// screen then shows no living-room card.
final FutureProvider<FamilyHome?> familyHomeProvider =
    FutureProvider.autoDispose<FamilyHome?>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch('zad_view_family_home');
      return FamilyHome.tryParse(raw);
    });

/// The family's figures from `zad_family_money_view()`.
typedef FamilyMoney = ({
  double available,
  double balance,
  double reserved,
  String currency,
});

/// `zad_family_money_view()`: the family's money in hand and what the reserved
/// commitments leave of it. Null for a non-admin, mixed currencies or any
/// failure — the lounge then keeps the old budget line.
final FutureProvider<FamilyMoney?> familyMoneyViewProvider =
    FutureProvider.autoDispose<FamilyMoney?>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch('zad_family_money_view');
      final t = raw is Map ? raw['totals'] : null;
      if (t is! Map) return null;
      final available = t['available'];
      final reserved = t['reserved'];
      if (available is! num || reserved is! num) return null;
      return (
        available: available.toDouble(),
        // A server without «balance» yet: the old figure.
        balance: (t['balance'] as num? ?? available).toDouble(),
        reserved: reserved.toDouble(),
        currency: '${t['currency'] ?? ''}',
      );
    });

/// `zad_view_family(p_member_id)`; null on any failure or `ok: false`.
final FutureProviderFamily<WorldView?, String> memberViewProvider =
    FutureProvider.autoDispose.family<WorldView?, String>((
      ref,
      memberId,
    ) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch(
            'zad_view_family',
            params: <String, dynamic>{'p_member_id': memberId},
          );
      return WorldView.tryParse(raw);
    });

/// Pull-to-refresh: drops the cache and asks again.
void refreshWorldViews(WidgetRef ref) {
  ref.read(worldViewsRepositoryProvider).clear();
  ref
    ..invalidate(pantryViewProvider)
    ..invalidate(pharmacyViewProvider)
    ..invalidate(moneyViewProvider)
    ..invalidate(homeViewProvider)
    ..invalidate(houseViewProvider)
    ..invalidate(familyRosterProvider)
    ..invalidate(familyHomeProvider);
}

/// Drops cached `zad_view_*` answers and invalidates only world views that
/// are currently watched, so background/chat refreshes never wake cold screens.
void refreshWorldViewsRef(Ref ref) {
  if (ref.exists(worldViewsRepositoryProvider)) {
    ref.read(worldViewsRepositoryProvider).clear();
  }
  if (ref.exists(pantryViewProvider)) ref.invalidate(pantryViewProvider);
  if (ref.exists(pharmacyViewProvider)) ref.invalidate(pharmacyViewProvider);
  if (ref.exists(moneyViewProvider)) ref.invalidate(moneyViewProvider);
  if (ref.exists(homeViewProvider)) ref.invalidate(homeViewProvider);
  if (ref.exists(houseViewProvider)) ref.invalidate(houseViewProvider);
  if (ref.exists(familyRosterProvider)) ref.invalidate(familyRosterProvider);
  if (ref.exists(familyHomeProvider)) ref.invalidate(familyHomeProvider);
  if (ref.exists(familyMoneyViewProvider)) {
    ref.invalidate(familyMoneyViewProvider);
  }
}

/// `zad_view_today()`: the server's ranking for Home; empty on any failure.
final FutureProvider<List<TodayCard>> todayViewProvider =
    FutureProvider.autoDispose<List<TodayCard>>((ref) async {
      final raw = await ref
          .watch(worldViewsRepositoryProvider)
          .fetch('zad_view_today');
      return parseTodayView(raw);
    });
