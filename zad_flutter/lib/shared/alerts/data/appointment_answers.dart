/// «أيوه رحت» from the «رحت الموعد؟» notification, through the one door: a
/// one-time appointment goes `done`; a recurring one has that time confirmed
/// and stays on.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/sync_failure.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';

/// Sends the answer.
abstract interface class AppointmentAnswers {
  /// Records the visit [reference] asks about — an appointment id, followed
  /// for a recurring one by `@` and the time asked about. False when it was
  /// cancelled or is gone, so nothing was changed; throws when the call failed.
  /// A minor's reference ends with `@child`: only that time is confirmed.
  Future<bool> went(String reference);
}

/// Through the Supabase client.
class SupabaseAppointmentAnswers implements AppointmentAnswers {
  /// Creates it on the client the app's providers hold.
  const new(this._ref);

  final Ref _ref;

  @override
  Future<bool> went(String reference) async {
    final [appointmentId, ...at] = reference.split('@');
    final client = _ref.read(supabaseClientProvider);
    if (reference.endsWith(kChildReferenceSuffix)) {
      // The child's row is not readable here and is never edited: the server
      // decides who may confirm and writes the confirmation only.
      try {
        await commitMyIntent(
          client,
          kind: 'appointment.occurrence_confirmed',
          clientEventId: 'appointment_child:$appointmentId:${newTraceId()}',
          payload: <String, dynamic>{
            'item_id': appointmentId,
            'occurrence_at': at.first,
          },
        );
      } on ServerRefusal {
        return false;
      }
      return true;
    }
    final row = await client
        .from('zad_appointments')
        .select('status, recurrence')
        .eq('id', appointmentId)
        .maybeSingle();
    final status = row?['status'];
    if (status == 'done') return true;
    // An old notification must not revive a cancelled appointment as done.
    if (status != 'upcoming') return false;
    if ((row?['recurrence'] ?? 'once') != 'once') {
      await commitMyIntent(
        client,
        kind: 'appointment.occurrence_confirmed',
        clientEventId: 'appointment_occurrence:$appointmentId:${newTraceId()}',
        payload: <String, dynamic>{
          'item_id': appointmentId,
          if (at.isNotEmpty && at.first.isNotEmpty) 'occurrence_at': at.first,
        },
      );
      return true;
    }
    await commitMyIntent(
      client,
      kind: 'appointment.updated',
      clientEventId: 'appointment_status:$appointmentId:${newTraceId()}',
      payload: <String, dynamic>{
        'item_id': appointmentId,
        'patch': <String, dynamic>{'status': 'done'},
      },
    );
    return true;
  }
}

/// The answers; tests put a fake here.
final appointmentAnswersProvider = Provider<AppointmentAnswers>(
  SupabaseAppointmentAnswers.new,
);
