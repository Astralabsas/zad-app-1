import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/family/domain/chore_load.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';

/// Unit tests for [choreLoad] workload calculation logic.
void main() {
  const m1 = FamilyMember(
    id: 'm1',
    userId: 'u1',
    role: FamilyRole.member,
    alias: 'Alice',
  );

  const m2 = FamilyMember(
    id: 'm2',
    userId: 'u2',
    role: FamilyRole.member,
    alias: 'Bob',
  );

  final now = DateTime(2025, 1, 10, 12);

  test('credit goes to the finisher not the owner', () {
    final chores = <Chore>[
      Chore(
        id: 'c1',
        assignedTo: 'm1',
        title: 'Dishes',
        isCompleted: true,
        completedBy: 'u2',
        completedAt: now,
        minutes: 20,
      ),
    ];

    final result = choreLoad(<FamilyMember>[m1, m2], chores, now);

    expect(result.length, equals(2));
    expect(result[0].member.id, equals('m2'));
    expect(result[0].done, equals(1));
    expect(result[0].doneMinutes, equals(20));
    expect(result[0].open, equals(0));

    expect(result[1].member.id, equals('m1'));
    expect(result[1].done, equals(0));
    expect(result[1].doneMinutes, equals(0));
    expect(result[1].open, equals(0));
  });

  test('unknown finisher falls back to the owner', () {
    final chores = <Chore>[
      Chore(
        id: 'c1',
        assignedTo: 'm1',
        title: 'Dishes',
        isCompleted: true,
        completedBy: 'unknown_user',
        completedAt: now,
        minutes: 30,
      ),
    ];

    final result = choreLoad(<FamilyMember>[m1, m2], chores, now);

    expect(result.length, equals(2));
    expect(result[0].member.id, equals('m1'));
    expect(result[0].done, equals(1));
    expect(result[0].doneMinutes, equals(30));
    expect(result[0].open, equals(0));

    expect(result[1].member.id, equals('m2'));
    expect(result[1].done, equals(0));
    expect(result[1].doneMinutes, equals(0));
    expect(result[1].open, equals(0));
  });

  test('8 days old is ignored and exactly 7 days is counted', () {
    final eightDaysAgo = now.subtract(const Duration(days: 8));
    final exactlySevenDaysAgo = now.subtract(const Duration(days: 7));

    final chores = <Chore>[
      Chore(
        id: 'c1',
        assignedTo: 'm1',
        title: 'Old Chore',
        isCompleted: true,
        completedBy: 'u1',
        completedAt: eightDaysAgo,
        minutes: 25,
      ),
      Chore(
        id: 'c2',
        assignedTo: 'm1',
        title: 'Seven Days Chore',
        isCompleted: true,
        completedBy: 'u1',
        completedAt: exactlySevenDaysAgo,
        minutes: 10,
      ),
    ];

    final result = choreLoad(<FamilyMember>[m1, m2], chores, now);

    expect(result.length, equals(2));
    expect(result[0].member.id, equals('m1'));
    expect(result[0].done, equals(1));
    expect(result[0].doneMinutes, equals(10));

    expect(result[1].member.id, equals('m2'));
    expect(result[1].done, equals(0));
    expect(result[1].doneMinutes, equals(0));
  });

  test('null minutes counts as 15', () {
    final chores = <Chore>[
      Chore(
        id: 'c1',
        assignedTo: 'm1',
        title: 'Unestimated Chore',
        isCompleted: true,
        completedBy: 'u1',
        completedAt: now,
      ),
    ];

    final result = choreLoad(<FamilyMember>[m1, m2], chores, now);

    expect(result.length, equals(2));
    expect(result[0].member.id, equals('m1'));
    expect(result[0].done, equals(1));
    expect(result[0].doneMinutes, equals(15));
  });

  test('finished with no date is neither done this week nor open', () {
    const chores = <Chore>[
      Chore(id: 'c1', assignedTo: 'm1', title: 'Old', isCompleted: true),
    ];

    expect(choreLoad(<FamilyMember>[m1, m2], chores, now), isEmpty);
  });

  test('one member returns empty list', () {
    final chores = <Chore>[
      Chore(
        id: 'c1',
        assignedTo: 'm1',
        title: 'Chore',
        isCompleted: true,
        completedBy: 'u1',
        completedAt: now,
        minutes: 15,
      ),
    ];

    final result = choreLoad(<FamilyMember>[m1], chores, now);

    expect(result, isEmpty);
  });

  test('nothing counted returns empty list', () {
    final oldChore = Chore(
      id: 'c1',
      assignedTo: 'm1',
      title: 'Very Old',
      isCompleted: true,
      completedBy: 'u1',
      completedAt: now.subtract(const Duration(days: 9)),
      minutes: 20,
    );

    final result = choreLoad(<FamilyMember>[m1, m2], <Chore>[oldChore], now);

    expect(result, isEmpty);
  });

  test('tie keeps original order', () {
    final chores = <Chore>[
      const Chore(id: 'c1', assignedTo: 'm1', title: 'Open 1'),
      const Chore(id: 'c2', assignedTo: 'm2', title: 'Open 2'),
    ];

    final result = choreLoad(<FamilyMember>[m1, m2], chores, now);

    expect(result.length, equals(2));
    expect(result[0].member.id, equals('m1'));
    expect(result[0].open, equals(1));
    expect(result[1].member.id, equals('m2'));
    expect(result[1].open, equals(1));
  });

  test('a member with nothing still has a row', () {
    final chores = <Chore>[
      Chore(
        id: 'c1',
        assignedTo: 'm1',
        title: 'Chore for M1',
        isCompleted: true,
        completedBy: 'u1',
        completedAt: now,
        minutes: 20,
      ),
    ];

    final result = choreLoad(<FamilyMember>[m1, m2], chores, now);

    expect(result.length, equals(2));
    expect(result[0].member.id, equals('m1'));
    expect(result[0].done, equals(1));
    expect(result[0].doneMinutes, equals(20));
    expect(result[0].open, equals(0));

    expect(result[1].member.id, equals('m2'));
    expect(result[1].done, equals(0));
    expect(result[1].doneMinutes, equals(0));
    expect(result[1].open, equals(0));
  });
}
