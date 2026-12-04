/// The score on a family member's profile, 0–100%: how much of what was asked
/// of them they did. The server computes it (`zad_view_family_member_scores`:
/// chores 50%, an adult's savings goal 25%, the tasbiha tree 25%, only the
/// parts that exist); this reads the answer and never recomputes it. It is a
/// number about the person's own effort — the reply carries no balance, no
/// goal amount and no spending, so two children are never compared by what
/// they have.
library;

import 'package:flutter/foundation.dart';

/// A member's score and what it is made of, as the server answered.
@immutable
class MemberScore {
  /// Creates a score.
  const new({
    this.percent,
    this.chores,
    this.goal,
    this.tasbiha,
    this.done = 0,
    this.total = 0,
    this.trees = 0,
    this.invitedByName,
    this.iAmResponsible = false,
  });

  /// Reads one `members[]` entry of the server's answer.
  factory fromJson(Map<String, dynamic> j) => MemberScore(
    percent: (j['percent'] as num?)?.toInt(),
    chores: (j['chores_part'] as num?)?.toDouble(),
    goal: (j['goal_part'] as num?)?.toDouble(),
    tasbiha: (j['tasbiha_part'] as num?)?.toDouble(),
    done: (j['chores_done'] as num?)?.toInt() ?? 0,
    total: (j['chores_total'] as num?)?.toInt() ?? 0,
    trees: (j['trees'] as num?)?.toInt() ?? 0,
    invitedByName: _name(j['invited_by_name']),
    iAmResponsible: j['i_am_responsible'] == true,
  );

  /// The whole-number score 0–100; null when nothing counts yet.
  final int? percent;

  /// Done ÷ assigned chores, or null with none assigned.
  final double? chores;

  /// An adult's savings goal reached so far, or null for a child or no goal.
  final double? goal;

  /// The tree part, or null with no tree.
  final double? tasbiha;

  /// Chores finished.
  final int done;

  /// Chores assigned.
  final int total;

  /// Trees the member holds.
  final int trees;

  /// Who invited them (and so answers for them), when the server knows.
  final String? invitedByName;

  /// Whether the viewer may edit this member's traits.
  final bool iAmResponsible;

  static String? _name(Object? v) {
    final s = (v as String?)?.trim();
    return s == null || s.isEmpty ? null : s;
  }
}

/// The server's answer for the whole family, by `family_members.id`.
@immutable
class FamilyMemberScores {
  /// Creates it.
  const new(this.byId);

  /// Reads the answer; empty on `ok: false` or anything unexpected.
  factory tryParse(Object? raw) {
    if (raw is! Map || raw['ok'] != true || raw['members'] is! List) {
      return const FamilyMemberScores(<String, MemberScore>{});
    }
    final out = <String, MemberScore>{};
    for (final m in raw['members'] as List) {
      if (m is Map && m['id'] is String) {
        out[m['id'] as String] = MemberScore.fromJson(
          Map<String, dynamic>.from(m),
        );
      }
    }
    return FamilyMemberScores(out);
  }

  /// The scores.
  final Map<String, MemberScore> byId;

  /// [id]'s score, or an empty one (nothing counts, shown as «—»).
  MemberScore of(String id) => byId[id] ?? const MemberScore();
}
