/// The family request («الطلب») inbox, read and answered over the errand RPCs.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';

/// One request as the server shows it to the signed-in member.
@immutable
class Errand {
  /// Creates an errand.
  const new({
    required this.id,
    required this.status,
    required this.role,
    required this.text,
    this.item,
    this.qty,
    this.paidFrom,
    this.houseAmount,
    this.altItem,
    this.fromAlias = '',
    this.toAlias = '',
    this.confirmed = true,
  });

  /// Reads one inbox row.
  factory fromJson(Map<String, dynamic> j) => Errand(
    id: '${j['id']}',
    status: '${j['status']}',
    role: '${j['role']}',
    text: '${j['text'] ?? ''}',
    item: j['item'] as String?,
    qty: j['qty'] as num?,
    paidFrom: j['paid_from'] as String?,
    houseAmount: j['house_amount'] as num?,
    altItem: j['alt_item'] as String?,
    fromAlias: '${j['from_alias'] ?? ''}',
    toAlias: '${j['to_alias'] ?? ''}',
    confirmed: j['done_at'] != null && '${j['done_at']}'.trim().isNotEmpty,
  );

  /// The handoff id.
  final String id;

  /// pending, delivered, accepted, declined, awaiting_approval,
  /// approval_declined, alt_proposed, alt_accepted, unavailable, done or
  /// expired.
  final String status;

  /// sent, received or approve: what this member is to the request.
  final String role;

  /// What was asked.
  final String text;

  /// What was bought, once done.
  final String? item;

  /// How many were bought.
  final num? qty;

  /// own or house; the server sends the amount only for house.
  final String? paidFrom;

  /// The amount waiting on the house budget.
  final num? houseAmount;

  /// The alternative the runner found, while it waits for the requester.
  final String? altItem;

  /// Who asked.
  final String fromAlias;

  /// Who was asked.
  final String toAlias;

  /// Whether `done_at` is set on the server (false for an agreed day-plan
  /// part not yet confirmed as done).
  final bool confirmed;

  /// Whether this request is waiting on this member's answer right now.
  bool get waitsForMe =>
      (role == 'received' && (status == 'pending' || status == 'delivered')) ||
      role == 'approve' ||
      (role == 'sent' && status == 'alt_proposed');
}

/// The member's open requests; empty on any failure.
final FutureProvider<List<Errand>> errandInboxProvider =
    FutureProvider.autoDispose<List<Errand>>(retry: (_, _) => null, (
      ref,
    ) async {
      final raw = await ref
          .watch(supabaseClientProvider)
          .rpc<dynamic>('zad_errand_inbox');
      return <Errand>[
        for (final j in (raw as List<dynamic>? ?? const <dynamic>[]))
          Errand.fromJson(Map<String, dynamic>.from(j as Map)),
      ];
    });

/// The three moves on a request. Each returns null on success or the reason
/// string; nothing throws into the UI.
class ErrandActions {
  /// Over a `ref`.
  const new(this._ref);

  final Ref _ref;

  /// Accepts or declines [id].
  Future<String?> answer(String id, {required bool accept}) => _call(
    'zad_errand_answer',
    <String, Object?>{'p_handoff': id, 'p_accept': accept},
  );

  /// «اتعملت» or «ماقدرتش» on an agreed day-plan part.
  Future<String?> planAnswer(String id, {required bool done}) async {
    try {
      final r = await invokeEdge(
        _ref.read(supabaseClientProvider),
        'zad-brain',
        body: <String, dynamic>{
          'action': 'day_plan_answer',
          'handoff_id': id,
          'answer': done ? 'done' : 'cant',
        },
      );
      _ref.invalidate(errandInboxProvider);
      final d = r.data;
      if (d is Map && d['ok'] == true) return null;
      return d is Map ? '${d['error'] ?? 'failed'}' : 'failed';
    } on Object catch (e) {
      debugPrint('[errand] day_plan_answer failed: $e');
      return 'offline';
    }
  }

  /// Reports the purchase of [item] for [amount], paid [fromHouse] or not.
  Future<String?> done(
    String id, {
    required bool fromHouse,
    required num amount,
    required String item,
    num? qty,
  }) => _call('zad_errand_done', <String, Object?>{
    'p_handoff': id,
    'p_paid_from': fromHouse ? 'house' : 'own',
    'p_amount': amount,
    'p_item': item,
    'p_qty': qty,
  });

  /// The runner could not find the item; [alt] is an optional alternative.
  Future<String?> unavailable(String id, {String? alt}) => _call(
    'zad_errand_unavailable',
    <String, Object?>{'p_handoff': id, 'p_alt': alt},
  );

  /// The requester answers the alternative.
  Future<String?> altAnswer(String id, {required bool ok}) => _call(
    'zad_errand_alt_answer',
    <String, Object?>{'p_handoff': id, 'p_ok': ok},
  );

  /// Approves or refuses the house money for [id].
  Future<String?> approve(String id, {required bool ok}) => _call(
    'zad_errand_approve',
    <String, Object?>{'p_handoff': id, 'p_ok': ok},
  );

  Future<String?> _call(String fn, Map<String, Object?> params) async {
    try {
      final r = await _ref
          .read(supabaseClientProvider)
          .rpc<dynamic>(fn, params: Map<String, dynamic>.of(params));
      _ref.invalidate(errandInboxProvider);
      if (r is Map && r['ok'] == false) return '${r['reason'] ?? 'failed'}';
      return null;
    } on Object catch (e) {
      debugPrint('[errand] $fn failed: $e');
      return 'offline';
    }
  }
}

/// The actions in use. A provider so tests swap it.
final errandActionsProvider = Provider<ErrandActions>(ErrandActions.new);
