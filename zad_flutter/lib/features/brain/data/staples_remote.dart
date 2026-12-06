/// E33-1: the household's staples ("you buy this about every N days") as the
/// server derived them (`zad_my_staples`: own rows, not faded, not muted), the
/// ones a "wrong" muted for a while (`zad_my_muted_staples`), and the
/// customer's verdict through the one door. Nothing is inferred or filtered
/// here.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';

/// One staple, with the evidence behind it.
@immutable
class Staple {
  /// Creates one.
  const new({
    required this.id,
    required this.item,
    required this.cycleDays,
    required this.evidenceDays,
    required this.windowDays,
    required this.lastBought,
    required this.confidencePct,
    this.confirmed = false,
  });

  /// Reads a `zad_my_staples` row.
  factory fromJson(Map<String, dynamic> j) => Staple(
    id: j['id'] as String,
    item: j['item'] as String,
    cycleDays: (j['cycle_days'] as num).toInt(),
    evidenceDays: (j['evidence_count'] as num).toInt(),
    windowDays: (j['window_days'] as num).toInt(),
    lastBought: DateTime.parse(j['last_bought'] as String),
    confidencePct: (j['confidence_pct'] as num).toInt(),
    confirmed: j['verdict'] == 'right',
  );

  /// The trait row.
  final String id;

  /// The item, as the household last wrote it.
  final String item;

  /// Bought about every this many days.
  final int cycleDays;

  /// Different days it was bought.
  final int evidenceDays;

  /// The days looked back over.
  final int windowDays;

  /// The last purchase day.
  final DateTime lastBought;

  /// How sure the server is today.
  final int confidencePct;

  /// The customer said "right".
  final bool confirmed;
}

/// A staple the customer called wrong, hidden until [until].
@immutable
class MutedStaple {
  /// Creates one.
  const new({required this.id, required this.item, required this.until});

  /// Reads a `zad_my_muted_staples` row.
  factory fromJson(Map<String, dynamic> j) => MutedStaple(
    id: j['id'] as String,
    item: j['item'] as String,
    until: DateTime.parse(j['muted_until'] as String),
  );

  /// The trait row.
  final String id;

  /// The item.
  final String item;

  /// When it may show again.
  final DateTime until;
}

/// E33-2: one other thing the server derived about the household
/// (`zad_my_all_traits`): how fast a staple runs out, a shopping day, a season,
/// a monthly payment or how they pay to get around.
@immutable
class TwinTrait {
  /// Creates one.
  const new({
    required this.id,
    required this.kind,
    required this.value,
    required this.evidence,
    required this.windowDays,
    required this.lastSeen,
    required this.confidencePct,
    this.confirmed = false,
  });

  /// Reads a `zad_my_all_traits` row.
  factory fromJson(Map<String, dynamic> j) => TwinTrait(
    id: j['id'] as String,
    kind: j['trait'] as String,
    value: Map<String, dynamic>.from(j['value'] as Map),
    evidence: (j['evidence_count'] as num).toInt(),
    windowDays: (j['window_days'] as num).toInt(),
    lastSeen: DateTime.parse(j['last_seen'] as String),
    confidencePct: (j['confidence_pct'] as num).toInt(),
    confirmed: j['verdict'] == 'right',
  );

  /// The trait row.
  final String id;

  /// `consumption`, `weekly_rhythm`, `season_rhythm`, `commitment`,
  /// `transport`, `spend_pattern` or `context_rhythm`.
  final String kind;

  /// What was found, as the server wrote it.
  final Map<String, dynamic> value;

  /// How many observations stand behind it.
  final int evidence;

  /// The days looked back over.
  final int windowDays;

  /// The last day it was seen.
  final DateTime lastSeen;

  /// How sure the server is today.
  final int confidencePct;

  /// The customer said "right".
  final bool confirmed;
}

/// A trait the customer called wrong, hidden until [until].
@immutable
class MutedTrait {
  /// Creates one.
  const new({
    required this.id,
    required this.kind,
    required this.value,
    required this.until,
  });

  /// Reads a `zad_my_all_muted_traits` row.
  factory fromJson(Map<String, dynamic> j) => MutedTrait(
    id: j['id'] as String,
    kind: j['trait'] as String,
    value: Map<String, dynamic>.from(j['value'] as Map),
    until: DateTime.parse(j['muted_until'] as String),
  );

  /// The trait row.
  final String id;

  /// As [TwinTrait.kind].
  final String kind;

  /// As [TwinTrait.value].
  final Map<String, dynamic> value;

  /// When it may show again.
  final DateTime until;
}

/// Reads the staples and traits, and records a verdict.
abstract interface class StaplesRemote {
  /// The staples, surest first.
  Future<List<Staple>> fetch();

  /// The muted ones, the next to return first.
  Future<List<MutedStaple>> fetchMuted();

  /// The other traits, by kind then surest first.
  Future<List<TwinTrait>> fetchTraits();

  /// The muted ones, the next to return first.
  Future<List<MutedTrait>> fetchMutedTraits();

  /// "Right" or "wrong" on one. "Wrong" mutes it for a while. Throws when not
  /// saved.
  Future<void> judge(String id, {required bool right});

  /// Takes a "wrong" back. Throws when not saved.
  Future<void> restore(String id);
}

/// The real view and door.
class SupabaseStaplesRemote implements StaplesRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Staple>> fetch() async {
    final rows = await _client
        .from('zad_my_staples')
        .select()
        .order('confidence_pct')
        .limit(40);
    return <Staple>[for (final r in rows) Staple.fromJson(r)];
  }

  @override
  Future<List<MutedStaple>> fetchMuted() async {
    final rows = await _client
        .from('zad_my_muted_staples')
        .select()
        .order('muted_until', ascending: true)
        .limit(40);
    return <MutedStaple>[for (final r in rows) MutedStaple.fromJson(r)];
  }

  @override
  Future<List<TwinTrait>> fetchTraits() async {
    final rows = await _client
        .from('zad_my_all_traits')
        .select()
        .order('trait', ascending: true)
        .order('confidence_pct')
        .limit(60);
    return <TwinTrait>[for (final r in rows) TwinTrait.fromJson(r)];
  }

  @override
  Future<List<MutedTrait>> fetchMutedTraits() async {
    final rows = await _client
        .from('zad_my_all_muted_traits')
        .select()
        .order('muted_until', ascending: true)
        .limit(40);
    return <MutedTrait>[for (final r in rows) MutedTrait.fromJson(r)];
  }

  @override
  Future<void> judge(String id, {required bool right}) =>
      _verdict(id, right ? 'right' : 'wrong');

  @override
  Future<void> restore(String id) => _verdict(id, 'clear');

  Future<void> _verdict(String id, String verdict) async {
    await commitMyIntent(
      _client,
      kind: 'trait.verdict',
      // New each tap: "wrong" after an undo is a new answer, not a replay the
      // door would drop. The server does not count the same answer twice.
      clientEventId: 'twin:$id:$verdict:${newTraceId()}',
      payload: <String, dynamic>{'twin_id': id, 'verdict': verdict},
    );
  }
}

/// The remote, replaceable in tests.
final Provider<StaplesRemote> staplesRemoteProvider = Provider<StaplesRemote>(
  (ref) => SupabaseStaplesRemote(ref.watch(supabaseClientProvider)),
);

/// The staples, read each time the memory page opens. No automatic retry: the
/// page says it could not read them, and pull-to-refresh asks again.
final FutureProvider<List<Staple>> staplesProvider =
    FutureProvider.autoDispose<List<Staple>>(
      (ref) =>
          ref.watch(staplesRemoteProvider).fetch().timeout(kScreenReadTimeout),
      retry: (_, _) => null,
    );

/// The muted staples, read with [staplesProvider].
final FutureProvider<List<MutedStaple>> mutedStaplesProvider =
    FutureProvider.autoDispose<List<MutedStaple>>(
      (ref) => ref
          .watch(staplesRemoteProvider)
          .fetchMuted()
          .timeout(kScreenReadTimeout),
      retry: (_, _) => null,
    );

/// The other traits, read with [staplesProvider].
final FutureProvider<List<TwinTrait>> twinTraitsProvider =
    FutureProvider.autoDispose<List<TwinTrait>>(
      (ref) => ref
          .watch(staplesRemoteProvider)
          .fetchTraits()
          .timeout(kScreenReadTimeout),
      retry: (_, _) => null,
    );

/// The muted traits, read with [staplesProvider].
final FutureProvider<List<MutedTrait>> mutedTwinTraitsProvider =
    FutureProvider.autoDispose<List<MutedTrait>>(
      (ref) => ref
          .watch(staplesRemoteProvider)
          .fetchMutedTraits()
          .timeout(kScreenReadTimeout),
      retry: (_, _) => null,
    );
