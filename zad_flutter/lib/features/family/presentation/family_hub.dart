/// The blocks of the family tab under its faces: what is happening, what the
/// family needs from this person, and the one grouped list that holds every
/// other place of the family exactly once. Each block draws nothing when it
/// has nothing, and every number is a count of something waiting.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_chat_screen.dart';
import 'package:zad/features/family/presentation/family_council_card.dart';
import 'package:zad/features/family/presentation/family_custody_card.dart';
import 'package:zad/features/family/presentation/family_home_links_card.dart';
import 'package:zad/features/family/presentation/family_presence_card.dart';
import 'package:zad/features/family/presentation/family_report_share.dart';
import 'package:zad/features/family/presentation/family_sections.dart';
import 'package:zad/shared/family/application/family_chat_read.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/council_remote.dart';
import 'package:zad/shared/family/data/custody_remote.dart';
import 'package:zad/shared/family/data/family_links_remote.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/presence/application/presence_controller.dart';
import 'package:zad/shared/staff/staff_card.dart';
import 'package:zad/shared/worlds/application/family_stock_views.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/presentation/family_stock_card.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// How many things the activity shows before «شوف الكل».
const int kFamilyActivityMax = 5;

/// A page that only hosts one of the family's cards: the card keeps its own
/// content and rules, the page gives it a title and a way back. Leaving the
/// family closes it, as it closes a section.
Future<void> showFamilyCardPage(
  BuildContext context, {
  required String title,
  required Widget card,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => _CardPage(title: title, card: card),
  ),
);

class _CardPage extends ConsumerWidget {
  const new({required this.title, required this.card});

  final String title;
  final Widget card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<bool>(familyControllerProvider.select((v) => v.family != null), (
      _,
      inFamily,
    ) {
      if (!inFamily) Navigator.of(context).maybePop();
    });
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: ZadSpacing.xxl),
        children: <Widget>[card],
      ),
    );
  }
}

// ── What is happening ─────────────────────────────────────────────────────

class _Event {
  const new({
    required this.at,
    required this.line,
    required this.art,
    required this.onTap,
  });

  final DateTime at;
  final String line;
  final ZadIconArt art;
  final VoidCallback onTap;
}

/// The latest messages and finished chores, newest first, at most
/// [kFamilyActivityMax], from what the family tab already holds.
class FamilyActivity extends ConsumerWidget {
  /// Creates the block.
  const new({required this.family, required this.showFinancials, super.key});

  /// The family.
  final Family family;

  /// Whether money is shown (kids mode: no).
  final bool showFinancials;

  static String _nameOf(Family family, bool Function(FamilyMember) test) =>
      family.members.where(test).firstOrNull?.alias ?? '';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final life = ref.watch(familyLifeControllerProvider);
    final events = <_Event>[
      for (final m in life.messages)
        if (m.createdAt != null &&
            m.type != FamilyMessageType.choreAssign &&
            (m.message.trim().isNotEmpty || m.attachment != null))
          _Event(
            at: m.createdAt!,
            art: ZadIconArt.chat,
            line: l.familyActivityMessage(
              m.isFromZad ? 'Zad' : _nameOf(family, (f) => f.id == m.senderId),
              m.message.trim().isEmpty
                  ? l.familyChatCardMedia
                  : m.message.trim(),
            ),
            onTap: () => unawaited(showFamilyChat(context)),
          ),
      for (final c in life.chores)
        if (c.isCompleted && c.completedAt != null)
          _Event(
            at: c.completedAt!,
            art: ZadIconArt.star,
            line: l.familyActivityChoreDone(
              _nameOf(
                family,
                (f) => f.userId == c.completedBy || f.id == c.assignedTo,
              ),
              c.title,
            ),
            onTap: () => unawaited(
              showFamilySection(
                context,
                FamilySection.tasks,
                showFinancials: showFinancials,
              ),
            ),
          ),
    ]..sort((a, b) => b.at.compareTo(a.at));
    if (events.isEmpty) return const SizedBox.shrink();
    final shown = events.take(kFamilyActivityMax).toList();
    final now = DateTime.now();
    return Column(
      key: const ValueKey<String>('family-activity'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(l.familyActivityTitle, style: ZadType.titleMedium),
            ),
            TextButton(
              key: const ValueKey<String>('family-activity-all'),
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                foregroundColor: ZadWorldColors.family,
              ),
              onPressed: () => unawaited(showFamilyChat(context)),
              child: Text(l.familyActivitySeeAll),
            ),
          ],
        ),
        ZadCard(
          padding: EdgeInsets.zero,
          child: _Rows(
            children: <Widget>[
              for (final e in shown)
                _Row(
                  art: e.art,
                  label: e.line,
                  maxLines: 2,
                  value: _ago(l, now, e.at),
                  onTap: e.onTap,
                ),
            ],
          ),
        ),
      ],
    );
  }

  static String _ago(ZadL10n l, DateTime now, DateTime at) {
    final d = now.difference(at);
    if (d.inMinutes < 1) return l.familyActivityNow;
    if (d.inMinutes < 60) return l.wsAgoMinutes(d.inMinutes);
    if (d.inHours < 24) return l.wsAgoHours(d.inHours);
    return l.wsAgoDays(d.inDays);
  }
}

// ── What needs the family ─────────────────────────────────────────────────

/// Open votes, money requests awaiting this admin, and the chores still open.
/// Nothing when none of them is there.
class FamilyNeeds extends ConsumerWidget {
  /// Creates the block.
  const new({required this.isParent, required this.showFinancials, super.key});

  /// Whether the viewer decides money requests.
  final bool isParent;

  /// Whether money is shown; false limits the council to general matters.
  final bool showFinancials;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final life = ref.watch(familyLifeControllerProvider);
    final requests = isParent
        ? life.messages
              .where(
                (m) =>
                    m.type == FamilyMessageType.purchaseRequest &&
                    m.requestStatus == RequestStatus.pending,
              )
              .length
        : 0;
    final chores = life.chores.where((c) => !c.isCompleted).length;
    final votes = _openVotes(ref.watch(familyCouncilProvider).value);
    if (requests + chores + votes == 0) return const SizedBox.shrink();
    return Column(
      key: const ValueKey<String>('family-needs'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(l.familyNeedsTitle, style: ZadType.titleMedium),
        const SizedBox(height: ZadSpacing.sm),
        ZadCard(
          padding: EdgeInsets.zero,
          child: _Rows(
            children: <Widget>[
              if (requests > 0)
                _Row(
                  key: const ValueKey<String>('needs-requests'),
                  art: ZadIconArt.coin,
                  label: l.familyWorldRequests(requests),
                  maxLines: 2,
                  onTap: () => unawaited(showFamilyChat(context)),
                ),
              if (votes > 0)
                _Row(
                  key: const ValueKey<String>('needs-votes'),
                  art: ZadIconArt.family,
                  label: l.familyNeedsVotes(votes),
                  maxLines: 2,
                  onTap: () => _openCouncil(context, l, showFinancials),
                ),
              if (chores > 0)
                _Row(
                  key: const ValueKey<String>('needs-chores'),
                  art: ZadIconArt.tasks,
                  label: l.familyWorldChores(chores),
                  maxLines: 2,
                  onTap: () => unawaited(
                    showFamilySection(
                      context,
                      FamilySection.tasks,
                      showFinancials: showFinancials,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  int _openVotes(CouncilState? state) {
    if (state == null || !state.enabled || !state.inFamily) return 0;
    return state.sessions
        .where(
          (s) =>
              s.status == 'open' && (showFinancials || s.domain == 'general'),
        )
        .length;
  }
}

void _openCouncil(BuildContext context, ZadL10n l, bool showFinancials) =>
    unawaited(
      showFamilyCardPage(
        context,
        title: l.councilTitle,
        card: FamilyCouncilCard(generalOnly: !showFinancials),
      ),
    );

// ── Every other place, once ───────────────────────────────────────────────

/// The grouped list. A row is drawn only when the place behind it would draw
/// something for this viewer (the same conditions the old cards used).
class FamilyPlaces extends ConsumerWidget {
  /// Creates the list.
  const new({
    required this.family,
    required this.me,
    required this.isParent,
    required this.showFinancials,
    super.key,
  });

  /// The family.
  final Family family;

  /// The viewer's member row.
  final FamilyMember? me;

  /// Whether the viewer is a parent (an admin, not in kids mode).
  final bool isParent;

  /// Whether money is shown.
  final bool showFinancials;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final life = ref.watch(familyLifeControllerProvider);
    final home = ref.watch(familyHomeProvider).value;
    final real = showFinancials
        ? ref.watch(familyMoneyViewProvider).value
        : null;
    final stock = ref.watch(familyStockProvider).value;
    final presence = showFinancials
        ? ref.watch(presenceViewProvider).value
        : null;
    final links = showFinancials ? ref.watch(familyLinksProvider).value : null;
    final custody = showFinancials
        ? ref.watch(familyCustodyProvider).value
        : null;
    final council = ref.watch(familyCouncilProvider).value;
    final unread = me == null
        ? 0
        : ref.watch(
            familyChatUnreadProvider((me: me!.id, familyId: family.id)),
          );
    final mine = me == null
        ? 0
        : life.chores
              .where((c) => !c.isCompleted && c.assignedTo == me!.id)
              .length;

    VoidCallback? world(ZadWorld w) {
      final open = ZadScreens.worldScreen(w);
      return open == null ? null : () => unawaited(open(context));
    }

    void section(FamilySection s) => unawaited(
      showFamilySection(context, s, showFinancials: showFinancials),
    );

    void page(String title, Widget card) =>
        unawaited(showFamilyCardPage(context, title: title, card: card));

    final medicines = home?.numbers['medicines_visible'];
    final budget = home?.numbers['budget_total'];
    final openMedicines = world(ZadWorld.ph);
    final openBudget = world(ZadWorld.budget);

    final groups = <(String, List<Widget>)>[
      (
        l.familyGroupDaily,
        <Widget>[
          if (me != null)
            _Row(
              key: const ValueKey<String>('place-chat'),
              art: ZadIconArt.chat,
              label: l.familyChatCardTitle,
              badge: unread,
              onTap: () => unawaited(showFamilyChat(context)),
            ),
          _Row(
            key: const ValueKey<String>('place-tasks'),
            art: FamilySection.tasks.art,
            label: FamilySection.tasks.label(l),
            badge: mine,
            onTap: () => section(FamilySection.tasks),
          ),
          _Row(
            key: const ValueKey<String>('place-groceries'),
            art: FamilySection.groceries.art,
            label: FamilySection.groceries.label(l),
            onTap: () => section(FamilySection.groceries),
          ),
          _Row(
            key: const ValueKey<String>('place-members'),
            art: FamilySection.members.art,
            label: FamilySection.members.label(l),
            onTap: () => section(FamilySection.members),
          ),
        ],
      ),
      (
        l.familyGroupHome,
        <Widget>[
          if (stock != null)
            _Row(
              key: const ValueKey<String>('place-stock'),
              art: ZadIconArt.pantry,
              label: l.familyStockTitle,
              onTap: () => page(l.familyStockTitle, const FamilyStockCard()),
            ),
          if (medicines != null && openMedicines != null)
            _Row(
              key: const ValueKey<String>('place-medicines'),
              art: ZadIconArt.pill,
              label: l.familyLoungeMedicines,
              value: NumberFormat('#,##0', 'en').format(medicines),
              onTap: openMedicines,
            ),
          if (presence != null && presence.eligible)
            _Row(
              key: const ValueKey<String>('place-presence'),
              art: ZadIconArt.house,
              label: l.presenceTitle,
              onTap: () => page(l.presenceTitle, const FamilyPresenceCard()),
            ),
          if (links != null && (links.canManage || links.links.isNotEmpty))
            _Row(
              key: const ValueKey<String>('place-links'),
              art: ZadIconArt.family,
              label: l.familyLinksTitle,
              onTap: () =>
                  page(l.familyLinksTitle, const FamilyHomeLinksCard()),
            ),
          if (custody != null &&
              ((custody.canManage && custody.links.isNotEmpty) ||
                  custody.children.isNotEmpty))
            _Row(
              key: const ValueKey<String>('place-custody'),
              art: ZadIconArt.school,
              label: l.custodyTitle,
              onTap: () => page(l.custodyTitle, const FamilyCustodyCard()),
            ),
        ],
      ),
      (
        l.familyGroupMoney,
        <Widget>[
          if (isParent)
            _Row(
              key: const ValueKey<String>('place-kids'),
              art: FamilySection.kids.art,
              label: FamilySection.kids.label(l),
              onTap: () => section(FamilySection.kids),
            ),
          if (isParent)
            _Row(
              key: const ValueKey<String>('place-goals'),
              art: FamilySection.goals.art,
              label: FamilySection.goals.label(l),
              onTap: () => section(FamilySection.goals),
            ),
          if (showFinancials && budget != null && openBudget != null)
            _Row(
              key: const ValueKey<String>('place-budget'),
              art: ZadIconArt.coin,
              label: real == null
                  ? l.familyLoungeBudget
                  : l.familyLoungeRealAvailable,
              value: real == null
                  ? familyMoney(budget, familyCurrency(ref))
                  : l.familyLoungeReservedValue(
                      familyMoney(
                        real.available,
                        currencyLabel(
                          real.currency,
                          arabic: context.l10n.localeName.startsWith('ar'),
                        ),
                      ),
                      familyMoney(
                        real.reserved,
                        currencyLabel(
                          real.currency,
                          arabic: context.l10n.localeName.startsWith('ar'),
                        ),
                      ),
                    ),
              onTap: openBudget,
            ),
          if (showFinancials) ...<Widget>[
            _Row(
              key: const ValueKey<String>('place-savings'),
              art: ZadIconArt.jar,
              label: l.familyToolSavings,
              onTap: () =>
                  unawaited(ZadScreens.showFamilySavingsScreen(context)),
            ),
            _Row(
              key: const ValueKey<String>('place-achievements'),
              art: ZadIconArt.trophy,
              label: l.familyToolAchievements,
              onTap: () =>
                  unawaited(ZadScreens.showAchievementsScreen(context)),
            ),
            _Row(
              key: const ValueKey<String>('place-tasbiha'),
              art: ZadIconArt.beads,
              label: l.familyToolTasbiha,
              onTap: () => unawaited(ZadScreens.showTasbihaScreen(context)),
            ),
          ],
          if (isParent)
            _Row(
              key: const ValueKey<String>('place-report'),
              art: ZadIconArt.chart,
              label: l.familyReportTile,
              onTap: () => unawaited(shareFamilyReport(ref, family)),
            ),
        ],
      ),
      (
        l.familyGroupManage,
        <Widget>[
          if (council != null && council.enabled && council.inFamily)
            _Row(
              key: const ValueKey<String>('place-council'),
              art: ZadIconArt.family,
              label: l.councilTitle,
              onTap: () => _openCouncil(context, l, showFinancials),
            ),
          if (showFinancials && isParent)
            _Row(
              key: const ValueKey<String>('place-staff'),
              art: ZadIconArt.car,
              label: l.staffAdminTitle,
              onTap: () =>
                  page(l.staffAdminTitle, StaffCard(familyId: family.id)),
            ),
        ],
      ),
    ];

    return Column(
      key: const ValueKey<String>('family-places'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(l.familySectionsTitle, style: ZadType.titleMedium),
        for (final (title, rows) in groups)
          if (rows.isNotEmpty) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(
                top: ZadSpacing.lg,
                bottom: ZadSpacing.xs,
              ),
              child: Text(
                title,
                style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
              ),
            ),
            ZadCard(
              padding: EdgeInsets.zero,
              child: _Rows(children: rows),
            ),
          ],
      ],
    );
  }
}

// ── Rows ──────────────────────────────────────────────────────────────────

/// Rows with a hairline between them, clipped to the card's corners.
class _Rows extends StatelessWidget {
  const new({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(ZadRadii.card),
    child: Column(
      children: <Widget>[
        for (final (i, c) in children.indexed) ...<Widget>[
          if (i > 0)
            const Divider(
              height: 0.5,
              thickness: 0.5,
              indent: 56,
              color: ZadColors.hairline,
            ),
          c,
        ],
      ],
    ),
  );
}

/// One row: drawing, words, a value, a count only when something waits.
class _Row extends StatelessWidget {
  const new({
    required this.art,
    required this.label,
    required this.onTap,
    this.value,
    this.badge = 0,
    this.maxLines = 1,
    super.key,
  });

  final ZadIconArt art;
  final String label;
  final String? value;
  final int badge;
  final int maxLines;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZadSpacing.md,
          vertical: ZadSpacing.xs,
        ),
        child: Row(
          children: <Widget>[
            ZadArt.icon(art, size: 28),
            const SizedBox(width: ZadSpacing.md),
            Expanded(
              child: Text(
                label,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                style: ZadType.bodyLarge,
              ),
            ),
            if (value != null) ...<Widget>[
              const SizedBox(width: ZadSpacing.sm),
              Flexible(
                child: Text(
                  value!,
                  textAlign: TextAlign.end,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ZadType.labelMedium.copyWith(
                    color: ZadColors.inkMuted,
                  ),
                ),
              ),
            ],
            if (badge > 0) ...<Widget>[
              const SizedBox(width: ZadSpacing.sm),
              Container(
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                padding: const EdgeInsets.symmetric(horizontal: 7),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ZadWorldColors.family,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  badge > 99 ? '99+' : '$badge',
                  style: ZadType.labelMedium.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
            const SizedBox(width: ZadSpacing.xs),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: ZadColors.inkMuted,
            ),
          ],
        ),
      ),
    ),
  );
}
