/// A member's rows in the family section: a dose (the head can mark it
/// «خدها») and a medicine card (the head can edit it).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/data/family_pharmacy_repository.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_dose_rows.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_family_state.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_form_openers.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_logic.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_medicine_card.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_strips.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';
import 'package:zad/shared/pharmacy/domain/dose_slot.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/pharmacy/presentation/medicine_unit_label.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// One of a member's doses today.
class MemberDoseRow extends ConsumerWidget {
  /// Creates the row.
  const new({
    required this.slot,
    required this.member,
    required this.head,
    required this.taken,
    required this.now,
    required this.knowsPast,
    super.key,
  });

  /// The dose.
  final DoseSlot slot;

  /// Whose it is.
  final FamilyMember member;

  /// The customer is the head.
  final bool head;

  /// The head marked it taken this session.
  final bool taken;

  /// The present moment.
  final DateTime now;

  /// The member's dose records are readable, so a passed dose is known to
  /// be missed rather than just passed.
  final bool knowsPast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final upcoming = slot.scheduledAt.isAfter(now.toUtc());
    final canTake =
        head &&
        !taken &&
        slot.scheduledAt.isBefore(now.toUtc().add(const Duration(hours: 1)));
    final state = slot.stateAt(now);
    final (accent, status) = taken
        ? (ZadColors.green600, l.phDoseTaken)
        : upcoming
        ? (ZadColors.inkMuted, l.phDoseUpcoming)
        : !knowsPast
        ? (ZadColors.inkMuted, l.phDosePassed)
        : state == DoseState.due
        ? (ZadColors.mustardOchre, l.phDoseDue)
        : (ZadColors.terracottaRust, l.phDoseMissed);
    return DoseTile(
      slot: slot,
      accent: accent,
      status: status,
      trailing: <Widget>[
        if (taken)
          const Icon(ZadIcons.synced, color: Colors.white)
        else if (canTake)
          FilledButton(
            onPressed: () => unawaited(_take(context, ref)),
            // The theme's buttons are full width; in a row that is infinite.
            style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
            child: Text(l.phTakeFor),
          ),
      ],
    );
  }

  Future<void> _take(BuildContext context, WidgetRef ref) async {
    if (member.userId.isEmpty) {
      await ref.read(pharmacyControllerProvider.notifier).take(slot);
      ref.read(familyTakenDosesProvider.notifier).mark(slot);
      if (slot.medicine.userId.isNotEmpty) {
        ref
          ..invalidate(familyPharmacyItemsProvider)
          ..invalidate(memberDoseRecordsProvider(slot.medicine.userId));
      } else {
        ref.invalidate(familyPharmacyItemsProvider);
      }
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l10n;
    final target = slot.medicine.userId.isNotEmpty
        ? slot.medicine.userId
        : member.userId;
    final result = await ref
        .read(familyPharmacyRepositoryProvider)
        .logDose(
          target: target,
          item: slot.medicine.id,
          scheduledAt: slot.scheduledAt,
          takenAt: ref.read(nowProvider)(),
        );
    if (result.ok) {
      ref.read(familyTakenDosesProvider.notifier).mark(slot);
      ref
        ..invalidate(familyPharmacyItemsProvider)
        ..invalidate(memberDoseRecordsProvider(target));
    } else {
      messenger?.showSnackBar(
        SnackBar(content: Text(familyPharmacyMessage(l, result.reason))),
      );
    }
  }
}

/// One of a member's medicines.
class MemberMedicineCard extends ConsumerWidget {
  /// Creates the card.
  const new({
    required this.medicine,
    required this.member,
    required this.head,
    required this.slots,
    required this.now,
    required this.zone,
    required this.knowsPast,
    super.key,
  });

  /// The medicine.
  final Medicine medicine;

  /// Whose it is.
  final FamilyMember member;

  /// The customer is the head.
  final bool head;

  /// Today's slots of this medicine.
  final List<DoseSlot> slots;

  /// The present moment.
  final DateTime now;

  /// The account's zone.
  final String zone;

  /// Whether a passed dose is known to be missed.
  final bool knowsPast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final note = sanitizeDosageNote(medicine.dosage);
    // Kotlin's `isLowStock`: out, or five days or less of supply.
    final low =
        (medicine.remainingQuantity ?? 1) <= 0 ||
        (medicine.daysOfSupplyLeft ?? 99) <= 5;
    final color = low ? ZadColors.terracottaRust : ZadColors.green600;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      medicine.name,
                      style: ZadType.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (note != null)
                      Text(
                        note,
                        style: ZadType.labelSmall.copyWith(
                          color: ZadColors.inkMuted,
                        ),
                      ),
                  ],
                ),
              ),
              MedicineBadge(
                text:
                    '${medicine.remainingQuantity ?? 0} '
                            '${medicineUnitLabel(context.l10n, medicine.unit)}'
                        .trim(),
                color: color,
              ),
              if (head)
                IconButton(
                  tooltip: l.phEdit,
                  style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
                  onPressed: () => unawaited(
                    showMedicineFormSheet(
                      context,
                      own: false,
                      initial: medicine,
                      title: l.phEditTitle(medicine.name),
                      onSave: (d) async {
                        if (member.userId.isEmpty) {
                          final repo = ref.read(pharmacyRepositoryProvider);
                          await repo.update(
                            medicine.copyWith(
                              name: d.name.trim(),
                              dosage: d.dosage?.trim(),
                              unit: d.unit,
                              dailyDoseCount: d.dailyDoseCount,
                              doseTimesRaw: d.doseTimes,
                              unitsPerDose: d.unitsPerDose,
                              expiryDate: d.expiry,
                            ),
                          );
                          await repo.confirmQuantity(medicine.id, d.quantity);
                          await ref
                              .read(pharmacyControllerProvider.notifier)
                              .refresh();
                          ref.invalidate(familyPharmacyItemsProvider);
                          return null;
                        }
                        return await saveMemberMedicine(
                          ref,
                          target: medicine.userId.isNotEmpty
                              ? medicine.userId
                              : member.userId,
                          item: medicine,
                          draft: d,
                        );
                      },
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                ),
            ],
          ),
          if (slots.isNotEmpty) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            TodayPillStrip(
              slots: slots,
              now: now,
              zone: zone,
              knowsPast: knowsPast,
            ),
          ],
          const SizedBox(height: ZadSpacing.md),
          StockStrip(remaining: medicine.remainingQuantity ?? 0),
        ],
      ),
    );
  }
}
