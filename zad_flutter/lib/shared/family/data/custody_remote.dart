/// Where a child stays between two linked homes (E29). Reading is
/// `zad_custody_view`, already from this home's side; propose, approve,
/// decline, stop and the temporary delegation go through the one door, which
/// decides who may.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';

/// One version of a schedule. `days` is `o` (ours) or `t` (theirs) per day,
/// 7 or 14 of them, starting at `cycleStart` (`yyyy-MM-dd`).
typedef CustodyVersion = ({
  String id,
  String days,
  String cycleStart,
  String handover,
  String timezone,
});

/// The approved version, with the server's answer for now. `next` is the next
/// handover in the schedule's own zone (`yyyy-MM-ddTHH:mm`).
typedef CustodyActive = ({
  CustodyVersion version,
  bool todayOurs,
  String next,
  bool nextOurs,
});

/// A version waiting for the other home; `mine` when this home proposed it.
typedef CustodyPending = ({CustodyVersion version, bool mine});

/// A temporary hand-over of responsibility, offered or running. `until` is its
/// last day (`yyyy-MM-dd`), `ours` when this home receives it, `mine` when this
/// home offered it.
typedef CustodyDelegation = ({
  String id,
  bool pending,
  String until,
  bool ours,
  bool mine,
});

/// One child with something approved or waiting.
typedef CustodyChild = ({
  String id,
  String? homeName,
  String? name,
  bool needsChild,
  CustodyActive? active,
  CustodyPending? pending,
  CustodyDelegation? delegation,
  bool canDelegate,
});

/// A linked home, or a child with an account in this home.
typedef Named = ({String id, String? name});

/// `zad_custody_view`'s answer.
typedef Custody = ({
  bool canManage,
  bool canMessage,
  List<Named> links,
  List<Named> myChildren,
  List<CustodyChild> children,
});

/// How this home says which child: its own account, or a name it types.
typedef ChildPick = ({String? memberId, String? name});

CustodyVersion _version(Map<dynamic, dynamic> v) => (
  id: v['schedule_id'] as String,
  days: v['days'] as String,
  cycleStart: v['cycle_start'] as String,
  handover: v['handover'] as String,
  timezone: v['timezone'] as String,
);

/// `zad_custody_view`'s answer.
Custody custodyFromJson(Object? json) {
  final map = Map<String, dynamic>.from(json! as Map);
  List<Named> named(String key, String id) => <Named>[
    for (final raw in map[key] as List<dynamic>)
      (id: (raw as Map)[id] as String, name: raw['name'] as String?),
  ];
  return (
    canManage: map['can_manage'] == true,
    canMessage: map['can_message'] == true,
    links: named('links', 'link_id'),
    myChildren: named('my_children', 'member_id'),
    children: <CustodyChild>[
      for (final raw in map['children'] as List<dynamic>)
        (
          id: (raw as Map)['child_id'] as String,
          homeName: raw['home_name'] as String?,
          name: raw['child_name'] as String?,
          needsChild: raw['needs_child'] == true,
          active: switch (raw['active']) {
            final Map<dynamic, dynamic> a => (
              version: _version(a),
              todayOurs: a['today'] == 'ours',
              next: a['next'] as String,
              nextOurs: a['next_home'] == 'ours',
            ),
            _ => null,
          },
          pending: switch (raw['pending']) {
            final Map<dynamic, dynamic> p => (
              version: _version(p),
              mine: p['mine'] == true,
            ),
            _ => null,
          },
          delegation: switch (raw['delegation']) {
            final Map<dynamic, dynamic> d => (
              id: d['delegation_id'] as String,
              pending: d['status'] == 'pending',
              until: d['until'] as String,
              ours: d['ours'] == true,
              mine: d['mine'] == true,
            ),
            _ => null,
          },
          canDelegate: raw['can_delegate'] == true,
        ),
    ],
  );
}

/// Reads and writes. A refusal throws `ServerRefusal`.
abstract interface class CustodyRemote {
  /// This home's view.
  Future<Custody> load();

  /// Proposes a new schedule ([linkId] and [child]) or a change ([childId]).
  Future<void> propose({
    required String days,
    required String handover,
    required String timezone,
    required String anchor,
    String? linkId,
    ChildPick? child,
    String? childId,
  });

  /// Approves exactly that version, saying which child the first time.
  Future<void> confirm(String scheduleId, {ChildPick? child});

  /// Declines that version.
  Future<void> decline(String scheduleId);

  /// Stops the child's schedule for both homes.
  Future<void> stop(String childId);

  /// Offers the other home responsibility to the end of [until]
  /// (`yyyy-MM-dd`).
  Future<void> delegate(String childId, String until);

  /// The other home takes it on.
  Future<void> acceptDelegation(String delegationId);

  /// The other home refuses it.
  Future<void> declineDelegation(String delegationId);

  /// Either home withdraws or ends it.
  Future<void> stopDelegation(String delegationId);
}

/// Over Supabase.
class SupabaseCustodyRemote implements CustodyRemote {
  /// Creates the remote.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<Custody> load() async =>
      custodyFromJson(await _client.rpc<Object?>('zad_custody_view'));

  Map<String, dynamic> _child(ChildPick? child) => <String, dynamic>{
    'child_member_id': ?child?.memberId,
    'child_name': ?child?.name,
  };

  @override
  Future<void> propose({
    required String days,
    required String handover,
    required String timezone,
    required String anchor,
    String? linkId,
    ChildPick? child,
    String? childId,
  }) => _commit('family.custody_proposed', <String, dynamic>{
    'days': days,
    'handover': handover,
    'timezone': timezone,
    'anchor': anchor,
    'link_id': ?linkId,
    'child_id': ?childId,
    ..._child(child),
  });

  @override
  Future<void> confirm(String scheduleId, {ChildPick? child}) => _commit(
    'family.custody_confirmed',
    <String, dynamic>{'schedule_id': scheduleId, ..._child(child)},
  );

  @override
  Future<void> decline(String scheduleId) => _commit(
    'family.custody_declined',
    <String, dynamic>{'schedule_id': scheduleId},
  );

  @override
  Future<void> stop(String childId) =>
      _commit('family.custody_stopped', <String, dynamic>{'child_id': childId});

  @override
  Future<void> delegate(String childId, String until) => _commit(
    'family.custody_delegated',
    <String, dynamic>{'child_id': childId, 'until': until},
  );

  @override
  Future<void> acceptDelegation(String delegationId) => _commit(
    'family.custody_delegation_accepted',
    <String, dynamic>{'delegation_id': delegationId},
  );

  @override
  Future<void> declineDelegation(String delegationId) => _commit(
    'family.custody_delegation_declined',
    <String, dynamic>{'delegation_id': delegationId},
  );

  @override
  Future<void> stopDelegation(String delegationId) => _commit(
    'family.custody_delegation_stopped',
    <String, dynamic>{'delegation_id': delegationId},
  );

  Future<void> _commit(String kind, Map<String, dynamic> payload) async {
    await commitMyIntent(
      _client,
      kind: kind,
      clientEventId: 'custody:${newTraceId()}',
      payload: payload,
    );
  }
}

/// The remote.
final custodyRemoteProvider = Provider<CustodyRemote>(
  (ref) => SupabaseCustodyRemote(ref.watch(supabaseClientProvider)),
);

/// This home's schedules; refetched with `ref.invalidate` after any change.
final FutureProvider<Custody> familyCustodyProvider =
    FutureProvider.autoDispose<Custody>(
      (ref) => ref.watch(custodyRemoteProvider).load(),
    );
