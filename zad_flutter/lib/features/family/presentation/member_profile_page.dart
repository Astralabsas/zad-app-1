/// A family member's profile, the way a social profile opens: their own
/// character large inside the 0–100% score ring, three figures (score, tasks,
/// trees), name, role and a line about who they are and who looks after them,
/// then three tabs — tasks, trees, about. The score is the server's
/// (`zad_view_family_member_scores`); nothing here computes it and nothing on
/// it is money, so a child is never set against another by what they hold.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/components/zad_hero_dialog.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_art.dart';
import 'package:zad/features/family/presentation/family_dialogs.dart';
import 'package:zad/features/family/presentation/family_follow.dart';
import 'package:zad/features/family/presentation/family_report_share.dart';
import 'package:zad/features/family/presentation/family_roster_widgets.dart';
import 'package:zad/features/family/presentation/family_tabs.dart'
    show SpendLimitBar, familyTreeArt;
import 'package:zad/features/family/presentation/member_responsibility.dart';
import 'package:zad/features/family/presentation/notification_sharing.dart';
import 'package:zad/features/family/presentation/school_timetable_editor.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/application/member_scores_provider.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/family/domain/member_score.dart';
import 'package:zad/shared/family/presentation/member_tastes_card.dart';
import 'package:zad/shared/family/presentation/member_traits_card.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/family_stock_card.dart';
import 'package:zad/shared/worlds/presentation/roster_avatar.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// Opens [member]'s profile as a page.
Future<void> showMemberProfile(
  BuildContext context, {
  required FamilyMember member,
  required FamilyView view,
  required bool showFinancials,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => MemberProfilePage(
      memberId: member.id,
      viewerIsAdmin: view.isAdmin,
      viewerIsAdult: view.family?.me(view.userId)?.role != FamilyRole.child,
      viewerUserId: view.userId,
      showFinancials: showFinancials,
    ),
  ),
);

/// The profile page.
class MemberProfilePage extends ConsumerStatefulWidget {
  /// Creates it.
  const new({
    required this.memberId,
    required this.viewerIsAdmin,
    required this.viewerIsAdult,
    required this.viewerUserId,
    required this.showFinancials,
    super.key,
  });

  /// `family_members.id`.
  final String memberId;

  /// The viewer administers the family.
  final bool viewerIsAdmin;

  /// The viewer is not a child.
  final bool viewerIsAdult;

  /// The viewer's account.
  final String viewerUserId;

  /// Whether money may be shown at all (false in a child's mode).
  final bool showFinancials;

  @override
  ConsumerState<MemberProfilePage> createState() => _MemberProfilePageState();
}

class _MemberProfilePageState extends ConsumerState<MemberProfilePage> {
  int _tab = 0;

  Future<void> _rename(FamilyMember member) async {
    final l = context.l10n;
    final name = await showFieldDialog<String>(
      context: context,
      initial: <String>[
        if (!isDefaultFamilyAlias(member.alias)) member.alias else '',
      ],
      builder: (context, fields) => AlertDialog(
        title: Text(l.profileEditName),
        content: TextField(
          key: const ValueKey<String>('profile-rename-field'),
          controller: fields.first,
          autofocus: true,
          maxLength: 40,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, fields.first.text),
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    if (name == null || !mounted) return;
    final ok = await ref
        .read(familyControllerProvider.notifier)
        .updateIdentity(
          member,
          alias: name.trim(),
          avatarEmoji: member.avatarEmoji,
        );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.profileEditNameFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final family = ref.watch(familyControllerProvider).family;
    final member = family?.members
        .where((m) => m.id == widget.memberId)
        .firstOrNull;
    if (member == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: ZadHeroArt(
            art: ZadArt.icon(ZadIconArt.person, size: 64),
            tint: ZadWorldColors.family,
          ),
        ),
      );
    }
    final life = ref.watch(familyLifeControllerProvider);
    final scores = ref.watch(familyMemberScoresProvider).value;
    final score = scores?.of(member.id) ?? const MemberScore();
    final roster = ref.watch(familyRosterProvider).value?.byId(member.id);
    final now = ref.read(nowProvider)();
    final isMe = member.userId == widget.viewerUserId;
    final currency = familyCurrency(ref);
    final chores = life.chores.where((c) => c.assignedTo == member.id).toList();
    final done = chores.where((c) => c.isCompleted).toList();
    final upcoming = chores.where((c) => !c.isCompleted).toList();
    // The roster's count, so this page and the family chip agree; it also
    // holds tasks with Zad, which are shared as a number only. Never fewer
    // than the chores listed.
    final withZad = (roster?.openTasks ?? 0) - upcoming.length;
    final openTasks = upcoming.length + (withZad > 0 ? withZad : 0);
    final trees = life.treesOf(member.userId);
    final tabs = <String>[
      l.profileTabTasks,
      l.profileTabTrees,
      l.profileTabAbout,
    ];

    return Scaffold(
      backgroundColor: ZadColors.canvasTop,
      appBar: AppBar(
        title: Text(_shownName(l, member), style: ZadType.titleMedium),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: <Widget>[
          // Only the member themself or the family's admin may rename; the
          // server says no to anyone else.
          if (isMe || widget.viewerIsAdmin)
            IconButton(
              key: const ValueKey<String>('profile-rename'),
              tooltip: l.profileEditName,
              icon: const Icon(Icons.edit_rounded),
              onPressed: () => _rename(member),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          ZadSpacing.gutter,
          ZadSpacing.sm,
          ZadSpacing.gutter,
          ZadSpacing.xxl,
        ),
        children: <Widget>[
          ZadWorldCard(
            child: _Header(
              member: member,
              roster: roster,
              now: now,
              score: score,
              // The same chores the lists below draw, so the two agree.
              choresDone: done.length,
              choresTotal: chores.length,
            ),
          ),
          if (!isMe && member.userId.isNotEmpty) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            RemoteMemberCard(userId: member.userId),
          ],
          const SizedBox(height: ZadSpacing.md),
          Row(
            children: <Widget>[
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == _tab,
                    label: tabs[i],
                    child: InkWell(
                      key: ValueKey<String>('profile-tab-$i'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _tab = i),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Text(
                              tabs[i],
                              style: ZadType.labelLarge.copyWith(
                                color: i == _tab
                                    ? ZadWorldColors.family
                                    : ZadColors.inkMuted,
                              ),
                            ),
                            const SizedBox(height: ZadSpacing.xs),
                            Container(
                              height: 3,
                              color: i == _tab
                                  ? ZadWorldColors.family
                                  : Colors.transparent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: ZadSpacing.md),
          if (_tab == 0) ...<Widget>[
            _ChoreSection(
              art: ZadIconArt.tasks,
              icon: ZadIcons.selected,
              color: ZadWorldColors.family,
              title: l.profileDoneTitle('${done.length}'),
              empty: l.profileDoneEmpty,
              chores: done,
              currency: currency,
              showFinancials: widget.showFinancials,
            ),
            const SizedBox(height: ZadSpacing.md),
            _ChoreSection(
              art: ZadIconArt.calendar,
              icon: ZadIcons.chore,
              color: ZadColors.mustardOchre,
              title: l.profileUpcomingTitle('$openTasks'),
              empty: l.profileUpcomingEmpty,
              chores: upcoming,
              more: withZad > 0 ? l.profileTasksWithZad(withZad) : null,
              currency: currency,
              showFinancials: widget.showFinancials,
            ),
          ] else if (_tab == 1)
            _Trees(trees: trees)
          else
            _About(
              member: member,
              score: score,
              isMe: isMe,
              viewerIsAdmin: widget.viewerIsAdmin,
              viewerIsAdult: widget.viewerIsAdult,
              viewerUserId: widget.viewerUserId,
              showFinancials: widget.showFinancials,
              currency: currency,
              roster: roster,
            ),
        ],
      ),
    );
  }
}

/// The name to show: a stored default alias names nobody, so the role is
/// shown instead.
String _shownName(ZadL10n l, FamilyMember member) =>
    isDefaultFamilyAlias(member.alias) || member.alias.trim().isEmpty
    ? switch (member.role) {
        FamilyRole.admin => l.memberRoleAdmin,
        FamilyRole.child => l.memberRoleChild,
        FamilyRole.member => l.memberRoleMember,
      }
    : member.alias;

class _Header extends StatelessWidget {
  const new({
    required this.member,
    required this.roster,
    required this.now,
    required this.score,
    required this.choresDone,
    required this.choresTotal,
  });

  final int choresDone;
  final int choresTotal;
  final FamilyMember member;
  final RosterMember? roster;
  final DateTime now;
  final MemberScore score;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final percent = score.percent;
    // The character stands where there is no photo; a roster miss still gets
    // one, from the member's own role and name.
    final who =
        roster ??
        RosterMember(
          id: member.id,
          userId: member.userId,
          name: _shownName(l, member),
          isMe: false,
          kind: member.role == FamilyRole.child ? 'child' : 'adult',
          role: member.role.wireName,
        );
    // Whole figures and whole words: they shrink before they are cut.
    Widget figure(String key, String value, String label) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                key: ValueKey<String>(key),
                style: ZadType.titleLarge,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
              ),
            ),
          ],
        ),
      ),
    );
    final birth = member.birthYear;
    final bio = <String>[
      if (member.memberKind != null)
        memberKindLabel(context, member.memberKind),
      if (birth != null && now.year - birth >= 0 && now.year - birth < 120)
        l.profileAge('${now.year - birth}'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Stack(
              alignment: Alignment.center,
              children: <Widget>[
                SizedBox(
                  width: 112,
                  height: 112,
                  child: CircularProgressIndicator(
                    key: const ValueKey<String>('profile-ring'),
                    value: (percent ?? 0) / 100,
                    strokeWidth: 5,
                    backgroundColor: ZadWorldColors.family.withValues(
                      alpha: 0.14,
                    ),
                    color: ZadWorldColors.family,
                  ),
                ),
                RosterAvatar(
                  member: who,
                  size: 94,
                  online: roster == null ? null : rosterIsOnline(roster!, now),
                ),
              ],
            ),
            const SizedBox(width: ZadSpacing.lg),
            Expanded(
              child: Row(
                children: <Widget>[
                  figure(
                    'profile-score',
                    percent == null ? '—' : l.profilePercent('$percent'),
                    l.memberScoreLabel,
                  ),
                  figure(
                    'profile-tasks',
                    '$choresDone/$choresTotal',
                    l.memberTasksLabel,
                  ),
                  figure('profile-trees', '${score.trees}', l.memberTreesLabel),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: ZadSpacing.md),
        Text(_shownName(l, member), style: ZadType.headlineMedium),
        Text(switch (member.role) {
          FamilyRole.admin => l.memberRoleAdmin,
          FamilyRole.child => l.memberRoleChild,
          FamilyRole.member => l.memberRoleMember,
        }, style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted)),
        if (bio.isNotEmpty) Text(bio.join(' · '), style: ZadType.bodyMedium),
        if (score.invitedByName != null)
          Text(
            l.profileResponsibleBy(score.invitedByName!),
            key: const ValueKey<String>('profile-responsible'),
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
        const SizedBox(height: ZadSpacing.sm),
        Text(
          percent == null ? l.profileScoreNone : l.profileScoreHint,
          style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
        ),
      ],
    );
  }
}

class _Trees extends StatelessWidget {
  const new({required this.trees});

  final List<TasbihaTree> trees;

  @override
  Widget build(BuildContext context) {
    if (trees.isEmpty) {
      return ZadWorldCard(
        child: FamilyArtLine(
          art: ZadIconArt.tree,
          text: context.l10n.profileTreesEmpty,
        ),
      );
    }
    return Wrap(
      spacing: ZadSpacing.sm,
      runSpacing: ZadSpacing.sm,
      children: <Widget>[
        for (final t in trees)
          SizedBox(
            width: 104,
            child: ZadWorldCard(
              child: Column(
                children: <Widget>[
                  ZadArt.icon(familyTreeArt(t.stageEmoji), size: 40),
                  Text(
                    t.name,
                    style: ZadType.labelSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${t.score}',
                    style: ZadType.labelLarge.copyWith(
                      color: ZadWorldColors.family,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _About extends ConsumerWidget {
  const new({
    required this.member,
    required this.score,
    required this.isMe,
    required this.viewerIsAdmin,
    required this.viewerIsAdult,
    required this.viewerUserId,
    required this.showFinancials,
    required this.currency,
    required this.roster,
  });

  final FamilyMember member;
  final MemberScore score;
  final bool isMe;
  final bool viewerIsAdmin;
  final bool viewerIsAdult;
  final String viewerUserId;
  final bool showFinancials;
  final String currency;
  final RosterMember? roster;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final life = ref.watch(familyLifeControllerProvider);
    final now = ref.read(nowProvider)();
    Widget card(Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.md),
      child: ZadWorldCard(child: child),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (roster?.householdMemberId != null)
          card(MemberViewSections(memberId: roster!.householdMemberId!)),
        // The server decides what is shown; a child's mode gets its own only.
        if (isMe || (viewerIsAdmin && viewerIsAdult))
          card(MemberTraitsCard(memberId: member.id)),
        if (isMe || (viewerIsAdmin && viewerIsAdult))
          MemberTastesCard(memberId: member.id, wrap: card),
        if (viewerIsAdult && !isMe)
          card(
            MemberFollowSection(
              ownerId: member.userId,
              currency: currency,
              followsAutomatically:
                  viewerIsAdmin && member.role == FamilyRole.child,
            ),
          ),
        if (viewerIsAdult && !isMe)
          SharedNotificationItemsSection(ownerId: member.userId, builder: card),
        if (viewerIsAdult)
          card(
            MemberResponsibilitySection(
              member: member,
              viewerIsAdmin: viewerIsAdmin,
              viewerIsAdult: viewerIsAdult,
              viewerUserId: viewerUserId,
            ),
          ),
        if (viewerIsAdmin && member.role == FamilyRole.child)
          card(SchoolTimetableEditor(memberId: member.id)),
        if (showFinancials && member.role == FamilyRole.child && viewerIsAdmin)
          card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    ZadArt.icon(ZadIconArt.coin, size: 24),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l.profileSpendLimit,
                        style: ZadType.titleSmall,
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () =>
                          unawaited(showSpendLimitDialog(context, ref, member)),
                      child: Text(l.profileEdit),
                    ),
                  ],
                ),
                SpendLimitBar(
                  label: l.profileDaily,
                  spent: approvedSpendSince(
                    life.messages,
                    member.id,
                    now.subtract(const Duration(days: 1)),
                  ),
                  limit: member.dailyLimit,
                  currency: currency,
                ),
                const SizedBox(height: ZadSpacing.sm),
                SpendLimitBar(
                  label: l.profileWeekly,
                  spent: approvedSpendSince(
                    life.messages,
                    member.id,
                    now.subtract(const Duration(days: 7)),
                  ),
                  limit: member.weeklyLimit,
                  currency: currency,
                ),
              ],
            ),
          ),
        if (viewerIsAdmin)
          card(
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                icon: const Icon(ZadIcons.share, size: 18),
                label: Text(l.profileReportAction),
                onPressed: () {
                  final family = ref.read(familyControllerProvider).family;
                  if (family != null) {
                    unawaited(shareFamilyReport(ref, family));
                  }
                },
              ),
            ),
          ),
        if (viewerIsAdmin && !isMe)
          card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l.profileRoleTitle,
                  style: ZadType.labelMedium.copyWith(
                    color: ZadColors.inkMuted,
                  ),
                ),
                const SizedBox(height: ZadSpacing.sm),
                Wrap(
                  spacing: ZadSpacing.sm,
                  children: <Widget>[
                    for (final role in FamilyRole.values)
                      ChoiceChip(
                        label: Text(familyRoleLabel(role, context.l10n)),
                        selected: member.role == role,
                        onSelected: member.role == role
                            ? null
                            : (_) => unawaited(
                                ref
                                    .read(familyControllerProvider.notifier)
                                    .setRole(member, role),
                              ),
                      ),
                  ],
                ),
                Row(
                  children: <Widget>[
                    Expanded(child: Text(l.profileChildModeTitle)),
                    Switch(
                      value: member.childMode,
                      onChanged: (on) =>
                          unawaited(_setChildMode(context, ref, on)),
                    ),
                  ],
                ),
                const SizedBox(height: ZadSpacing.md),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ZadColors.terracottaRust,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () => unawaited(_remove(context, ref)),
                  icon: const Icon(ZadIcons.delete, size: 18),
                  label: Text(l.profileRemove),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _setChildMode(
    BuildContext context,
    WidgetRef ref,
    bool on,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    final consentText = l.profileChildModeNeedsConsent;
    final controller = ref.read(familyControllerProvider.notifier);
    if (await controller.setChildMode(member, on: on)) return;
    final failure = ref.read(familyControllerProvider).failure;
    if (failure != null) {
      final text = failure == FamilyFailure.needsConsent
          ? consentText
          : familyFailureMessage(failure, l);
      messenger.showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => ZadHeroDialog(
        art: ZadArt.icon(ZadIconArt.person, size: 64),
        tint: ZadColors.terracottaRust,
        scrollable: true,
        title: Text(l.profileRemoveAsk(member.alias)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(
              l.profileRemoveYes,
              style: TextStyle(color: ZadColors.terracottaRust),
            ),
          ),
        ],
      ),
    );
    if (!(sure ?? false) || !context.mounted) return;
    final navigator = Navigator.of(context);
    final removed = await ref
        .read(familyControllerProvider.notifier)
        .remove(member);
    if (removed && navigator.mounted) navigator.pop();
  }
}

class _ChoreSection extends StatelessWidget {
  const new({
    required this.art,
    required this.icon,
    required this.color,
    required this.title,
    required this.empty,
    required this.chores,
    required this.currency,
    required this.showFinancials,
    this.more,
  });

  final ZadIconArt art;
  final IconData icon;
  final Color color;
  final String title;
  final String empty;
  final List<Chore> chores;
  final String currency;
  final bool showFinancials;

  /// A line under the list for what it does not name.
  final String? more;

  @override
  Widget build(BuildContext context) => ZadWorldCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            ZadArt.icon(art, size: 24),
            const SizedBox(width: 6),
            Expanded(child: Text(title, style: ZadType.titleSmall)),
          ],
        ),
        const SizedBox(height: ZadSpacing.sm),
        if (chores.isEmpty && more == null)
          FamilyArtLine(art: art, text: empty)
        else
          for (final c in chores)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.all(ZadSpacing.md),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: <Widget>[
                  Icon(icon, size: 22, color: color),
                  const SizedBox(width: ZadSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(c.title, style: ZadType.titleSmall),
                        if (showFinancials && c.rewardAmount > 0)
                          Text(
                            context.l10n.profileReward(
                              familyMoney(c.rewardAmount, currency),
                            ),
                            style: ZadType.labelSmall.copyWith(color: color),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        if (more case final more?)
          Text(
            more,
            key: const ValueKey<String>('profile-more-tasks'),
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
      ],
    ),
  );
}
