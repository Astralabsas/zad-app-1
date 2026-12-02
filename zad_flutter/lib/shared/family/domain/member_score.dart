/// The score on a family member's profile, 0–100%: how much of what was asked
/// of them they did. It is a number about the person's own effort, never about
/// money held — a child's score reads no balance, no goal amount and no
/// spending, so two children are never compared by what they have.
///
/// Three parts, each a fraction 0–1, and only the parts that exist count (a
/// member with no chores is not punished for it; the others carry the score):
///   - chores and commitments: done ÷ assigned;
///   - goals: an adult's own savings goal (balance ÷ goal);
///   - tasbiha: the tree's count against [tasbihaTarget].
library;

import 'package:flutter/foundation.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';

/// Tasbihat that fill the tree part of the score.
const int tasbihaTarget = 100;

/// A member's score and what it is made of.
@immutable
class MemberScore {
  /// Creates a score from its parts; null means "this part does not exist".
  const new({
    this.chores,
    this.goal,
    this.tasbiha,
    this.done = 0,
    this.total = 0,
  });

  /// Reads [member]'s score from the family's chores and trees.
  factory of(
    FamilyMember member, {
    required List<Chore> chores,
    required List<TasbihaTree> trees,
  }) {
    final mine = chores.where((c) => c.assignedTo == member.id).toList();
    final done = mine.where((c) => c.isCompleted).length;
    final tree = trees.where((t) => t.userId == member.userId).toList();
    final adult = member.role != FamilyRole.child;
    return MemberScore(
      done: done,
      total: mine.length,
      chores: mine.isEmpty ? null : done / mine.length,
      goal: adult && member.savingsGoal > 0
          ? member.balance / member.savingsGoal
          : null,
      tasbiha: tree.isEmpty
          ? null
          : tree.fold<int>(0, (a, t) => a + t.score) / tasbihaTarget,
    );
  }

  /// done ÷ assigned chores, or null with none assigned.
  final double? chores;

  /// An adult's savings goal reached so far, or null for a child or no goal.
  final double? goal;

  /// The tree against [tasbihaTarget], or null with no tree.
  final double? tasbiha;

  /// Chores finished.
  final int done;

  /// Chores assigned.
  final int total;

  static const double _wChores = 0.5;
  static const double _wGoal = 0.25;
  static const double _wTasbiha = 0.25;

  /// The score as a whole number 0–100; null when nothing counts yet.
  int? get percent {
    var sum = 0.0;
    var weight = 0.0;
    void add(double? part, double w) {
      if (part == null) return;
      sum += part.clamp(0, 1) * w;
      weight += w;
    }

    add(chores, _wChores);
    add(goal, _wGoal);
    add(tasbiha, _wTasbiha);
    return weight == 0 ? null : (sum / weight * 100).round();
  }
}
