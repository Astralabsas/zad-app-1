/// The family's member scores, asked of the server again whenever a chore is
/// ticked or a tree grows. Nothing is computed here.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/member_score.dart';

/// Scores by member id; empty when there is no family or the server fails.
final FutureProvider<FamilyMemberScores> familyMemberScoresProvider =
    FutureProvider.autoDispose<FamilyMemberScores>((ref) async {
      final family = ref.watch(familyControllerProvider).family;
      // Re-ask when the numbers behind the score move.
      ref.watch(
        familyLifeControllerProvider.select(
          (l) => (
            l.chores.where((c) => c.isCompleted).length,
            l.chores.length,
            l.trees.fold<int>(0, (a, t) => a + t.score),
          ),
        ),
      );
      if (family == null) {
        return const FamilyMemberScores(<String, MemberScore>{});
      }
      try {
        return FamilyMemberScores.tryParse(
          await ref.watch(familyLifeRemoteProvider).memberScores(family.id),
        );
      } on Object {
        return const FamilyMemberScores(<String, MemberScore>{});
      }
    });
