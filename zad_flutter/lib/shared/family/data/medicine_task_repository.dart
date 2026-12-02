/// The refill task's two writes from the phone, through the server's own
/// functions (never a table): «تم التوريد» (`zad_medicine_task_done`) and its
/// undo (`zad_agent_undo`). Recording the refill is queued in the outbox, so a
/// guardian standing in the pharmacy with no signal still records it, and the
/// replay is harmless: the server keys the refill on the task's id.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/core/data/sync/outbox_entry.dart';
import 'package:zad/core/data/sync/sync_failure.dart';

/// What the repository asks of the server.
abstract interface class MedicineTaskRemote {
  /// `zad_medicine_task_done`; answers `{ok, already?, reason?}`.
  Future<Map<String, dynamic>> done(String choreId, {int? quantity});

  /// The open refill tasks of [familyId] (RLS: the family's members).
  Future<List<Map<String, dynamic>>> openTasks(String familyId);

  /// The undo handle of the done record of [choreId] (my own action).
  Future<String?> doneActionId(String choreId);

  /// `zad_agent_undo`; answers `{ok, error?}`.
  Future<Map<String, dynamic>> undo(String actionId);
}

/// The Supabase implementation.
class SupabaseMedicineTaskRemote implements MedicineTaskRemote {
  /// Creates it over a client.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<Map<String, dynamic>> done(String choreId, {int? quantity}) async {
    final result = await _client.rpc<dynamic>(
      'zad_medicine_task_done',
      params: <String, dynamic>{'p_chore': choreId, 'p_quantity': quantity},
    );
    if (result is! Map) {
      throw StateError('zad_medicine_task_done answered $result');
    }
    return Map<String, dynamic>.from(result);
  }

  @override
  Future<List<Map<String, dynamic>>> openTasks(String familyId) async {
    final rows = await _client
        .from('family_chores')
        .select()
        .eq('family_id', familyId)
        .eq('source_kind', 'medicine_refill')
        .eq('is_completed', false)
        .order('created_at');
    return <Map<String, dynamic>>[
      for (final r in rows) Map<String, dynamic>.from(r),
    ];
  }

  @override
  Future<String?> doneActionId(String choreId) async {
    final rows = await _client
        .from('agent_actions')
        .select('id')
        .eq('target_table', 'family_chores')
        .eq('target_id', choreId)
        .eq('tool_name', 'medicine_task_done')
        .eq('status', 'applied')
        .limit(1);
    return rows.isEmpty ? null : rows.first['id'] as String?;
  }

  @override
  Future<Map<String, dynamic>> undo(String actionId) async {
    final result = await _client.rpc<dynamic>(
      'zad_agent_undo',
      params: <String, dynamic>{'p_action_id': actionId},
    );
    if (result is! Map) throw StateError('zad_agent_undo answered $result');
    return Map<String, dynamic>.from(result);
  }
}

/// Queues and sends the refill record.
class MedicineTaskRepository {
  /// Creates it. [outbox] is read when needed (the box opens late).
  const new({
    required MedicineTaskRemote remote,
    required Outbox Function() outbox,
  }) : _remote = remote,
       _outbox = outbox;

  final MedicineTaskRemote _remote;
  final Outbox Function() _outbox;

  /// The outbox id of [choreId]'s done record: one per task, so pressing it
  /// twice offline is one write.
  static String entryId(String choreId) => 'medicine_task_done:$choreId';

  /// Records the refill of [choreId] ([quantity] null: the server's
  /// suggestion). Queued first and then tried at once; without a signal it
  /// stays queued and goes out when the network is back. True when it reached
  /// the server right now.
  Future<bool> done(String choreId, {int? quantity}) async {
    final outbox = _outbox();
    await outbox.enqueue(
      id: entryId(choreId),
      kind: OutboxKind.medicineTaskDone,
      payload: <String, dynamic>{'chore_id': choreId, 'quantity': ?quantity},
    );
    final report = await outbox.flush();
    return !outbox.entries().any((e) => e.id == entryId(choreId)) &&
        report.sent > 0;
  }

  /// Whether the done record of [choreId] is still waiting to be sent. False
  /// while the outbox is not open yet (it opens late at start-up).
  bool isQueued(String choreId) {
    try {
      return _outbox().entries().any((e) => e.id == entryId(choreId));
    } on Object {
      return false;
    }
  }

  /// Sends one queued done record. A refusal in words is permanent (a dead
  /// letter), an error from the transport is retried.
  Future<void> sendQueuedDone(OutboxEntry entry) async {
    final p = entry.payload;
    final answer = await _remote.done(
      p['chore_id'] as String,
      quantity: (p['quantity'] as num?)?.toInt(),
    );
    if (answer['ok'] == true) return;
    throw ServerRefusal(
      'zad_medicine_task_done',
      (answer['reason'] as String?) ?? 'unknown',
    );
  }

  /// Takes the refill back (`zad_agent_undo`: the task reopens and the stock
  /// returns to what it was). True when it worked.
  Future<bool> undoDone(String choreId) async {
    final actionId = await _remote.doneActionId(choreId);
    if (actionId == null) return false;
    final result = await _remote.undo(actionId);
    return result['ok'] == true;
  }

  /// The open refill tasks of [familyId].
  Future<List<Map<String, dynamic>>> openTasks(String familyId) =>
      _remote.openTasks(familyId);
}

/// The refill task's writes.
final Provider<MedicineTaskRepository> medicineTaskRepositoryProvider =
    Provider<MedicineTaskRepository>(
      (ref) => MedicineTaskRepository(
        remote: SupabaseMedicineTaskRemote(ref.watch(supabaseClientProvider)),
        outbox: () => ref.read(outboxProvider),
      ),
    );
