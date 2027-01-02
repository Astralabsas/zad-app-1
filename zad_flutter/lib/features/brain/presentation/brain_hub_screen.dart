/// عقل زاد: ONE dark world. The living map of what Zad knows on top (drag
/// it, pick an area with the chips), then today's brief and the month, then
/// two groups: what Zad did and why (the week's lessons and decisions, each
/// with its undo, and the doors to the log, the track record and the morning
/// round), and what Zad knows about you. How Zad is connected closes the page.
///
/// The owner's review (2027-01-02) dropped the doors that repeated the app:
/// the family has its own tab, and the full-screen map is a door inside
/// «زاد عارف عني إيه» while this page already opens on the map.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_icon_chip.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_palette.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/application/brain_member_nodes.dart';
import 'package:zad/features/brain/application/knowledge_map_controller.dart';
import 'package:zad/features/brain/presentation/agent_action_log_screen.dart';
import 'package:zad/features/brain/presentation/brain_lab_screen.dart';
import 'package:zad/features/brain/presentation/brain_map_stage.dart'
    show kBrainMemberBand;
import 'package:zad/features/brain/presentation/brain_status_card.dart';
import 'package:zad/features/brain/presentation/brain_week_cards.dart';
import 'package:zad/features/brain/presentation/daily_brief_card.dart';
import 'package:zad/features/brain/presentation/day_plan_card.dart';
import 'package:zad/features/brain/presentation/knowledge_map_screen.dart';
import 'package:zad/features/brain/presentation/memory_screen.dart';
import 'package:zad/features/brain/presentation/staff_screen.dart';
import 'package:zad/features/brain/presentation/stock_signals_screen.dart';
import 'package:zad/features/brain/presentation/track_record_screen.dart';
import 'package:zad/shared/ads/presentation/ad_slots.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/world_tone.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the hub.
Future<void> showBrainHub(BuildContext context) => Navigator.of(
  context,
).push<void>(MaterialPageRoute<void>(builder: (_) => const BrainHubScreen()));

/// The brain world.
class BrainHubScreen extends ConsumerWidget {
  /// Creates the hub.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final nodes = drawnNodeCount(
      ref.watch(knowledgeMapControllerProvider).map,
      ref.watch(brainMemberNodesProvider).length,
    );
    final groups = <(String, List<Widget>, List<_Entry>)>[
      (
        l.brainGroupWork,
        // E27d: what Zad learned this week and what it decided, each with
        // the server's undo, above the doors to the full record.
        const <Widget>[
          BrainWeekCard(kind: BrainWeekKind.learned),
          BrainWeekCard(kind: BrainWeekKind.decisions),
        ],
        <_Entry>[
          _Entry(
            ZadIcons.actionLog,
            l.brainCardLogTitle,
            l.brainCardLogBody,
            showAgentActionLog,
          ),
          _Entry(
            Icons.fact_check_outlined,
            l.trackRecordCardTitle,
            l.trackRecordCardBody,
            showTrackRecord,
          ),
          _Entry(
            ZadIcons.assistant,
            l.brainCardStaffTitle,
            l.brainCardStaffBody,
            showStaffScreen,
          ),
        ],
      ),
      (
        l.brainGroupKnows,
        const <Widget>[],
        <_Entry>[
          _Entry(
            ZadIcons.memory,
            l.brainCardMemoryTitle,
            l.brainCardMemoryBody,
            showMemoryScreen,
          ),
          _Entry(
            ZadIcons.inventory,
            l.stockSignalsCardTitle,
            l.stockSignalsCardBody,
            showStockSignals,
          ),
          _Entry(
            ZadIcons.lab,
            l.brainLabCardTitle,
            l.brainLabCardBody,
            showBrainLab,
          ),
        ],
      ),
    ];

    // The route is a world with no app bar; the Scaffold is the Material the
    // chips and cards splash on. AnnotatedRegion keeps the status bar clock
    // and battery readable on the dark emerald canvas.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: ZadTheme.overlayStyleFor(Brightness.dark),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ZadWorldScaffold(
          world: ZadWorld.brain,
          tone: ZadWorldTone.dark,
          eyebrow: l.brainWorldEyebrow(nodes),
          title: l.worldLabelBrain,
          stateLine: l.brainWorldState,
          stage: const Padding(
            padding: EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
            child: _Stage(),
          ),
          slivers: <Widget>[
            // What زاد sees today, each line with its «ليه؟», then the month.
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(
                ZadSpacing.gutter,
                ZadSpacing.md,
                ZadSpacing.gutter,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  children: <Widget>[DailyBriefCard(), DayPlanCardView()],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                ZadSpacing.gutter,
                ZadSpacing.lg,
                ZadSpacing.gutter,
                0,
              ),
              sliver: SliverToBoxAdapter(child: ZadSlots.analysisPreviewCard()),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZadSpacing.gutter,
              ),
              sliver: SliverList.builder(
                itemCount: groups.length,
                // Two ads, as the three groups had: after the first group and
                // after the second (the third item, then the ninth).
                itemBuilder: (context, i) => withAdAfter(
                  i * 6 + 2,
                  _Group(
                    title: groups[i].$1,
                    leading: groups[i].$2,
                    entries: groups[i].$3,
                  ),
                ),
              ),
            ),
            // Connected, the permissions and the allowance: the page's footer.
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(
                ZadSpacing.gutter,
                ZadSpacing.xl,
                ZadSpacing.gutter,
                0,
              ),
              sliver: SliverToBoxAdapter(child: BrainStatusCard()),
            ),
          ],
        ),
      ),
    );
  }
}

/// The map: the whole first screen under the title.
class _Stage extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The family's band under the areas (E27d) adds its own height.
    final band = ref.watch(brainMemberNodesProvider).isEmpty
        ? 0.0
        : kBrainMemberBand;
    return ClipRRect(
      borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
      child: DecoratedBox(
        decoration: const BoxDecoration(color: ZadPalette.sciFiBg),
        child: SizedBox(
          height: (MediaQuery.sizeOf(context).height < 700 ? 440 : 520) + band,
          child: const KnowledgeMapBody(),
        ),
      ),
    );
  }
}

class _Entry {
  const new(this.icon, this.title, this.subtitle, this.open);

  final IconData icon;
  final String title;
  final String subtitle;
  final Future<void> Function(BuildContext) open;
}

/// A heading, the cards that lead it, and one card with its doors.
class _Group extends StatelessWidget {
  const new({
    required this.title,
    required this.leading,
    required this.entries,
  });

  final String title;
  final List<Widget> leading;
  final List<_Entry> entries;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Padding(
        padding: const EdgeInsets.only(
          top: ZadSpacing.xl,
          bottom: ZadSpacing.sm,
        ),
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: ZadType.titleMedium.copyWith(color: ZadWorldTone.dark.ink),
          ),
        ),
      ),
      for (final card in leading) ...<Widget>[
        card,
        const SizedBox(height: ZadSpacing.md),
      ],
      ZadWorldCard(
        child: Column(
          children: <Widget>[
            for (final (i, e) in entries.indexed) ...<Widget>[
              if (i > 0)
                Divider(
                  height: ZadSpacing.lg,
                  color: ZadWorldTone.dark.outline,
                ),
              _EntryRow(entry: e),
            ],
          ],
        ),
      ),
    ],
  );
}

class _EntryRow extends StatelessWidget {
  const new({required this.entry});

  final _Entry entry;

  @override
  Widget build(BuildContext context) => ZadPressable(
    onPressed: () => entry.open(context),
    child: Row(
      children: <Widget>[
        ZadIconChip(icon: entry.icon, tint: ZadWorldColors.darkGlow, size: 44),
        const SizedBox(width: ZadSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                entry.title,
                style: ZadType.titleSmall.copyWith(
                  color: ZadWorldTone.dark.ink,
                ),
              ),
              Text(
                entry.subtitle,
                style: ZadType.bodySmall.copyWith(
                  color: ZadWorldTone.dark.inkMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: ZadSpacing.sm),
        Icon(ZadIcons.forward, size: 18, color: ZadWorldTone.dark.inkMuted),
      ],
    ),
  );
}
