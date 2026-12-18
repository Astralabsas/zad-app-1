/// What the family section reads and writes: which tab is open, who the other
/// members are, whether the customer is the head, what the server lets them
/// read, the doses the head marked this session, and the head's save.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/pharmacy/data/family_pharmacy_repository.dart';
import 'package:zad/features/pharmacy/presentation/medicine_draft.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/domain/dose_slot.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';

/// Which member's tab is open; null is the customer's own.
class PharmacySelectedMember extends Notifier<String?> {
  @override
  String? build() => null;

  /// Opens [userId]'s tab (null: the customer's own).
  // ignore: use_setters_to_change_properties, a setter cannot take null.
  void select(String? userId) => state = userId;
}

/// The open tab.
final pharmacySelectedMemberProvider =
    NotifierProvider<PharmacySelectedMember, String?>(
      PharmacySelectedMember.new,
    );

/// The selection key for [member] in [pharmacySelectedMemberProvider].
String pharmacyMemberTabKey(FamilyMember member) {
  if (member.userId.isNotEmpty) return member.userId;
  if (member.id.isNotEmpty) return 'member:${member.id}';
  return 'person:${member.alias.trim().toLowerCase()}';
}

/// Whether [item] targets another relative tab via `familyMemberId` or
/// `forPerson` rather than staying in the customer's own list.
bool isRelativeMedicine(Medicine item, List<FamilyMember> others) {
  final famId = item.familyMemberId?.trim() ?? '';
  final person = item.forPerson?.trim() ?? '';
  if (famId.isEmpty && person.isEmpty) return false;
  return others.any((m) => medicineBelongsToMember(item, m));
}

/// Combines linked family members (excluding the signed-in user) with
/// synthetic [FamilyMember] tabs for non-account relatives referenced by
/// `familyMemberId` or `forPerson` on [items].
List<FamilyMember> collectPharmacyOtherMembers({
  required Family? family,
  required String? currentUserId,
  required Iterable<Medicine> items,
}) {
  final members = <FamilyMember>[];
  FamilyMember? me;
  if (family != null) {
    for (final m in family.members) {
      if (m.userId.isNotEmpty && m.userId == currentUserId) {
        me = m;
      } else if (m.userId != currentUserId) {
        members.add(m);
      }
    }
  }
  final meAlias = me?.alias.trim().toLowerCase() ?? '';
  for (final item in items) {
    final famId = item.familyMemberId?.trim() ?? '';
    final person = item.forPerson?.trim() ?? '';
    if (famId.isEmpty && person.isEmpty) continue;
    if (me != null) {
      if (famId.isNotEmpty && famId == me.id) continue;
      if (famId.isEmpty &&
          person.isNotEmpty &&
          meAlias.isNotEmpty &&
          person.toLowerCase() == meAlias) {
        continue;
      }
    }
    if (members.any((m) => medicineBelongsToMember(item, m))) continue;
    final personKey = person.toLowerCase();
    final existingIdx = members.indexWhere((m) {
      if (m.userId.isNotEmpty) return false;
      if (famId.isNotEmpty && m.id == famId) return true;
      return personKey.isNotEmpty && m.alias.trim().toLowerCase() == personKey;
    });
    if (existingIdx >= 0) {
      final prev = members[existingIdx];
      members[existingIdx] = FamilyMember(
        id: prev.id.isNotEmpty ? prev.id : famId,
        userId: prev.userId,
        role: prev.role,
        alias: prev.alias.isNotEmpty ? prev.alias : person,
      );
      continue;
    }
    members.add(
      FamilyMember(
        id: famId,
        userId: '',
        role: FamilyRole.member,
        alias: person,
      ),
    );
  }
  return members;
}

/// The other members of the customer's family plus non-account relatives.
final Provider<List<FamilyMember>> pharmacyOtherMembersProvider =
    Provider<List<FamilyMember>>((ref) {
      final view = ref.watch(familyControllerProvider);
      final remoteItems =
          ref.watch(familyPharmacyItemsProvider).value ?? const <Medicine>[];
      var ownItems = const <Medicine>[];
      try {
        ownItems = ref.watch(pharmacyControllerProvider).medicines;
      } on Object {
        // No store in a minimal provider test.
      }
      return collectPharmacyOtherMembers(
        family: view.family,
        currentUserId: view.userId,
        items: <Medicine>[...remoteItems, ...ownItems],
      );
    });

/// Whether the customer is the family head.
final Provider<bool> isFamilyHeadProvider = Provider<bool>(
  (ref) => ref.watch(familyControllerProvider).isAdmin,
);

/// Whether [item] belongs on [member]'s tab.
///
/// Matches explicit `familyMemberId`, then `forPerson` (used when an item sits
/// on the head's account because the member has no separate account or hasn't
/// granted sharing yet), and finally direct `userId` ownership.
bool medicineBelongsToMember(Medicine item, FamilyMember member) {
  final famId = item.familyMemberId?.trim() ?? '';
  if (famId.isNotEmpty) {
    return member.id.isNotEmpty && famId == member.id;
  }
  final person = item.forPerson?.trim() ?? '';
  if (person.isNotEmpty) {
    final alias = member.alias.trim();
    return alias.isNotEmpty && person.toLowerCase() == alias.toLowerCase();
  }
  return member.userId.isNotEmpty && item.userId == member.userId;
}

/// Every pharmacy row RLS lets this account read.
final FutureProvider<List<Medicine>> familyPharmacyItemsProvider =
    FutureProvider.autoDispose<List<Medicine>>((ref) async {
      ref.watch(pharmacySyncVersionProvider);
      try {
        final rows = await ref
            .watch(supabaseClientProvider)
            .from('zad_pharmacy_items')
            .select();
        return <Medicine>[
          for (final r in rows) Medicine.fromJson(Map<String, dynamic>.from(r)),
        ];
      } on Object {
        // No Supabase client (a unit test) or transient read failure.
        return const <Medicine>[];
      }
    });

/// A member's taken doses by medicine, as the instants they were recorded
/// (`coalesce(taken_at, scheduled_at)`, the server's own reading), from a
/// plain select on `zad_pharmacy_doses`. The family head's policy on it is
/// what lets this return anything; where the policy is not live, or the call
/// fails, it is empty and the screen keeps its fallback (a passed dose is not
/// called missed).
final FutureProviderFamily<Map<String, List<DateTime>>, String>
memberDoseRecordsProvider = FutureProvider.autoDispose
    .family<Map<String, List<DateTime>>, String>((ref, userId) async {
      ref.watch(pharmacySyncVersionProvider);
      try {
        final since = ref
            .read(nowProvider)()
            .toUtc()
            .subtract(const Duration(days: 2));
        final rows = await ref
            .watch(supabaseClientProvider)
            .from('zad_pharmacy_doses')
            .select('item_id, taken_at, scheduled_at, status')
            .eq('user_id', userId)
            .eq('status', 'taken')
            .gte('scheduled_at', since.toIso8601String());
        final records = <String, List<DateTime>>{};
        for (final r in rows) {
          final at = DateTime.tryParse(
            '${r['taken_at'] ?? r['scheduled_at'] ?? ''}',
          );
          final item = r['item_id'];
          if (at != null && item is String) {
            (records[item] ??= <DateTime>[]).add(at.toUtc());
          }
        }
        return records;
      } on Object {
        return const <String, List<DateTime>>{};
      }
    });

/// Doses the head marked in this session, as `itemId:scheduledAt`.
class FamilyTakenDoses extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  /// Remembers [slot] as taken.
  void mark(DoseSlot slot) => state = <String>{...state, keyOf(slot)};

  /// The key a slot is remembered under.
  static String keyOf(DoseSlot s) =>
      '${s.medicine.id}:${s.scheduledAt.toIso8601String()}';
}

/// What the head marked taken this session.
final familyTakenDosesProvider =
    NotifierProvider<FamilyTakenDoses, Set<String>>(FamilyTakenDoses.new);

/// The head saves a member's medicine; answers a failure reason or null.
Future<String?> saveMemberMedicine(
  WidgetRef ref, {
  required String target,
  required MedicineDraft draft,
  Medicine? item,
}) async {
  final result = await ref
      .read(familyPharmacyRepositoryProvider)
      .save(
        target: target,
        item: item?.id,
        name: draft.name,
        dosage: draft.dosage,
        unit: draft.unit,
        dailyDoseCount: draft.dailyDoseCount,
        doseTimes: draft.doseTimes,
        unitsPerDose: draft.unitsPerDose,
        remainingQuantity: draft.quantity,
        expiryDate: draft.expiry,
      );
  if (result.ok) {
    ref
      ..invalidate(familyPharmacyItemsProvider)
      ..invalidate(memberDoseRecordsProvider(target));
  }
  return result.ok ? null : result.reason ?? 'rejected';
}
