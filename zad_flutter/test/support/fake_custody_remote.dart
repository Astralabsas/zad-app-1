// A custody door that answers from one fixed view and remembers what it was
// asked to do. The real one is the server's `zad_custody_view` and the one
// commit door; nothing here decides anything.

import 'package:zad/shared/family/data/custody_remote.dart';

/// One child on a schedule, with a temporary hand-over offered to this home.
CustodyChild tourCustodyChild() => (
  id: 'c1',
  homeName: 'نور',
  name: 'سامي',
  needsChild: false,
  active: (
    version: (
      id: 's1',
      days: 'oootttt',
      cycleStart: '2027-01-02',
      handover: '18:00',
      timezone: 'Africa/Cairo',
    ),
    todayOurs: false,
    next: '2027-01-09T18:00',
    nextOurs: true,
  ),
  pending: null,
  delegation: (
    id: 'd1',
    pending: true,
    until: '2027-01-20',
    ours: true,
    mine: false,
  ),
  canDelegate: true,
);

/// The fake.
class FakeCustodyRemote implements CustodyRemote {
  /// Creates one over [data].
  new(this.data);

  /// What the server answers with.
  Custody data;

  /// What was asked, in order.
  final List<String> calls = <String>[];

  @override
  Future<Custody> load() async => data;

  @override
  Future<void> propose({
    required String days,
    required String handover,
    required String timezone,
    required String anchor,
    String? linkId,
    ChildPick? child,
    String? childId,
  }) async => calls.add('propose');

  @override
  Future<void> confirm(String scheduleId, {ChildPick? child}) async =>
      calls.add('confirm:$scheduleId');

  @override
  Future<void> decline(String scheduleId) async =>
      calls.add('decline:$scheduleId');

  @override
  Future<void> stop(String childId) async => calls.add('stop:$childId');

  @override
  Future<void> delegate(String childId, String until) async =>
      calls.add('delegate:$childId:$until');

  @override
  Future<void> acceptDelegation(String delegationId) async =>
      calls.add('accept:$delegationId');

  @override
  Future<void> declineDelegation(String delegationId) async =>
      calls.add('decline_delegation:$delegationId');

  @override
  Future<void> stopDelegation(String delegationId) async =>
      calls.add('end:$delegationId');
}
