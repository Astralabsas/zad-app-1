/// Kotlin's other family tabs: المهام, الأعضاء (with each member's sheet and a
/// parent's spending limits), البقالة, الأبناء and الأهداف.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/components/zad_hero_dialog.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/components/zad_shop_motion.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/features/family/presentation/chore_load_card.dart';
import 'package:zad/features/family/presentation/chore_planning.dart';
import 'package:zad/features/family/presentation/family_art.dart';
import 'package:zad/features/family/presentation/family_dialogs.dart';
import 'package:zad/features/family/presentation/family_follow.dart';
import 'package:zad/features/family/presentation/family_roster_widgets.dart';
import 'package:zad/features/family/presentation/house_money_card.dart';
import 'package:zad/features/family/presentation/member_profile_page.dart';
import 'package:zad/features/family/presentation/morning_digest_card.dart';
import 'package:zad/features/family/presentation/notification_sharing.dart';
import 'package:zad/features/family/presentation/parent_report_section.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/chore_load.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/roster_avatar.dart';
import 'package:zad/shared/worlds/presentation/world_status_cards.dart';

const EdgeInsets _listPadding = EdgeInsets.fromLTRB(
  ZadSpacing.gutter,
  ZadSpacing.lg,
  ZadSpacing.gutter,
  ZadSpacing.lg,
);

Widget _heading(ZadIconArt art, String title, {Widget? trailing}) => Row(
  children: <Widget>[
    ZadPop(child: ZadArt.icon(art, size: 32)),
    const SizedBox(width: ZadSpacing.sm),
    Expanded(child: Text(title, style: ZadType.titleLarge)),
    ?trailing,
  ],
);

Widget _subtitle(String text) => Padding(
  padding: const EdgeInsets.only(top: ZadSpacing.xs, bottom: ZadSpacing.md),
  child: Text(
    text,
    style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
  ),
);

// ── Tasks ──────────────────────────────────────────────────────────────────

/// المهام العائلية, grouped by member, with Kotlin's three filters.
class FamilyTasksTab extends ConsumerStatefulWidget {
  /// Creates the tab.
  const new({
    required this.family,
    required this.isAdmin,
    required this.showFinancials,
    super.key,
  });

  /// The family.
  final Family family;

  /// Whether the customer runs it.
  final bool isAdmin;

  /// False in kids mode: no rewards shown or set.
  final bool showFinancials;

  @override
  ConsumerState<FamilyTasksTab> createState() => _FamilyTasksTabState();
}

class _FamilyTasksTabState extends ConsumerState<FamilyTasksTab> {
  String _filter = 'all';

  String? get _myUserId => ref.read(familyControllerProvider).userId;

  bool _keep(Chore c) => switch (_filter) {
    'pending' => !c.isCompleted,
    'done' => c.isCompleted,
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(familyLifeControllerProvider);
    final controller = ref.read(familyLifeControllerProvider.notifier);
    final currency = familyCurrency(ref);
    final chores = view.chores;
    final roster = ref.watch(familyRosterProvider).value;
    final byMember = <FamilyMember, List<Chore>>{
      for (final m in widget.family.members)
        m: chores.where((c) => c.assignedTo == m.id).toList(),
    };
    final anyVisible = byMember.values.any((list) => list.any(_keep));

    return SliverPadding(
      padding: _listPadding,
      sliver: SliverList.list(
        children: <Widget>[
          _heading(
            ZadIconArt.tasks,
            context.l10n.ftbChoresTitle,
            trailing: widget.isAdmin && widget.showFinancials
                ? FilledButton.tonalIcon(
                    // The theme's buttons are full width; in a row that is
                    // an unbounded width.
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: () => unawaited(
                      showAddChoreDialog(context, ref, widget.family.members),
                    ),
                    icon: const Icon(ZadIcons.add, size: 18),
                    label: Text(context.l10n.commonAdd),
                  )
                : null,
          ),
          _subtitle(
            context.l10n.ftbChoresDone(
              chores.where((c) => c.isCompleted).length,
              chores.length,
            ),
          ),
          const MorningDigestCard(),
          const SizedBox(height: ZadSpacing.sm),
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              for (final (key, label) in <(String, String)>[
                ('all', context.l10n.txFilterAll),
                ('pending', context.l10n.ftbFilterPending),
                ('done', context.l10n.ftbFilterDone),
              ])
                FilterChip(
                  label: Text(label),
                  selected: _filter == key,
                  onSelected: (_) => setState(() => _filter = key),
                ),
            ],
          ),
          const SizedBox(height: ZadSpacing.lg),
          if (view.isLoading && chores.isEmpty)
            const FamilyLoading(art: ZadIconArt.tasks)
          else if (!anyVisible)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xxl),
              child: ZadEmptyState(
                art: ZadArt.icon(ZadIconArt.tasks, size: 64),
                icon: ZadIcons.chore,
                title: context.l10n.ftbNoChores,
                message: context.l10n.ftbNoChoresBody,
              ),
            ),
          for (final MapEntry(key: member, value: list) in byMember.entries)
            if (list.any(_keep)) ...<Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
                child: Row(
                  children: <Widget>[
                    RosterAvatar(
                      member: familyFace(member, roster?.byId(member.id)),
                      size: 32,
                    ),
                    const SizedBox(width: ZadSpacing.sm),
                    Text(member.alias, style: ZadType.titleSmall),
                    const SizedBox(width: ZadSpacing.sm),
                    Text(
                      '(${list.where((c) => c.isCompleted).length}/'
                      '${list.length})',
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              for (final (i, chore) in list.where(_keep).indexed)
                ZadSlideIn(
                  key: ValueKey<String>('chore-${chore.id}'),
                  index: i,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: ZadCard(
                      color: chore.isCompleted
                          ? ZadWorldColors.family.withValues(alpha: 0.08)
                          : ZadColors.surface,
                      padding: const EdgeInsets.all(14),
                      onTap: () => unawaited(controller.toggleChore(chore)),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            chore.isCompleted
                                ? ZadIcons.selected
                                : ZadIcons.open,
                            size: 24,
                            color: chore.isCompleted
                                ? ZadWorldColors.family
                                : ZadColors.outline,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  chore.title,
                                  style: ZadType.bodyLarge.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: chore.isCompleted
                                        ? ZadColors.inkMuted
                                        : ZadColors.ink,
                                    decoration: chore.isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                                Row(
                                  children: <Widget>[
                                    if (widget.showFinancials &&
                                        chore.rewardAmount > 0)
                                      Container(
                                        margin:
                                            const EdgeInsetsDirectional.only(
                                              end: ZadSpacing.sm,
                                              top: 2,
                                            ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              (chore.isCompleted
                                                      ? ZadWorldColors.family
                                                      : ZadColors.mustardOchre)
                                                  .withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          familyMoney(
                                            chore.rewardAmount,
                                            currency,
                                          ),
                                          style: ZadType.labelSmall.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: chore.isCompleted
                                                ? ZadWorldColors.family
                                                : ZadColors.mustardOchre,
                                          ),
                                        ),
                                      ),
                                    if (chore.dueDate case final due?)
                                      Text(
                                        due.length > 10
                                            ? due.substring(0, 10)
                                            : due,
                                        style: ZadType.labelSmall.copyWith(
                                          color: ZadColors.inkMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: ZadSpacing.sm),
            ],
          const SizedBox(height: ZadSpacing.lg),
          // 9.3: who carried the house. A child loads only their own chores,
          // so for them the others would wrongly read zero.
          if (widget.showFinancials)
            ChoreLoadCard(
              rows: choreLoad(
                widget.family.members,
                chores,
                ref.read(nowProvider)(),
              ),
            ),
          // M5.2: each member's time and taste (an admin: anyone's), and the
          // admin's distribution.
          Wrap(
            spacing: ZadSpacing.sm,
            runSpacing: ZadSpacing.sm,
            children: <Widget>[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => unawaited(
                  showChorePreferenceDialog(
                    context,
                    ref,
                    widget.isAdmin
                        ? widget.family.members
                        : <FamilyMember>[
                            for (final m in widget.family.members)
                              if (m.userId == _myUserId) m,
                          ],
                  ),
                ),
                icon: const Icon(ZadIcons.duration, size: 18),
                label: Text(context.l10n.chorePrefsButton),
              ),
              if (widget.isAdmin)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: chores.any((c) => !c.isCompleted)
                      ? () => unawaited(showChorePlanSheet(context, ref))
                      : null,
                  icon: const Icon(ZadIcons.chore, size: 18),
                  label: Text(context.l10n.choreDistributeButton),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Members ────────────────────────────────────────────────────────────────

/// أفراد العائلة: a card each (tap for the member's sheet), then leave — or
/// delete, when the customer is the last one in it.
class FamilyMembersTab extends ConsumerWidget {
  /// Creates the tab.
  const new({
    required this.family,
    required this.view,
    required this.showFinancials,
    super.key,
  });

  /// The family.
  final Family family;

  /// The membership view.
  final FamilyView view;

  /// False in kids mode.
  final bool showFinancials;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final life = ref.watch(familyLifeControllerProvider);
    final currency = familyCurrency(ref);
    final sole = family.members.length <= 1;
    final canLeave =
        family.me(view.userId)?.role != FamilyRole.child &&
        !ref.watch(isChildRoleProvider) &&
        !ref.watch(kidsModeActiveProvider);
    // The server's roster orders the list and says who is online and what
    // needs a look; null (not deployed, refused) keeps the list as it was.
    final roster = ref.watch(familyRosterProvider).value;
    final now = ref.read(nowProvider)();
    final ordered = <FamilyMember>[
      if (roster != null)
        for (final r in roster.members)
          ?family.members.where((m) => m.id == r.id).firstOrNull,
      for (final m in family.members)
        if (roster?.byId(m.id) == null) m,
    ];
    return SliverPadding(
      padding: _listPadding,
      sliver: SliverList.list(
        children: <Widget>[
          _heading(ZadIconArt.family, context.l10n.wsFamilyMembers),
          _subtitle(context.l10n.ftbMembersHint),
          const FamilyStatusCard(),
          const FamilyFollowRequestsCard(),
          const NotificationSharingCard(),
          if (showFinancials && !sole)
            HouseMoneyCard(family: family, userId: view.userId),
          if (view.isAdmin && !sole)
            Padding(
              padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
              child: OutlinedButton.icon(
                onPressed: () => unawaited(showFamilyReport(context, currency)),
                icon: const Icon(Icons.summarize_outlined, size: 18),
                label: Text(context.l10n.ffReportTitle),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              ),
            ),
          for (final (i, m) in ordered.indexed)
            ZadSlideIn(
              key: ValueKey<String>('member-${m.id}'),
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: ZadSpacing.md),
                child: _MemberCard(
                  member: m,
                  roster: roster?.byId(m.id),
                  now: now,
                  chores: life.chores
                      .where((c) => c.assignedTo == m.id)
                      .toList(),
                  treeScore: life
                      .treesOf(m.userId)
                      .fold<int>(0, (a, t) => a + t.score),
                  currency: currency,
                  showFinancials: showFinancials,
                  onTap: () => unawaited(
                    showMemberProfile(
                      context,
                      member: m,
                      view: view,
                      showFinancials: showFinancials,
                    ),
                  ),
                ),
              ),
            ),
          if (canLeave) ...<Widget>[
            const SizedBox(height: ZadSpacing.lg),
            const Divider(color: ZadColors.hairline),
            const SizedBox(height: ZadSpacing.lg),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: ZadColors.terracottaRust,
              ),
              onPressed: view.isBusy
                  ? null
                  : () => unawaited(_confirmLeave(context, ref, sole: sole)),
              icon: Icon(sole ? ZadIcons.delete : ZadIcons.leave, size: 18),
              label: Text(
                sole
                    ? context.l10n.ftbDeleteFamilyButton
                    : context.l10n.ftbLeaveFamilyButton,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmLeave(
    BuildContext context,
    WidgetRef ref, {
    required bool sole,
  }) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => ZadHeroDialog(
        art: ZadArt.icon(sole ? ZadIconArt.trash : ZadIconArt.house, size: 64),
        tint: ZadColors.terracottaRust,
        scrollable: true,
        title: Text(
          sole
              ? context.l10n.ftbDeleteFamilyTitle
              : context.l10n.ftbLeaveFamilyTitle,
        ),
        content: Text(
          sole
              ? context.l10n.ftbDeleteFamilyBody
              : context.l10n.ftbLeaveFamilyBody,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(context.l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ZadColors.terracottaRust,
            ),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(
              sole
                  ? context.l10n.ftbDeleteConfirm
                  : context.l10n.ftbLeaveConfirm,
            ),
          ),
        ],
      ),
    );
    // The last member leaving is the delete: the server removes an emptied
    // family (20260921130000).
    if (sure ?? false) {
      await ref.read(familyControllerProvider.notifier).leave();
    }
  }
}

class _MemberCard extends StatelessWidget {
  const new({
    required this.member,
    required this.chores,
    required this.treeScore,
    required this.currency,
    required this.showFinancials,
    required this.onTap,
    required this.now,
    this.roster,
  });

  final FamilyMember member;

  /// The server's roster entry, when it answered.
  final RosterMember? roster;
  final DateTime now;
  final List<Chore> chores;
  final int treeScore;
  final String currency;
  final bool showFinancials;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = chores.where((c) => c.isCompleted).length;
    final goal = member.savingsGoal;
    final progress = goal > 0
        ? (member.balance / goal).clamp(0, 1).toDouble()
        : 0.0;
    return ZadCard(
      radius: ZadRadii.cardLarge,
      onTap: onTap,
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              RosterAvatar(
                member: familyFace(member, roster),
                online: switch (roster) {
                  final r? => rosterIsOnline(r, now),
                  null => null,
                },
              ),
              const SizedBox(width: ZadSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            member.alias,
                            style: ZadType.titleMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if ((roster != null
                                ? FamilyRole.fromWire(roster!.role)
                                : member.role) !=
                            FamilyRole.member) ...<Widget>[
                          const SizedBox(width: ZadSpacing.sm),
                          _RoleBadge(
                            role: roster != null
                                ? FamilyRole.fromWire(roster!.role)
                                : member.role,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: ZadSpacing.xs),
                    if (roster case final r?) ...<Widget>[
                      RosterInfo(
                        member: r,
                        now: now,
                        openChores: chores.length - done,
                      ),
                      const SizedBox(height: ZadSpacing.xs),
                    ],
                    Wrap(
                      spacing: ZadSpacing.sm,
                      runSpacing: ZadSpacing.xs,
                      children: <Widget>[
                        if (showFinancials)
                          _StatPill(
                            art: ZadIconArt.coin,
                            text: familyMoney(member.balance, currency),
                          ),
                        _StatPill(
                          art: ZadIconArt.check,
                          text: context.l10n.famDoneTasks(done),
                        ),
                        _StatPill(
                          art: ZadIconArt.tree,
                          text: context.l10n.famTreeScore(treeScore),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(ZadIcons.forward, color: ZadColors.inkMuted),
            ],
          ),
          if (showFinancials && goal > 0) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            Row(
              children: <Widget>[
                Text(
                  context.l10n.famSavingsGoalTitle,
                  style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
                ),
                const SizedBox(width: ZadSpacing.sm),
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: progress),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: v,
                        minHeight: 6,
                        color: ZadWorldColors.family,
                        backgroundColor: ZadColors.ink.withValues(alpha: 0.1),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: ZadSpacing.sm),
                Text(
                  '${(progress * 100).round()}%',
                  style: ZadType.labelSmall.copyWith(
                    color: ZadWorldColors.family,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const new({required this.role});

  final FamilyRole role;

  @override
  Widget build(BuildContext context) {
    final admin = role == FamilyRole.admin;
    final color = admin ? ZadWorldColors.family : ZadColors.mustardOchre;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: 0.15),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ZadArt.icon(admin ? ZadIconArt.crown : ZadIconArt.sprout, size: 16),
          const SizedBox(width: ZadSpacing.xs),
          Text(
            admin ? context.l10n.wsRoleAdmin : context.l10n.wsRoleChild,
            style: ZadType.labelSmall.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const new({required this.art, required this.text});

  final ZadIconArt art;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: ZadColors.ink.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ZadArt.icon(art, size: 16),
        const SizedBox(width: ZadSpacing.xs),
        Text(
          text,
          style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
        ),
      ],
    ),
  );
}

/// Kotlin's `SpendLimitBar`: spent against a cap, amber from 80% and red at
/// 100%; "بدون حد" when there is none.
class SpendLimitBar extends StatelessWidget {
  /// Creates the bar.
  const new({
    required this.label,
    required this.spent,
    required this.limit,
    required this.currency,
    super.key,
  });

  /// Which cap.
  final String label;

  /// What was spent.
  final double spent;

  /// The cap, or null.
  final double? limit;

  /// The currency.
  final String currency;

  @override
  Widget build(BuildContext context) {
    final cap = limit;
    final muted = ZadType.labelSmall.copyWith(color: ZadColors.inkMuted);
    if (cap == null || cap <= 0) {
      return Row(
        children: <Widget>[
          Expanded(child: Text(label, style: muted)),
          Text(context.l10n.famNoLimit, style: muted),
        ],
      );
    }
    final ratio = spent / cap;
    final color = ratio >= 1
        ? ZadColors.terracottaRust
        : ratio >= 0.8
        ? ZadColors.mustardOchre
        : ZadWorldColors.family;
    return Row(
      children: <Widget>[
        Text(label, style: muted),
        const SizedBox(width: ZadSpacing.sm),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: ratio.clamp(0, 1).toDouble(),
              minHeight: 6,
              color: color,
              backgroundColor: ZadColors.ink.withValues(alpha: 0.1),
            ),
          ),
        ),
        const SizedBox(width: ZadSpacing.sm),
        Text(
          '${familyMoney(spent, '')} / ${familyMoney(cap, currency)}',
          style: ZadType.labelSmall.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

// ── Groceries ──────────────────────────────────────────────────────────────

/// البقالة المشتركة: the family's list, each line ticked by whoever bought it.
class FamilyGroceriesTab extends ConsumerWidget {
  /// Creates the tab.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(familyLifeControllerProvider);
    final controller = ref.read(familyLifeControllerProvider.notifier);
    return SliverPadding(
      padding: _listPadding,
      sliver: SliverList.list(
        children: <Widget>[
          _heading(
            ZadIconArt.cart,
            context.l10n.famGroceriesTitle,
            trailing: IconButton(
              tooltip: context.l10n.pantryToShopping,
              onPressed: () => unawaited(showQuickGroceryDialog(context, ref)),
              icon: const Icon(ZadIcons.add, color: ZadWorldColors.family),
            ),
          ),
          _subtitle(context.l10n.famGroceriesSubtitle),
          if (view.isLoading && view.groceries.isEmpty)
            const FamilyLoading(art: ZadIconArt.cart)
          else if (view.groceries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xxl),
              child: ZadEmptyState(
                art: ZadArt.icon(ZadIconArt.cart, size: 64),
                icon: ZadIcons.shopping,
                title: context.l10n.famNoGroceryRequests,
                message: context.l10n.famGroceryHint,
              ),
            ),
          for (final (i, item) in view.groceries.indexed)
            ZadSlideIn(
              key: ValueKey<String>('grocery-${item.id}'),
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: ZadSpacing.md),
                child: ZadCard(
                  radius: 18,
                  padding: const EdgeInsets.all(ZadSpacing.md),
                  onTap: () => unawaited(controller.toggleGrocery(item)),
                  child: Row(
                    children: <Widget>[
                      Checkbox(
                        value: item.isPurchased,
                        onChanged: (_) =>
                            unawaited(controller.toggleGrocery(item)),
                      ),
                      const SizedBox(width: ZadSpacing.sm),
                      Expanded(
                        child: Text(
                          item.itemName,
                          style: ZadType.titleSmall.copyWith(
                            color: item.isPurchased
                                ? ZadColors.inkMuted
                                : ZadColors.ink,
                            decoration: item.isPurchased
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Kids ───────────────────────────────────────────────────────────────────

/// مصاريف الأبناء — a parent's view of each child: balance, goal, chores,
/// daily cap, real monthly spending, and pending requests to decide.
class FamilyKidsTab extends ConsumerWidget {
  /// Creates the tab.
  const new({required this.family, super.key});

  /// The family.
  final Family family;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(familyLifeControllerProvider);
    final currency = familyCurrency(ref);
    final now = ref.read(nowProvider)();
    final children = family.members
        .where((m) => m.role == FamilyRole.child)
        .toList();
    // The same test the screen uses to show this tab at all.
    final isParent = ref.watch(
      familyControllerProvider.select((v) => v.isAdmin),
    );
    return SliverPadding(
      padding: _listPadding,
      sliver: SliverList.list(
        children: <Widget>[
          _heading(ZadIconArt.jar, context.l10n.famExpensesTitle),
          _subtitle(context.l10n.famChildrenOverview),
          if (children.isNotEmpty && isParent)
            ParentReportSection(family: family),
          if (children.isNotEmpty) _PurchasePauseSwitch(familyId: family.id),
          if (children.isNotEmpty && isParent) _TwoOkTile(familyId: family.id),
          if (children.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xxl),
              child: ZadEmptyState(
                art: ZadArt.icon(ZadIconArt.family, size: 64),
                icon: ZadIcons.child,
                title: context.l10n.famNoChildrenYet,
                message: context.l10n.famSetChildHint,
              ),
            ),
          for (final (i, child) in children.indexed)
            ZadSlideIn(
              key: ValueKey<String>('kid-${child.id}'),
              index: i,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: _KidCard(
                  child: child,
                  chores: view.chores
                      .where((c) => c.assignedTo == child.id)
                      .toList(),
                  requests: view.messages
                      .where(
                        (m) =>
                            m.type == FamilyMessageType.purchaseRequest &&
                            m.requestStatus == RequestStatus.pending &&
                            m.senderId == child.id,
                      )
                      .toList(),
                  spentToday: approvedSpendSince(
                    view.messages,
                    child.id,
                    now.subtract(const Duration(days: 1)),
                  ),
                  spending: view.childrenSpending[child.id],
                  currency: currency,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// «وقفة تفكير ٢٤ ساعة» (20261005231147): a purchase request may be
/// approved only a day after it was sent. The server enforces it; this is
/// the parent's switch and the current state.
class _PurchasePauseSwitch extends ConsumerStatefulWidget {
  const new({required this.familyId});

  final String familyId;

  @override
  ConsumerState<_PurchasePauseSwitch> createState() => _PurchasePauseState();
}

class _PurchasePauseState extends ConsumerState<_PurchasePauseSwitch> {
  bool? _on;

  @override
  void initState() {
    super.initState();
    unawaited(
      ref
          .read(familyLifeControllerProvider.notifier)
          .purchasePause(widget.familyId)
          .then((h) {
            if (mounted) setState(() => _on = h > 0);
          }),
    );
  }

  Future<void> _toggle(bool on) async {
    final previous = _on;
    setState(() => _on = on);
    final now = await ref
        .read(familyLifeControllerProvider.notifier)
        .setPurchasePause(on: on);
    if (mounted) setState(() => _on = now ?? previous);
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    secondary: ZadArt.icon(ZadIconArt.brain, size: 32),
    value: _on ?? false,
    onChanged: _on == null ? null : (v) => unawaited(_toggle(v)),
    title: Text(context.l10n.famThinkPause),
    subtitle: Text(context.l10n.famThinkPauseHint),
  );
}

/// «موافقة اتنين» (9.2): the amount from which both parents must agree. The
/// server enforces it.
class _TwoOkTile extends ConsumerStatefulWidget {
  const new({required this.familyId});

  final String familyId;

  @override
  ConsumerState<_TwoOkTile> createState() => _TwoOkState();
}

class _TwoOkState extends ConsumerState<_TwoOkTile> {
  double? _amount;

  @override
  void initState() {
    super.initState();
    unawaited(
      ref
          .read(familyLifeControllerProvider.notifier)
          .twoOkAbove(widget.familyId)
          .then((a) {
            if (mounted) setState(() => _amount = a);
          }),
    );
  }

  Future<void> _edit() async {
    final l = context.l10n;
    final currency = familyCurrency(ref);
    final now = _amount;
    // 0 turns it off; null is closing without choosing.
    final picked = await showFieldDialog<double>(
      context: context,
      initial: <String>[if (now == null) '' else now.toStringAsFixed(0)],
      builder: (c, fields) => AlertDialog(
        scrollable: true,
        title: Text(l.twoOkTitle),
        content: TextField(
          controller: fields[0],
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l.twoOkAmount(currency),
            helperText: l.twoOkHelp,
            helperMaxLines: 4,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: <Widget>[
          if (now != null)
            TextButton(
              onPressed: () => Navigator.of(c).pop<double>(0),
              child: Text(l.twoOkTurnOff),
            ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () {
              final value = parseMoneyInput(fields[0].text);
              if (value != null && value > 0) Navigator.of(c).pop(value);
            },
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final next = picked == 0 ? null : picked;
    final ok = await ref
        .read(familyLifeControllerProvider.notifier)
        .setTwoOkAbove(next);
    if (ok && mounted) setState(() => _amount = next);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final amount = _amount;
    return ListTile(
      key: const ValueKey<String>('two-ok-tile'),
      contentPadding: EdgeInsets.zero,
      leading: ZadArt.icon(ZadIconArt.coin, size: 32),
      title: Text(l.twoOkTitle),
      subtitle: Text(
        amount == null
            ? l.twoOkOff
            : l.twoOkOn(amount.toStringAsFixed(0), familyCurrency(ref)),
      ),
      onTap: () => unawaited(_edit()),
    );
  }
}

class _KidCard extends ConsumerWidget {
  const new({
    required this.child,
    required this.chores,
    required this.requests,
    required this.spentToday,
    required this.spending,
    required this.currency,
  });

  final FamilyMember child;
  final List<Chore> chores;
  final List<FamilyMessage> requests;
  final double spentToday;
  final ChildSpending? spending;
  final String currency;

  Future<void> _sendAllowance(
    BuildContext context,
    FamilyLifeController controller,
  ) async {
    final amount = await showFieldDialog<double>(
      context: context,
      initial: const <String>[''],
      builder: (dialogContext, fields) => ZadHeroDialog(
        art: ZadArt.icon(ZadIconArt.coin, size: 64),
        tint: ZadColors.mustardOchre,
        scrollable: true,
        title: Text(context.l10n.famChildExpenseTitle(child.alias)),
        content: TextField(
          controller: fields[0],
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: context.l10n.kidsAmountLabel(currency),
            helperText: context.l10n.famAddedToBalance,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(context.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () {
              final value = parseMoneyInput(fields[0].text);
              if (value != null) Navigator.of(dialogContext).pop(value);
            },
            child: Text(context.l10n.famTransferAction),
          ),
        ],
      ),
    );
    if (amount == null) return;
    await controller.sendAllowance(child, amount);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(familyLifeControllerProvider.notifier);
    final done = chores.where((c) => c.isCompleted).length;
    final pending = requests
        .where(
          (r) =>
              r.type == FamilyMessageType.purchaseRequest &&
              r.requestStatus == RequestStatus.pending,
        )
        .toList();
    return ZadCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              RosterAvatar(
                member: familyFace(
                  child,
                  ref.watch(familyRosterProvider).value?.byId(child.id),
                ),
                size: 40,
              ),
              const SizedBox(width: ZadSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(child.alias, style: ZadType.titleSmall),
                    Text(
                      <String>[
                        context.l10n.famBalanceLine(
                          familyMoney(child.balance, currency),
                        ),
                        if (child.savingsGoal > 0)
                          context.l10n.famGoalLine(
                            familyMoney(child.savingsGoal, currency),
                          ),
                      ].join(' | '),
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: ZadSpacing.sm,
                  vertical: ZadSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: ZadWorldColors.family.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  context.l10n.famChoresProgress(done, chores.length),
                  style: ZadType.labelSmall.copyWith(
                    color: ZadWorldColors.family,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => unawaited(_sendAllowance(context, controller)),
              icon: const Icon(ZadIcons.wallet, size: 16),
              label: Text(context.l10n.famSendAllowance),
            ),
          ),
          if ((child.dailyLimit ?? 0) > 0) ...<Widget>[
            const SizedBox(height: ZadSpacing.sm),
            SpendLimitBar(
              label: context.l10n.famLimitDaily,
              spent: spentToday,
              limit: child.dailyLimit,
              currency: currency,
            ),
          ],
          if (spending case final s?) ...<Widget>[
            const SizedBox(height: ZadSpacing.sm),
            SpendLimitBar(
              label: context.l10n.famMonthlySpending,
              spent: s.monthlyTotal,
              limit: s.budgetCeiling,
              currency: currency,
            ),
          ],
          if (pending.isNotEmpty) ...<Widget>[
            const SizedBox(height: ZadSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(ZadSpacing.sm),
              decoration: BoxDecoration(
                color: ZadColors.surfaceLow,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    context.l10n.famPendingRequests(pending.length),
                    style: ZadType.labelSmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: ZadColors.inkMuted,
                    ),
                  ),
                  for (final r in pending.take(3))
                    Row(
                      children: <Widget>[
                        Icon(
                          ZadIcons.wallet,
                          size: 14,
                          color: ZadColors.mustardOchre,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            r.message,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ZadType.labelSmall,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              unawaited(controller.decide(r, approve: true)),
                          icon: const Icon(ZadIcons.selected, size: 14),
                          label: Text(context.l10n.famApprove),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: ZadColors.terracottaRust,
                          ),
                          onPressed: () =>
                              unawaited(controller.decide(r, approve: false)),
                          icon: const Icon(ZadIcons.rejected, size: 14),
                          label: Text(context.l10n.familyJoinReqReject),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Goals ──────────────────────────────────────────────────────────────────

/// الميزانية والمكافآت: the family savings goal (or زاد's suggestion on a
/// tap), each child's balance against the others, and rewards paid.
class FamilyGoalsTab extends ConsumerWidget {
  /// Creates the tab.
  const new({required this.family, super.key});

  /// The family.
  final Family family;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(familyLifeControllerProvider);
    final controller = ref.read(familyLifeControllerProvider.notifier);
    final currency = familyCurrency(ref);
    final kids = family.members
        .where((m) => m.role != FamilyRole.admin)
        .toList();
    final paid = view.chores
        .where((c) => c.isCompleted)
        .fold<double>(0, (a, c) => a + c.rewardAmount);
    final goals = <FamilyGoal>[...view.goals]
      ..sort((a, b) => a.monthYear.compareTo(b.monthYear));
    final goal = goals.lastOrNull;
    final maxBalance = kids.fold<double>(
      1,
      (a, k) => k.balance > a ? k.balance : a,
    );

    ref.listen<GoalSuggestion?>(
      familyLifeControllerProvider.select((v) => v.suggestion),
      (_, s) {
        if (s != null) unawaited(_showSuggestion(context, ref, s, currency));
      },
    );

    return SliverPadding(
      padding: _listPadding,
      sliver: SliverList.list(
        children: <Widget>[
          _heading(ZadIconArt.coin, context.l10n.famBudgetRewards),
          const SizedBox(height: ZadSpacing.lg),
          ZadCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    ZadArt.icon(ZadIconArt.jar, size: 28),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        context.l10n.famSavingsGoalFamily,
                        style: ZadType.titleSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ZadSpacing.md),
                if (goal != null) ...<Widget>[
                  Text(
                    '${familyMoney(goal.currentAmount, currency)} / '
                    '${familyMoney(goal.targetAmount, currency)}',
                    style: ZadType.titleSmall.copyWith(
                      color: ZadWorldColors.family,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: goal.fraction),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: v,
                        minHeight: 10,
                        color: ZadWorldColors.family,
                        backgroundColor: ZadColors.ink.withValues(alpha: 0.1),
                      ),
                    ),
                  ),
                  if (goal.rewardSuggestion case final r? when r.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: ZadSpacing.sm),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            ZadIcons.gift,
                            size: 14,
                            color: ZadColors.inkMuted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              r,
                              style: ZadType.bodySmall.copyWith(
                                color: ZadColors.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ] else ...<Widget>[
                  Center(
                    child: ZadHeroArt(
                      art: ZadArt.icon(ZadIconArt.jar, size: 64),
                      tint: ZadWorldColors.family,
                    ),
                  ),
                  const SizedBox(height: ZadSpacing.sm),
                  Text(
                    context.l10n.famNoGoalThisMonth,
                    style: ZadType.bodySmall.copyWith(
                      color: ZadColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: view.isSuggesting
                        ? null
                        : () => unawaited(controller.suggestGoal()),
                    icon: view.isSuggesting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(ZadIcons.assistant, size: 16),
                    label: Text(context.l10n.famSuggestGoal),
                  ),
                  // The button is off while زاد thinks; the wait ad sits well
                  // clear of it and is never on the save or confirm buttons.
                  if (view.isSuggesting) ...<Widget>[
                    const SizedBox(height: ZadSpacing.xxl + ZadSpacing.lg),
                    const ZadAiWaitAd(),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: ZadSpacing.lg),
          if (kids.isEmpty)
            ZadEmptyState(
              art: ZadArt.icon(ZadIconArt.family, size: 64),
              icon: ZadIcons.child,
              title: context.l10n.famNoChildrenForStats,
              message: context.l10n.famSetChildHint,
            )
          else ...<Widget>[
            ZadCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    context.l10n.famChildBalanceStats,
                    style: ZadType.titleSmall,
                  ),
                  const SizedBox(height: ZadSpacing.lg),
                  for (final kid in kids)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ZadSpacing.md),
                      child: Column(
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  kid.alias,
                                  style: ZadType.bodyMedium,
                                ),
                              ),
                              Text(
                                familyMoney(kid.balance, currency),
                                style: ZadType.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: ZadWorldColors.family,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: ZadSpacing.xs),
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                              end: (kid.balance / maxBalance)
                                  .clamp(0, 1)
                                  .toDouble(),
                            ),
                            duration: const Duration(milliseconds: 600),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, _) => Container(
                              height: 12,
                              decoration: BoxDecoration(
                                color: ZadColors.ink.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              alignment: AlignmentDirectional.centerStart,
                              child: FractionallySizedBox(
                                widthFactor: v,
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(6),
                                    gradient: const LinearGradient(
                                      colors: <Color>[
                                        ZadColors.green600,
                                        ZadWorldColors.family,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: ZadSpacing.lg),
            ZadCard(
              child: Row(
                children: <Widget>[
                  ZadPop(child: ZadArt.icon(ZadIconArt.coin, size: 44)),
                  const SizedBox(width: ZadSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          context.l10n.famTotalRewardsPaid,
                          style: ZadType.bodyMedium.copyWith(
                            color: ZadColors.inkMuted,
                          ),
                        ),
                        Text(
                          familyMoney(paid, currency),
                          style: ZadType.titleLarge.copyWith(
                            color: ZadWorldColors.family,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showSuggestion(
    BuildContext context,
    WidgetRef ref,
    GoalSuggestion s,
    String currency,
  ) async {
    final controller = ref.read(familyLifeControllerProvider.notifier);
    final approve = await showDialog<bool>(
      context: context,
      builder: (c) => ZadHeroDialog(
        art: ZadArt.icon(ZadIconArt.jar, size: 64),
        tint: ZadWorldColors.family,
        scrollable: true,
        title: Text('${s.emoji} ${s.title}'.trim()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              context.l10n.famGoalSummary(
                familyMoney(s.targetAmount, currency),
                s.durationDays,
              ),
            ),
            if (s.rewardSuggestion.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Icon(ZadIcons.gift, size: 14, color: ZadColors.inkMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      s.rewardSuggestion,
                      style: ZadType.bodySmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(context.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(context.l10n.famApproveGoal),
          ),
        ],
      ),
    );
    if (approve ?? false) {
      await controller.approveSuggestion();
    } else {
      controller.clearSuggestion();
    }
  }
}

/// The drawing for a stored `tree_emoji` (the stage the tree was saved at).
ZadIconArt familyTreeArt(String stage) {
  if (stage.contains('🌳')) return ZadIconArt.tree;
  return stage == '🌰' ? ZadIconArt.seed : ZadIconArt.sprout;
}
