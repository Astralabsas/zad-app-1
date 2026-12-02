/// «أيوه رحت» from the «رحت الموعد؟» notification: the appointment goes `done`
/// through the one door, as the «تم» button writes it.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';

/// Sends the answer.
abstract interface class AppointmentAnswers {
  /// Marks [appointmentId] done. False when it was cancelled or is gone, so
  /// nothing was changed; throws when the call failed.
  Future<bool> went(String appointmentId);
}

/// Through the Supabase client.
class SupabaseAppointmentAnswers implements AppointmentAnswers {
  /// Creates it on the client the app's providers hold.
  const new(this._ref);

  final Ref _ref;

  @override
  Future<bool> went(String appointmentId) async {
    final client = _ref.read(supabaseClientProvider);
    final row = await client
        .from('zad_appointments')
        .select('status')
        .eq('id', appointmentId)
        .maybeSingle();
    final status = row?['status'];
    if (status == 'done') return true;
    // An old notification must not revive a cancelled appointment as done.
    if (status != 'upcoming') return false;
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
