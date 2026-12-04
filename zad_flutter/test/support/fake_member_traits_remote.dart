// A member-traits door that answers from one fixed view. The real one is the
// server's `zad_member_traits`; nothing here filters or infers anything.

import 'package:zad/shared/family/data/member_traits_remote.dart';

/// The account's own traits, as the tour shows them: one interest the server
/// read from the transactions, one fact the account wrote itself.
MemberTraits tourOwnTraits() => MemberTraits.fromJson(const <String, dynamic>{
  'is_me': true,
  'inference': 'self',
  'can_share': true,
  'can_add': true,
  'facts': <dynamic>[
    <String, dynamic>{
      'id': 'f1',
      'text': 'بحب القهوة الصبح',
      'source': 'you',
      'date': '2026-11-28',
      'can_delete': true,
    },
  ],
  'traits': <dynamic>[
    <String, dynamic>{
      'key': 'place:1',
      'kind': 'interest',
      'source': 'transactions',
      'data': <String, dynamic>{'name': 'كافيه الركن'},
      'date': '2026-12-01',
      'evidence': 4,
    },
  ],
});

/// The fake. Writes are recorded, not sent.
class FakeMemberTraitsRemote implements MemberTraitsRemote {
  /// Creates one over [answer].
  new(this.answer);

  /// What the server answers with.
  MemberTraits answer;

  /// What was asked, in order.
  final List<String> calls = <String>[];

  @override
  Future<MemberTraits> fetch(String? member) async => answer;

  @override
  Future<void> add(String? member, String text) async => calls.add('add:$text');

  @override
  Future<void> delete(String id) async => calls.add('delete:$id');

  @override
  Future<void> judge(String? member, String key, String verdict) async =>
      calls.add('judge:$key:$verdict');

  @override
  Future<void> consent(String status) async => calls.add('consent:$status');
}
