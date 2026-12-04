/// Relatives without the app: who the customer's medicines are for, and who
/// gets each one's reminders (`zad_view_relatives` and the two writes). The
/// server decides who may be chosen; this only reads and asks.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';

/// Calls one server function. The seam tests replace.
typedef RelativesRpc = Future<dynamic> Function(
  String function,
  Map<String, dynamic> params,
);

/// An adult family member who can be made responsible.
typedef CareAdult = ({String userId, String name});

/// A relative and who looks after the reminders; `status` is null when it is
/// the customer.
typedef CarePerson = ({String person, String? responsibleId, String? status});

/// Someone asked the customer to look after a relative's reminders.
typedef CareRequest = ({
  String ownerId,
  String? ownerName,
  String person,
  String status,
});

/// `zad_view_relatives`.
class RelativesView {
  /// Creates a view.
  const new({
    this.canAssign = false,
    this.adults = const <CareAdult>[],
    this.people = const <CarePerson>[],
    this.requests = const <CareRequest>[],
  });

  /// Reads the server's answer; a refusal or an odd shape is the empty view.
  factory fromJson(Object? json) {
    if (json is! Map || json['ok'] != true) return const RelativesView();
    Iterable<Map<dynamic, dynamic>> rows(String key) =>
        (json[key] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<dynamic, dynamic>>();
    return RelativesView(
      canAssign: json['can_assign'] == true,
      adults: <CareAdult>[
        for (final a in rows('adults'))
          (userId: '${a['user_id']}', name: '${a['name']}'),
      ],
      people: <CarePerson>[
        for (final p in rows('people'))
          (
            person: '${p['person']}',
            responsibleId: p['responsible_id'] as String?,
            status: p['status'] as String?,
          ),
      ],
      requests: <CareRequest>[
        for (final r in rows('requests'))
          (
            ownerId: '${r['owner_id']}',
            ownerName: r['owner_name'] as String?,
            person: '${r['person']}',
            status: '${r['status']}',
          ),
      ],
    );
  }

  /// Whether the customer is a family head with someone to choose.
  final bool canAssign;

  /// Who can be chosen.
  final List<CareAdult> adults;

  /// The relatives the customer manages.
  final List<CarePerson> people;

  /// What the customer was asked to look after.
  final List<CareRequest> requests;
}

/// The reads and writes. Online only: a responsibility that changed hands
/// hours later from an outbox would surprise both sides.
class RelativesRepository {
  /// Creates the repository over the given `rpc`.
  const new(this._rpc);

  final RelativesRpc _rpc;

  /// The view; empty when it cannot be read.
  Future<RelativesView> fetch() async {
    try {
      return RelativesView.fromJson(
        await _rpc('zad_view_relatives', const <String, dynamic>{}),
      );
    } on Object {
      return const RelativesView();
    }
  }

  /// The head chooses; a null [responsibleId] is the head again.
  Future<bool> setResponsible(String person, String? responsibleId) => _write(
    'zad_relative_set_responsible',
    <String, dynamic>{'p_person': person, 'p_responsible': responsibleId},
  );

  /// The chosen one accepts, refuses or withdraws.
  Future<bool> respond(String ownerId, String person, {required bool accept}) =>
      _write('zad_relative_respond', <String, dynamic>{
        'p_owner': ownerId,
        'p_person': person,
        'p_accept': accept,
      });

  Future<bool> _write(String function, Map<String, dynamic> params) async {
    try {
      final answer = await _rpc(function, params);
      return answer is Map && answer['ok'] == true;
    } on Object {
      return false;
    }
  }
}

/// The repository over the signed-in client.
final relativesRepositoryProvider = Provider<RelativesRepository>(
  (ref) => RelativesRepository((fn, params) async {
    return await ref
        .read(supabaseClientProvider)
        .rpc<dynamic>(fn, params: params);
  }),
);

/// The view, read again when the names on the customer's medicines change.
final FutureProvider<RelativesView> relativesViewProvider =
    FutureProvider.autoDispose<RelativesView>((ref) {
      ref.watch(
        pharmacyControllerProvider.select(
          (v) => v.medicines.map((m) => m.forPerson ?? '').join('|'),
        ),
      );
      return ref.watch(relativesRepositoryProvider).fetch();
    });
