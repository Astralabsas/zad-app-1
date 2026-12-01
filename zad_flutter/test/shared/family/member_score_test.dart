// The profile score: 0–100% from chores, an adult's own goal and the tree,
// only the parts that exist, and never a child's money.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/family/domain/member_score.dart';

FamilyMember _m(FamilyRole role, {double balance = 0, double goal = 0}) =>
    FamilyMember(
      id: 'm',
      userId: 'u',
      role: role,
      alias: 'x',
      balance: balance,
      savingsGoal: goal,
    );

Chore _c({required bool done}) => Chore(
  id: '${done}_${DateTime.now().microsecondsSinceEpoch}',
  assignedTo: 'm',
  title: 't',
  isCompleted: done,
);

void main() {
  test('nothing counts yet: no score, not zero', () {
    final s = MemberScore.of(
      _m(FamilyRole.member),
      chores: const [],
      trees: const [],
    );
    expect(s.percent, isNull);
  });

  test('chores alone carry the score', () {
    final s = MemberScore.of(
      _m(FamilyRole.member),
      chores: [_c(done: true), _c(done: false)],
      trees: const [],
    );
    expect(s.percent, 50);
    expect((s.done, s.total), (1, 2));
  });

  test('chores, goal and tree weigh 50/25/25', () {
    final s = MemberScore.of(
      _m(FamilyRole.member, balance: 50, goal: 100),
      chores: [_c(done: true)],
      trees: const [TasbihaTree(userId: 'u', name: 'n', score: 100)],
    );
    // 1×.5 + .5×.25 + 1×.25 = .875
    expect(s.percent, 88);
  });

  test('a child score ignores balance and goal', () {
    final s = MemberScore.of(
      _m(FamilyRole.child, balance: 1000, goal: 10),
      chores: [_c(done: false)],
      trees: const [],
    );
    expect(s.goal, isNull);
    expect(s.percent, 0);
  });

  test('over-achieving a part is capped at 100', () {
    final s = MemberScore.of(
      _m(FamilyRole.member, balance: 900, goal: 100),
      chores: const [],
      trees: const [],
    );
    expect(s.percent, 100);
  });
}
