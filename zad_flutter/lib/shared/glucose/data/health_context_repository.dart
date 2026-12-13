/// E33 7.4: the member's self-declared conditions. Read under RLS (own rows
/// only), written through the one door (`health.context_set`).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/providers.dart';

/// The server's side.
abstract class HealthContextRemote {
  /// Condition to note («milk,eggs» for allergies, else empty).
  Future<Map<String, String>> mine();

  /// Declares or withdraws one condition.
  Future<void> set(String condition, {required bool on, String? note});

  /// Follow-up check key to the day it was last done (null = never).
  Future<Map<String, DateTime?>> careChecks();

  /// Marks one follow-up check done on [on].
  Future<void> markCareDone(
    String condition,
    String key,
    int everyDays,
    DateTime on,
  );
}

class _SupabaseHealthContextRemote implements HealthContextRemote {
  new(this._client, this._now);

  final SupabaseClient _client;
  final DateTime Function() _now;

  @override
  Future<Map<String, String>> mine() async {
    final rows = await _client
        .from('zad_health_context')
        .select('condition,note');
    return <String, String>{
      for (final r in rows) r['condition'] as String: '${r['note'] ?? ''}',
    };
  }

  @override
  Future<Map<String, DateTime?>> careChecks() async {
    final rows = await _client
        .from('zad_care_checks')
        .select('check_key,last_done')
        .eq('user_id', _client.auth.currentUser?.id ?? '');
    return <String, DateTime?>{
      for (final r in rows)
        r['check_key'] as String: r['last_done'] == null
            ? null
            : DateTime.tryParse('${r['last_done']}'),
    };
  }

  @override
  Future<void> markCareDone(
    String condition,
    String key,
    int everyDays,
    DateTime on,
  ) async {
    final res = await _client.rpc<dynamic>(
      'zad_care_check_done',
      params: <String, dynamic>{
        'p_condition': condition,
        'p_check_key': key,
        'p_every_days': everyDays,
        'p_done_on': on.toIso8601String().substring(0, 10),
      },
    );
    if (res is Map && res['ok'] != true) {
      throw StateError('care check refused: ${res['reason']}');
    }
  }

  @override
  Future<void> set(String condition, {required bool on, String? note}) =>
      commitMyIntent(
        _client,
        kind: 'health.context_set',
        clientEventId: const Uuid().v4(),
        payload: <String, dynamic>{
          'condition': condition,
          'on': on,
          'note': ?note,
        },
        occurredAt: _now(),
      );
}

/// The remote.
final healthContextRemoteProvider = Provider<HealthContextRemote>(
  (ref) => _SupabaseHealthContextRemote(
    ref.watch(supabaseClientProvider),
    ref.watch(nowProvider),
  ),
);

/// What this account has declared, for a badge; empty on any failure.
final FutureProvider<Set<String>> healthConditionsProvider =
    FutureProvider.autoDispose<Set<String>>(
      (ref) async =>
          (await ref.watch(healthContextRemoteProvider).mine()).keys.toSet(),
      retry: (_, _) => null,
    );
