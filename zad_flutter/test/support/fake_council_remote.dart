// A council door that answers from one fixed state and remembers what it was
// asked to do. The real one is the server's `zad_council_*` functions.

import 'package:zad/shared/family/data/council_remote.dart';

/// One open session with a saved vote, and one settled session to rate.
CouncilState tourCouncil() => (
  enabled: true,
  inFamily: true,
  canOpenProtected: true,
  sessions: <CouncilSession>[
    (
      id: 'o1',
      topic: 'نروح فين الإجازة؟',
      domain: 'general',
      options: <String>['الساحل', 'الأقصر'],
      status: 'open',
      closesAt: DateTime.now().add(const Duration(hours: 30)),
      mine: true,
      canResolve: true,
      canVeto: true,
      myVotes: <String, CouncilVote>{'الساحل': (score: 1, veto: false)},
      voted: 2,
      members: 4,
      decision: null,
      iGaveWay: false,
      canRate: false,
      outcome: null,
    ),
    (
      id: 'r1',
      topic: 'عشاء الجمعة',
      domain: 'general',
      options: <String>['كشري', 'بيتزا'],
      status: 'resolved',
      closesAt: null,
      mine: false,
      canResolve: false,
      canVeto: false,
      myVotes: <String, CouncilVote>{},
      voted: 4,
      members: 4,
      decision: 'كشري',
      iGaveWay: true,
      canRate: true,
      outcome: null,
    ),
  ],
);

/// The fake.
class FakeCouncilRemote implements CouncilRemote {
  /// Creates one over [data].
  new(this.data);

  /// What the server answers with.
  CouncilState data;

  /// A reason every write is refused with, if set.
  String? refuse;

  /// `have` / `need` sent with a refusal.
  int? have;

  /// See [have].
  int? need;

  /// What was asked, in order.
  final List<String> calls = <String>[];

  Future<void> _call(String what) async {
    calls.add(what);
    final reason = refuse;
    if (reason != null) {
      throw CouncilRefusal('zad_council', reason, have: have, need: need);
    }
  }

  @override
  Future<CouncilState> load() async => data;

  @override
  Future<void> open({
    required String topic,
    required String domain,
    required List<String> options,
    required int hours,
  }) => _call('open $topic $domain ${options.join('|')} $hours');

  @override
  Future<void> vote(
    String session,
    String option, {
    required int score,
    required bool veto,
  }) => _call('vote $session $option $score $veto');

  @override
  Future<String> resolve(String session) async {
    await _call('resolve $session');
    return '';
  }

  @override
  Future<void> outcome(String session, {required bool worked}) =>
      _call('outcome $session $worked');
}
