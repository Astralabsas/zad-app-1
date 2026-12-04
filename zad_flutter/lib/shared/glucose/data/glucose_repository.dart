/// Reads and writes of بند ٥٠. Every write goes through the one door
/// (`zad_commit_my_intent`); readings, doses and meals are queued so they
/// are kept on a phone with no signal, and the cache holds the settings the
/// offline alert needs.
library;

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/local/screen_cache.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox_entry.dart';

/// The server's side.
abstract class GlucoseRemote {
  /// `zad_glucose_overview`.
  Future<Map<String, dynamic>> overview(String? owner);

  /// `zad_glucose_people`.
  Future<Map<String, dynamic>> people();

  /// `zad_glucose_open_alerts`.
  Future<List<Map<String, dynamic>>> openAlerts();

  /// `zad_glucose_alert_ack`.
  Future<void> ackAlert(String alertId);

  /// The door.
  Future<void> commit(
    String kind,
    String eventId,
    Map<String, dynamic> payload,
    DateTime occurredAt,
  );
}

class _SupabaseGlucoseRemote implements GlucoseRemote {
  new(this._client);

  final SupabaseClient _client;

  @override
  Future<Map<String, dynamic>> overview(String? owner) async =>
      Map<String, dynamic>.from(
        await _client.rpc<dynamic>(
          'zad_glucose_overview',
          params: <String, dynamic>{'p_owner': owner},
        ) as Map,
      );

  @override
  Future<Map<String, dynamic>> people() async => Map<String, dynamic>.from(
    await _client.rpc<dynamic>('zad_glucose_people') as Map,
  );

  @override
  Future<List<Map<String, dynamic>>> openAlerts() async =>
      <Map<String, dynamic>>[
        for (final r
            in await _client.rpc<dynamic>('zad_glucose_open_alerts') as List)
          Map<String, dynamic>.from(r as Map),
      ];

  @override
  Future<void> ackAlert(String alertId) async {
    final answer = await _client.rpc<dynamic>(
      'zad_glucose_alert_ack',
      params: <String, dynamic>{'p_alert': alertId},
    );
    if ((answer as Map)['ok'] != true) {
      throw StateError('ack refused: ${answer['reason']}');
    }
  }

  @override
  Future<void> commit(
    String kind,
    String eventId,
    Map<String, dynamic> payload,
    DateTime occurredAt,
  ) => commitMyIntent(
    _client,
    kind: kind,
    clientEventId: eventId,
    payload: payload,
    occurredAt: occurredAt,
  );
}

/// The remote.
final glucoseRemoteProvider = Provider<GlucoseRemote>(
  (ref) => _SupabaseGlucoseRemote(ref.watch(supabaseClientProvider)),
);

const String _screen = 'glucose';

/// The repository.
class GlucoseRepository {
  /// Creates it.
  new(this._ref);

  final Ref _ref;
  static const Uuid _uuid = Uuid();

  GlucoseRemote get _remote => _ref.read(glucoseRemoteProvider);

  String? get _userId => _ref.read(signedInUserIdProvider)();

  /// A new row id.
  String newId() => _uuid.v4();

  /// What the phone last saw of its owner's own data (with unsent writes).
  Map<String, dynamic>? cached() =>
      _ref.read(screenCacheProvider).read(_screen, _userId)?.firstOrNull;

  Future<void> _keep(Map<String, dynamic> raw) => _ref
      .read(screenCacheProvider)
      .write(_screen, _userId, <Map<String, dynamic>>[raw]);

  /// The server's rows, with the writes still queued laid over them so an
  /// unsent reading does not disappear on refresh.
  Future<Map<String, dynamic>> load() async {
    final raw = await _remote.overview(null);
    for (final e in _ref.read(outboxProvider).entries(includeDead: false)) {
      if (e.kind != OutboxKind.healthIntent) continue;
      _apply(
        raw,
        e.payload['kind'] as String,
        Map<String, dynamic>.from(e.payload['payload'] as Map),
      );
    }
    await _keep(raw);
    return raw;
  }

  /// Another patient who chose this account by name.
  Future<Map<String, dynamic>> loadOther(String owner) =>
      _remote.overview(owner);

  /// Who can be chosen, who chose me, and my children.
  Future<Map<String, dynamic>> people() => _remote.people();

  /// Open alerts of the people who chose me as their caregiver.
  Future<List<Map<String, dynamic>>> openAlerts() => _remote.openAlerts();

  /// «اطمنت عليه».
  Future<void> ackAlert(String alertId) => _remote.ackAlert(alertId);

  /// A settings or sharing write: needs the network, refusals are thrown.
  Future<void> commit(String kind, Map<String, dynamic> payload) =>
      _remote.commit(kind, newId(), payload, _ref.read(nowProvider)());

  /// A reading, dose or meal: kept on the phone first, then sent.
  Future<void> queue(String kind, Map<String, dynamic> payload) async {
    final raw = cached() ?? <String, dynamic>{'allowed': true};
    _apply(raw, kind, payload);
    await _keep(raw);
    final eventId = newId();
    await _ref
        .read(outboxProvider)
        .enqueue(
          id: 'health_intent:$eventId',
          kind: OutboxKind.healthIntent,
          payload: <String, dynamic>{
            'kind': kind,
            'client_event_id': eventId,
            'occurred_at': _ref.read(nowProvider)().toUtc().toIso8601String(),
            'payload': payload,
          },
        );
  }

  /// The outbox's sender for [OutboxKind.healthIntent].
  Future<void> sendQueued(OutboxEntry entry) {
    final p = entry.payload;
    return _remote.commit(
      p['kind'] as String,
      p['client_event_id'] as String,
      Map<String, dynamic>.from(p['payload'] as Map),
      DateTime.parse(p['occurred_at'] as String),
    );
  }

  /// The optimistic copy of a queued write.
  static void _apply(
    Map<String, dynamic> raw,
    String kind,
    Map<String, dynamic> payload,
  ) {
    final id = payload['item_id'];
    void put(String list) {
      final rows = <dynamic>[
        for (final r in raw[list] as List? ?? const [])
          if (r is! Map || r['id'] != id) r,
      ];
      raw[list] = <dynamic>[
        // Plain maps, as the cache would give them back.
        jsonDecode(jsonEncode(<String, dynamic>{...payload, 'id': id})),
        ...rows,
      ];
    }

    void drop(String list) => raw[list] = <dynamic>[
      for (final r in raw[list] as List? ?? const [])
        if (r is! Map || r['id'] != id) r,
    ];

    switch (kind) {
      case 'health.reading_added':
        put('readings');
      case 'health.reading_deleted':
        drop('readings');
      case 'health.dose_added':
        put('doses');
      case 'health.dose_deleted':
        drop('doses');
      case 'health.meal_logged':
        put('meals');
    }
  }
}

/// The repository.
final glucoseRepositoryProvider = Provider<GlucoseRepository>(
  GlucoseRepository.new,
);
