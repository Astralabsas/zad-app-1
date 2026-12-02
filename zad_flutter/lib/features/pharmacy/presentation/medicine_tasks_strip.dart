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
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l.medTaskStripTitle, style: ZadType.titleSmall),
          const SizedBox(height: ZadSpacing.sm),
          if (mine.isEmpty)
            Text(
              l.medTaskStripEmpty,
              style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
            )
          else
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
        ],
      ),
    );
  }
}
