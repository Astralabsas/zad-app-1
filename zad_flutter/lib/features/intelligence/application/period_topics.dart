/// The other topics of «تقرير عن مدة» (item 54): the doses recorded over the
/// period, and what the family members who share their spending spent. Reads
/// only what the server already lets this account see.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_shares_remote.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';

/// One medicine over the period.
typedef MedicineDoses = ({String name, int taken, bool out});

/// Recorded doses per medicine over the last `days` days.
final FutureProviderFamily<List<MedicineDoses>, int> periodDosesProvider =
    FutureProvider.autoDispose.family<List<MedicineDoses>, int>((
      ref,
      days,
    ) async {
      final medicines = ref.watch(pharmacyControllerProvider).medicines;
      if (medicines.isEmpty) return const <MedicineDoses>[];
      final repository = ref.watch(pharmacyRepositoryProvider);
      final since = ref
          .watch(nowProvider)()
          .toUtc()
          .subtract(Duration(days: days));
      return <MedicineDoses>[
        for (final m in medicines)
          (
            name: m.name,
            taken: await repository.dosesRecorded(m.id, since),
            out: m.isOutOfStock,
          ),
      ];
    }, retry: (_, _) => null);

/// A family member who shares their spending with this account.
typedef SharedSpending = ({
  String name,
  double spent,
  List<({String category, double amount})> top,
});

/// Their last thirty days, as `zad_family_member_view` gives them. A member
/// who did not agree is not in the list.
final FutureProvider<List<SharedSpending>> familySpendingProvider =
    FutureProvider.autoDispose<List<SharedSpending>>((ref) async {
      final view = ref.watch(familyControllerProvider);
      final remote = ref.watch(familySharesRemoteProvider);
      final out = <SharedSpending>[];
      for (final member in view.family?.members ?? const <FamilyMember>[]) {
        if (member.userId.isEmpty || member.userId == view.userId) continue;
        final seen = await remote.memberView(member.userId);
        final spent = seen.spent30d;
        if (spent == null) continue;
        out.add((name: member.alias, spent: spent, top: seen.topCategories));
      }
      return out;
    }, retry: (_, _) => null);

/// One member's tasks set over the period.
typedef MemberTasks = ({String name, int done, int total});

/// Tasks created in the last `days` days, counted per assignee. Pure: the
/// server already decides who sees which chore.
List<MemberTasks> tasksByMember(
  List<Chore> chores,
  List<FamilyMember> members, {
  required DateTime now,
  required int days,
}) {
  final since = now.toUtc().subtract(Duration(days: days));
  final counts = <String, ({int done, int total})>{};
  for (final c in chores) {
    final at = c.createdAt;
    if (at == null || at.toUtc().isBefore(since)) continue;
    final old = counts[c.assignedTo] ?? (done: 0, total: 0);
    counts[c.assignedTo] = (
      done: old.done + (c.isCompleted ? 1 : 0),
      total: old.total + 1,
    );
  }
  String nameOf(String id) {
    for (final m in members) {
      if (m.id == id && m.alias.isNotEmpty) return m.alias;
    }
    return '';
  }

  return <MemberTasks>[
    for (final e in counts.entries)
      (name: nameOf(e.key), done: e.value.done, total: e.value.total),
  ]..sort((a, b) => b.total.compareTo(a.total));
}

/// Tasks over the last `days` days for the family on screen.
final FutureProviderFamily<List<MemberTasks>, int> periodTasksProvider =
    FutureProvider.autoDispose.family<List<MemberTasks>, int>((
      ref,
      days,
    ) async {
      final life = ref.watch(familyLifeControllerProvider);
      final members =
          ref.watch(familyControllerProvider).family?.members ??
          const <FamilyMember>[];
      return tasksByMember(
        life.chores,
        members,
        now: ref.watch(nowProvider)(),
        days: days,
      );
    }, retry: (_, _) => null);

/// What the consenting members spent on, summed by category (thirty days).
List<({String category, double amount})> familyCategories(
  List<SharedSpending> shared,
) {
  final sums = <String, double>{};
  for (final m in shared) {
    for (final t in m.top) {
      sums[t.category] = (sums[t.category] ?? 0) + t.amount;
    }
  }
  return <({String category, double amount})>[
    for (final e in sums.entries) (category: e.key, amount: e.value),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
}
