/// E33-1: the household's staples ("you buy this about every N days") as the
/// server derived them (`zad_my_staples`: own rows, not faded, never one the
/// customer called wrong), and the customer's verdict through the one door.
/// Nothing is inferred or filtered here.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/commit_my_intent.dart';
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

/// Reads the staples and records a verdict.
abstract interface class StaplesRemote {
  /// The staples, surest first.
  Future<List<Staple>> fetch();

  /// "Right" or "wrong" on one. "Wrong" is for good. Throws when not saved.
  Future<void> judge(String id, {required bool right});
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
  Future<void> judge(String id, {required bool right}) async {
    final verdict = right ? 'right' : 'wrong';
    await commitMyIntent(
      _client,
      kind: 'trait.verdict',
      // One per row and answer: a second tap is a replay, not a second vote.
      clientEventId: 'twin:$id:$verdict',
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
      (ref) => ref.watch(staplesRemoteProvider).fetch(),
      retry: (_, _) => null,
    );
