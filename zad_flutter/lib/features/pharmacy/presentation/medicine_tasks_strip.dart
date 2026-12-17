/// The refill tasks the server opened for the viewer, at the top of the
/// pharmacy screen: the same card the family chat shows, so the answer given
/// in either place is the one answer. Hidden outside a family; inside one with
/// nothing to buy it says so.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/medicine_tasks_controller.dart';
import 'package:zad/shared/family/presentation/medicine_task_panel.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/world_view.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The strip.
class MedicineTasksStrip extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final family = ref.watch(familyControllerProvider);
    final group = family.family;
    if (group == null) return const SizedBox.shrink();
    final me = group.me(family.userId);
    if (me == null) return const SizedBox.shrink();
    final view = ref.watch(medicineTasksControllerProvider);
    final mine = view.tasks.where((t) => t.assignedTo == me.id).toList();
    final mineIds = <String>{for (final t in mine) ?t.medicine?.itemId};
    final medicines = ref.watch(
      pharmacyControllerProvider.select((v) => v.medicines),
    );
    final lowMeds = <Medicine>[
      for (final m in medicines)
        if (m.needsRestock && !mineIds.contains(m.id)) m,
    ];
    final coveredIds = <String>{...mineIds, for (final m in lowMeds) m.id};
    final serverItems =
        ref.watch(pharmacyViewProvider).value?.items ?? const <WorldViewRow>[];
    final serverLow = <WorldViewRow>[
      for (final item in serverItems)
        if (!coveredIds.contains(item.id) &&
            (item.level != WorldLevel.ok ||
                (item.daysLeft != null && item.daysLeft! <= 5)))
          item,
    ];
    final hasAny =
        mine.isNotEmpty || lowMeds.isNotEmpty || serverLow.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l.medTaskStripTitle, style: ZadType.titleSmall),
          const SizedBox(height: ZadSpacing.sm),
          if (!hasAny)
            Text(
              l.medTaskStripEmpty,
              style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
            )
          else ...<Widget>[
            for (final t in mine)
              Padding(
                padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
                child: ZadWorldCard(
                  child: t.medicine == null
                      ? const SizedBox.shrink()
                      : MedicineTaskPanel(
                          chore: t,
                          meId: me.id,
                          members: group.members,
                        ),
                ),
              ),
            for (final m in lowMeds)
              _LowMedicineRow(
                name: m.name,
                trailing: m.isOutOfStock
                    ? l.wsOutOfStock
                    : m.daysOfSupplyLeft != null
                    ? l.wsDaysLeft(m.daysOfSupplyLeft!)
                    : l.wsLowStock,
                urgent: m.isOutOfStock || (m.daysOfSupplyLeft ?? 99) <= 1,
              ),
            for (final row in serverLow)
              _LowMedicineRow(
                name: row.name,
                trailing: row.level == WorldLevel.out
                    ? l.wsOutOfStock
                    : row.daysLeft != null
                    ? l.wsDaysLeft(row.daysLeft!.floor())
                    : l.wsLowStock,
                urgent:
                    row.level == WorldLevel.out || (row.daysLeft ?? 99) <= 1,
              ),
          ],
        ],
      ),
    );
  }
}

class _LowMedicineRow extends StatelessWidget {
  const new({
    required this.name,
    required this.trailing,
    required this.urgent,
  });

  final String name;
  final String trailing;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final tone = urgent ? ZadColors.terracottaRust : ZadColors.mustardOchre;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
      child: ZadWorldCard(
        child: Row(
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(shape: BoxShape.circle, color: tone),
            ),
            const SizedBox(width: ZadSpacing.sm),
            Expanded(
              child: Text(
                name,
                style: ZadType.titleSmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: ZadSpacing.sm),
            Text(trailing, style: ZadType.labelMedium.copyWith(color: tone)),
          ],
        ),
      ),
    );
  }
}
