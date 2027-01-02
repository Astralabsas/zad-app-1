/// The pharmacy world (owner, 15/11): purple, a painted blister pack whose
/// pills pop when a dose is taken, the next dose as the state line, a card per
/// medicine with its pill strips, and the family as one tab per member.
///
/// The header, scene frame, back button and the «متصلة بـ» strip are the
/// shared [ZadWorldScaffold]; this file is only what the pharmacy varies —
/// its colour, its scene, the companion's pose and the body.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_scroll_away.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/medicine_tasks_strip.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_family.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_family_state.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_form_openers.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_logic.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_own_section.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_quick_actions.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_scene.dart';
import 'package:zad/features/pharmacy/presentation/relative_care_strip.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart' as pc;
import 'package:zad/shared/pharmacy/domain/dose_slot.dart';
import 'package:zad/shared/sync/dead_letters_banner.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/presentation/page_actions.dart';
import 'package:zad/shared/worlds/presentation/world_status_cards.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

export 'package:zad/features/pharmacy/presentation/pharmacy_form_openers.dart'
    show showAddMedicineSheet;
export 'package:zad/features/pharmacy/presentation/pharmacy_logic.dart';

/// The pharmacy.
class PharmacyView extends ConsumerStatefulWidget {
  /// Creates the view.
  const new({super.key});

  @override
  ConsumerState<PharmacyView> createState() => _PharmacyViewState();
}

class _PharmacyViewState extends ConsumerState<PharmacyView>
    with SingleTickerProviderStateMixin {
  /// The pill that just left the pack: 0..1, resting at 1.
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  int _taken(pc.PharmacyView v) => v.today.where((s) => s.isTaken).length;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final view = ref.watch(pc.pharmacyControllerProvider);
    final now = ref.read(nowProvider)();
    final zone = ref.watch(accountTimeZoneProvider);
    final others = ref.watch(pharmacyOtherMembersProvider);
    final openId = ref.watch(pharmacySelectedMemberProvider);
    final member = others
        .where((m) => pharmacyMemberTabKey(m) == openId)
        .firstOrNull;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    ref.listen(pc.pharmacyControllerProvider.select(_taken), (before, after) {
      // A dose taken pops the next pill (a still screen just shows it gone).
      if (!still && before != null && after > before) _pop.forward(from: 0);
    });

    final ownToday = <DoseSlot>[
      for (final s in view.today)
        if (!isRelativeMedicine(s.medicine, others)) s,
    ];
    final next = nextDoseLine(l, ownToday, now, zone);
    final name = member == null
        ? ''
        : (member.alias.isEmpty ? l.phTabMember : member.alias);
    final controller = ref.read(pc.pharmacyControllerProvider.notifier);
    final activeCount = view.medicines
        .where((m) => !isRelativeMedicine(m, others) && !m.isFinishedCourse)
        .length;

    return ZadScrollAwayScope(
      resetWhenChanged: openId,
      child: ZadWorldScaffold(
        world: ZadWorld.ph,
        showBack: false,
        eyebrow: member != null
            ? l.phFamilyEyebrow
            : activeCount == 0
            ? null
            : l.phEyebrowCount(activeCount),
        title: l.worldLabelPh,
        // An empty list that did not load is not «no doses today».
        stateLine: member != null
            ? l.phMemberState(name)
            : view.isEmpty && (view.isRefreshing || view.error != null)
            ? null
            : next.line,
        scene: (loop) => PharmacyWorldScene(
          loop,
          popped: _taken(view).clamp(0, kPharmacyPackCells),
          pop: _pop,
        ),
        zado: ZadWorldZado(
          state: member == null && next.state == DayDoseState.done
              ? CompanionState.happy
              : CompanionState.idle,
        ),
        onRefresh: () async {
          if (member != null) {
            ref.invalidate(familyPharmacyItemsProvider);
            if (member.userId.isNotEmpty) {
              ref.invalidate(memberDoseRecordsProvider(member.userId));
            }
            await ref.read(familyPharmacyItemsProvider.future);
          } else {
            refreshWorldViews(ref);
            await controller.refresh();
          }
        },
        // A member's tab only reads: the camera and the add are the
        // customer's own medicines.
        bottomBar: member != null
            ? null
            : ZadPageActions(
                photo: (
                  label: l.phPhoto,
                  hint: null,
                  onTap: () =>
                      unawaited(ZadScreens.photographMedicine(context)),
                ),
                add: (
                  label: l.phAdd,
                  hint: null,
                  onTap: () => unawaited(showAddMedicineSheet(context)),
                ),
              ),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
            sliver: SliverList.list(
              children: <Widget>[
                const DeadLettersBanner(kinds: DeadLetterKinds.pharmacy),
                if (others.isNotEmpty) ...<Widget>[
                  const FamilyTabs(),
                  const SizedBox(height: ZadSpacing.lg),
                ],
                if (member != null)
                  FamilyMemberSection(member: member)
                else ...<Widget>[
                  // The tools and what needs an action come before the medicine
                  // list: under a long one they were never reached.
                  const PharmacyQuickActions(),
                  const PharmacyOwnSection(
                    beforeMedicines: <Widget>[
                      MedicineTasksStrip(),
                      RelativeCareStrip(),
                    ],
                  ),
                  const SizedBox(height: ZadSpacing.md),
                  const PharmacyStatusCard(),
                ],
                // Play's health policy: not a medical device, ask a doctor.
                const SizedBox(height: ZadSpacing.md),
                Text(
                  l.pharmacyNotMedical,
                  textAlign: TextAlign.center,
                  style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
