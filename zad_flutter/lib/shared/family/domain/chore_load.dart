import 'package:flutter/foundation.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';

/// Represents chore workload statistics for a single family member.
@immutable
class ChoreLoad {
  /// Creates a [ChoreLoad] instance.
  const new({
    required this.member,
    required this.done,
    required this.doneMinutes,
    required this.open,
  });

  /// The family member.
  final FamilyMember member;

  /// Number of completed chores counted for this member.
  final int done;

  /// Total minutes of completed chores counted for this member.
  final int doneMinutes;

  /// Number of open chores assigned to this member.
  final int open;
}

/// Calculates the chore workload for a list of family members.
///
/// Returns an empty list if there are fewer than 2 members or if no chores
/// were counted. Otherwise returns one [ChoreLoad] entry for every member,
/// sorted by [ChoreLoad.doneMinutes] descending, then [ChoreLoad.open]
/// descending, preserving original list order as tie-breaker.
List<ChoreLoad> choreLoad(
  List<FamilyMember> members,
  List<Chore> chores,
  DateTime now,
) {
  if (members.length < 2) {
    return <ChoreLoad>[];
  }

  final cutoff = now.subtract(const Duration(days: 7));
  final byId = <String, int>{for (final (i, m) in members.indexed) m.id: i};
  final byUser = <String, int>{
    for (final (i, m) in members.indexed)
      if (m.userId.isNotEmpty) m.userId: i,
  };
  final done = List<int>.filled(members.length, 0);
  final minutes = List<int>.filled(members.length, 0);
  final open = List<int>.filled(members.length, 0);
  var counted = 0;

  for (final chore in chores) {
    final owner = byId[chore.assignedTo];
    if (!chore.isCompleted) {
      if (owner == null) continue;
      open[owner]++;
      counted++;
      continue;
    }
    final at = chore.completedAt;
    final doer = byUser[chore.completedBy] ?? owner;
    if (at == null || at.isBefore(cutoff) || doer == null) continue;
    done[doer]++;
    minutes[doer] += chore.minutes ?? 15;
    counted++;
  }
  if (counted == 0) return <ChoreLoad>[];

  final order = List<int>.generate(members.length, (i) => i)
    ..sort((a, b) {
      final byDone = minutes[b].compareTo(minutes[a]);
      if (byDone != 0) return byDone;
      final byOpen = open[b].compareTo(open[a]);
      return byOpen != 0 ? byOpen : a.compareTo(b);
    });
  return <ChoreLoad>[
    for (final i in order)
      ChoreLoad(
        member: members[i],
        done: done[i],
        doneMinutes: minutes[i],
        open: open[i],
      ),
  ];
}
