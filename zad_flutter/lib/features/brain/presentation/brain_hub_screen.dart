/// عقل زاد: ONE dark world. The painted night scene with the companion on
/// top, the living map of what Zad knows under it (drag it, pick an area with
/// the chips), then calm cards into the staff's notes, memory, the network,
/// the full-screen map, the action log (undo) and the brain's health.
///
/// The map used to be its own screen and the hub a list of six cards; they
/// are one page now. The full-screen map stays one tap away.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import 'package:zad/features/brain/presentation/knowledge_map_screen.dart';
import 'package:zad/features/brain/presentation/memory_graph_screen.dart';
import 'package:zad/features/brain/presentation/memory_screen.dart';
import 'package:zad/features/brain/presentation/staff_screen.dart';
import 'package:zad/features/brain/presentation/stock_signals_screen.dart';
import 'package:zad/features/brain/presentation/track_record_screen.dart';
import 'package:zad/shared/ads/presentation/ad_slots.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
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
    final entries = <_Entry>[
      // The family is its own page, reached from inside the brain (item 55).
      _Entry(
        ZadIcons.family,
        l.worldLabelFamily,
        l.brainCardFamilyBody,
        ZadScreens.showFamilyScreen,
      ),
      _Entry(
        ZadIcons.onPace,
        l.brainCardAnalysisTitle,
        l.brainCardAnalysisBody,
        ZadScreens.showIntelligenceScreen,
      ),
      _Entry(
        ZadIcons.assistant,
        l.brainCardStaffTitle,
        l.brainCardStaffBody,
        showStaffScreen,
      ),
      _Entry(
        ZadIcons.memory,
        l.brainCardMemoryTitle,
        l.brainCardMemoryBody,
        showMemoryScreen,
      ),
      _Entry(
        ZadIcons.knowledgeMap,
        l.brainCardMapTitle,
        l.brainCardMapBody,
        ZadScreens.showKnowledgeMap,
      ),
      _Entry(
        ZadIcons.actionLog,
        l.brainCardLogTitle,
        l.brainCardLogBody,
        showAgentActionLog,
      ),
      _Entry(
        ZadIcons.lab,
        l.brainLabCardTitle,
        l.brainLabCardBody,
        showBrainLab,
      ),
      _Entry(
        ZadIcons.inventory,
        l.stockSignalsCardTitle,
        l.stockSignalsCardBody,
        showStockSignals,
      ),
      _Entry(
        ZadIcons.onPace,
        l.trackRecordCardTitle,
        l.trackRecordCardBody,
        showTrackRecord,
      ),
      _Entry(
        ZadIcons.memoryGraph,
        l.brainCardGraphTitle,
        l.brainCardGraphBody,
        showMemoryGraph,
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
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(
                ZadSpacing.gutter,
                ZadSpacing.md,
                ZadSpacing.gutter,
                0,
              ),
              sliver: SliverToBoxAdapter(child: BrainStatusCard()),
            ),
            // What زاد sees today, each line with its «ليه؟».
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(
                ZadSpacing.gutter,
                ZadSpacing.lg,
                ZadSpacing.gutter,
                0,
              ),
              sliver: SliverToBoxAdapter(child: DailyBriefCard()),
            ),
            // E27d: added to the page, same world. What Zad learned this week
            // and what it decided, each with the server's undo.
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(
                ZadSpacing.gutter,
                ZadSpacing.lg,
                ZadSpacing.gutter,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: BrainWeekCard(kind: BrainWeekKind.learned),
              ),
            ),
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(
                ZadSpacing.gutter,
                ZadSpacing.md,
                ZadSpacing.gutter,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: BrainWeekCard(kind: BrainWeekKind.decisions),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                ZadSpacing.gutter,
                ZadSpacing.lg,
                ZadSpacing.gutter,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: Text(
                  l.brainCardsTitle,
                  style: ZadType.titleMedium.copyWith(
                    color: ZadWorldTone.dark.ink,
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                ZadSpacing.gutter,
                ZadSpacing.sm,
                ZadSpacing.gutter,
                0,
              ),
              sliver: SliverList.separated(
                itemCount: entries.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: ZadSpacing.md),
                itemBuilder: (context, i) =>
                    withAdAfter(i, _EntryCard(entry: entries[i])),
              ),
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

class _EntryCard extends StatelessWidget {
  const new({required this.entry});

  final _Entry entry;

  @override
  Widget build(BuildContext context) => ZadWorldCard(
    onTap: () => entry.open(context),
    child: Row(
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            color: ZadWorldColors.darkGlow.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Padding(
            padding: const EdgeInsets.all(ZadSpacing.md),
            child: Icon(entry.icon, color: ZadWorldColors.darkGlow, size: 22),
          ),
        ),
        const SizedBox(width: ZadSpacing.lg),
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
              const SizedBox(height: ZadSpacing.xs),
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
