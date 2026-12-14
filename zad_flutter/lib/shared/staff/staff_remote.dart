/// Household staff (a driver) and their trips (2.6). Reading is plain selects:
/// the server's row rules show a staff member only his own rows and an admin
/// all of his household's. Writing is five server functions that decide who
/// may. Staff are not family members, so nothing else of the household reaches
/// them.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/sync_failure.dart';

/// One trip. `at` is when, if the admin said.
typedef Trip = ({
  String id,
  String staffId,
  String title,
  String? place,
  DateTime? at,
  String status,
});

/// One staff member of a household. `code` is set until he uses it.
typedef StaffMember = ({
  String id,
  String kind,
  String? label,
  String? code,
  bool claimed,
});

/// An admin's view of one household's staff and trips.
typedef StaffBoard = ({List<StaffMember> staff, List<Trip> trips});

Trip _trip(Map<String, dynamic> r) => (
  id: r['id'] as String,
  staffId: r['staff_id'] as String,
  title: r['title'] as String,
  place: r['place'] as String?,
  at: r['at'] == null ? null : DateTime.parse(r['at'] as String).toLocal(),
  status: r['status'] as String,
);

/// Reads and writes. A refusal throws `ServerRefusal`.
class StaffRemote {
  /// Creates it.
  const new(this._client);

  final SupabaseClient _client;

  Future<void> _call(String fn, Map<String, dynamic> params) async {
    final answer = await _client.rpc<Object?>(fn, params: params);
    final map = answer is Map ? answer : const <String, dynamic>{};
    if (map['ok'] != true) {
      throw ServerRefusal(fn, (map['reason'] as String?) ?? 'failed');
    }
  }

  /// The trips assigned to me, or null when I am not staff anywhere.
  Future<List<Trip>?> myTrips(String userId) async {
    final mine = await _client
        .from('zad_household_staff')
        .select('id')
        .eq('user_id', userId);
    if (mine.isEmpty) return null;
    final rows = await _client
        .from('zad_trips')
        .select('id,staff_id,title,place,at,status')
        .inFilter('staff_id', <String>[for (final r in mine) r['id'] as String])
        .neq('status', 'cancelled')
        .order('at', ascending: true, nullsFirst: false);
    return <Trip>[for (final r in rows) _trip(r)];
  }

  /// A household's staff and trips (admin only: others get nothing).
  Future<StaffBoard> board(String familyId) async {
    final staff = await _client
        .from('zad_household_staff')
        .select('id,kind,label,claim_code,user_id')
        .eq('family_id', familyId)
        .order('created_at');
    final trips = await _client
        .from('zad_trips')
        .select('id,staff_id,title,place,at,status')
        .eq('family_id', familyId)
        .neq('status', 'cancelled')
        .order('at', ascending: true, nullsFirst: false);
    return (
      staff: <StaffMember>[
        for (final r in staff)
          (
            id: r['id'] as String,
            kind: r['kind'] as String,
            label: r['label'] as String?,
            code: r['claim_code'] as String?,
            claimed: r['user_id'] != null,
          ),
      ],
      trips: <Trip>[for (final r in trips) _trip(r)],
    );
  }

  /// Makes a one-time code for a new staff member and returns it.
  Future<String> invite(String familyId, String kind, String? label) async {
    final answer = await _client.rpc<Object?>(
      'zad_staff_invite',
      params: <String, dynamic>{
        'p_family': familyId,
        'p_kind': kind,
        'p_label': label,
      },
    );
    final map = answer is Map ? answer : const <String, dynamic>{};
    if (map['ok'] != true) {
      throw ServerRefusal(
        'zad_staff_invite',
        (map['reason'] as String?) ?? 'failed',
      );
    }
    return map['code'] as String;
  }

  /// Uses a code from a household.
  Future<void> claim(String code) =>
      _call('zad_staff_claim', <String, dynamic>{'p_code': code});

  /// Takes a staff member (and his trips) out.
  Future<void> remove(String staffId) =>
      _call('zad_staff_remove', <String, dynamic>{'p_staff': staffId});

  /// Assigns a trip.
  Future<void> addTrip(String staffId, String title, String? place) => _call(
    'zad_trip_add',
    <String, dynamic>{'p_staff': staffId, 'p_title': title, 'p_place': place},
  );

  /// Sets a trip's status: `pending`, `done` or `cancelled`.
  Future<void> setStatus(String tripId, String status) => _call(
    'zad_trip_set_status',
    <String, dynamic>{'p_trip': tripId, 'p_status': status},
  );
}

/// The remote.
final staffRemoteProvider = Provider<StaffRemote>(
  (ref) => StaffRemote(ref.watch(supabaseClientProvider)),
);

/// My trips, or null when I am not staff.
final FutureProvider<List<Trip>?> myTripsProvider = FutureProvider<List<Trip>?>(
  (ref) async {
    final user = ref.watch(supabaseClientProvider).auth.currentUser;
    if (user == null) return null;
    final trips = await ref.watch(staffRemoteProvider).myTrips(user.id);
    return trips;
  },
);

/// A household's staff board, for its admin.
// ignore: specify_nonobvious_property_types
final staffBoardProvider = FutureProvider.family<StaffBoard, String>(
  (ref, familyId) => ref.watch(staffRemoteProvider).board(familyId),
);
