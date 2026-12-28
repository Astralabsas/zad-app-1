/// خريطة زاد, the brain map: the companion at the centre of a dark grid and
/// one glowing node per area of the customer's life (see `BrainMapStage`); a
/// tapped area opens its panel (the budget's figures, or the area's items
/// with «فتح الشاشة» and «اسأل زاد»).
///
/// The brain hub embeds [KnowledgeMapBody]; [KnowledgeMapScreen] is the full
/// screen, with the people-and-places graph as its second tab.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_kotlin_surfaces.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_extended_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_palette.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/features/brain/application/brain_member_nodes.dart';
import 'package:zad/features/brain/application/knowledge_map_controller.dart';
import 'package:zad/features/brain/domain/knowledge_map.dart';
import 'package:zad/features/brain/presentation/brain_map_stage.dart';
import 'package:zad/features/brain/presentation/brain_map_style.dart';
import 'package:zad/features/brain/presentation/memory_graph_view.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/world_tone.dart';

const Color _bg = ZadPalette.sciFiBg;
const Color _text = ZadPalette.sciFiTextPrimary;
const Color _textDim = ZadPalette.sciFiTextSecondary;

/// Kotlin's `catBankingIcon`, the budget panel's colour.
const Color _banking = Color(0xFF3B82F6);

String _money(double v, String? currency) =>
    '${formatMoney(v, currency)} ${currency ?? ''}'.trim();

/// What the map draws: its areas and the family under them, and nothing while
/// it shows its empty state.
int drawnNodeCount(KnowledgeMap map, int members) =>
    map.isBlank ? 0 : map.domains.length + members;

/// Opens the map.
Future<void> showKnowledgeMap(BuildContext context) => Navigator.of(context)
    .push<void>(
      MaterialPageRoute<void>(builder: (_) => const KnowledgeMapScreen()),
    );

/// Kotlin's domain labels; Arabic when no [l] is given.
String mapDomainLabel(MapDomainKey key, [ZadL10n? l]) {
  final t = l ?? zadL10nArabic;
  return switch (key) {
    MapDomainKey.budget => t.brMapBudget,
    MapDomainKey.obligations => t.brMapObligations,
    MapDomainKey.subscriptions => t.brMapSubscriptions,
    MapDomainKey.debts => t.brMapDebts,
    MapDomainKey.pantry => t.brMapPantry,
    MapDomainKey.shopping => t.brMapShopping,
    MapDomainKey.pharmacy => t.brMapPharmacy,
    MapDomainKey.maintenance => t.brMapMaintenance,
  };
}

IconData _icon(MapDomainKey key) => switch (key) {
  MapDomainKey.budget => Icons.account_balance_wallet,
  MapDomainKey.obligations => Icons.event_repeat,
  MapDomainKey.subscriptions => Icons.subscriptions,
  MapDomainKey.debts => Icons.credit_card,
  MapDomainKey.pantry => Icons.inventory_2,
  MapDomainKey.shopping => Icons.shopping_cart,
  MapDomainKey.pharmacy => Icons.local_pharmacy,
  MapDomainKey.maintenance => Icons.build,
};

/// The one map screen: the areas of the customer's life with the family,
/// and the people, places and notes زاد knows, with the export.
class KnowledgeMapScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final light = Theme.of(context);
    return Theme(
      data: zadDarkControls(light),
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: ZadWorldColors.darkBottom,
          appBar: AppBar(
            backgroundColor: ZadWorldColors.darkTop,
            foregroundColor: _text,
            systemOverlayStyle: SystemUiOverlayStyle.light,
            title: Text(
              l.brainCardMapTitle,
              style: ZadType.titleMedium.copyWith(
                fontWeight: FontWeight.bold,
                color: _text,
              ),
            ),
            actions: const <Widget>[MemoryGraphExportButton()],
            bottom: TabBar(
              labelColor: _text,
              unselectedLabelColor: _textDim,
              tabs: <Widget>[
                Tab(text: l.brainMapTabSections),
                Tab(text: l.brainMapTabNetwork),
              ],
            ),
          ),
          body: SafeArea(
            child: TabBarView(
              // The map and the graph are dragged sideways themselves.
              physics: const NeverScrollableScrollPhysics(),
              children: <Widget>[
                const Column(
                  children: <Widget>[
                    Expanded(child: KnowledgeMapBody()),
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: BrainMapLegend(),
                    ),
                  ],
                ),
                ColoredBox(
                  color: ZadColors.surface,
                  child: Theme(data: light, child: const MemoryGraphView()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The map itself — filter chips, the stage of areas (or an area's panel) —
/// in whatever height it is given.
class KnowledgeMapBody extends ConsumerStatefulWidget {
  /// Creates the body.
  const new({super.key});

  @override
  ConsumerState<KnowledgeMapBody> createState() => _KnowledgeMapBodyState();
}

class _KnowledgeMapBodyState extends ConsumerState<KnowledgeMapBody> {
  MapDomainKey? _selected;

  @override
  void initState() {
    super.initState();
    unawaited(
      Future<void>.microtask(
        () => mounted
            ? ref.read(knowledgeMapControllerProvider.notifier).refresh()
            : null,
      ),
    );
  }

  /// Kotlin's `askZadAbout`: the question in زاد's composer, the customer
  /// sends it.
  void _ask(String label) {
    ref.read(chatPrefillProvider.notifier).offer(context.l10n.brAskMore(label));
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => ZadSlots.chatScreen()),
    );
  }

  /// Kotlin's `kmDomainRoutes`.
  VoidCallback? _opener(MapDomainKey key) => switch (key) {
    MapDomainKey.budget => () => unawaited(
      ZadScreens.showFinancesScreen(context),
    ),
    MapDomainKey.obligations => () => unawaited(
      ZadScreens.showFinancesScreen(context, initialTab: 1),
    ),
    MapDomainKey.subscriptions => () => unawaited(
      ZadScreens.showSubscriptionsScreen(context),
    ),
    MapDomainKey.debts => () => unawaited(
      ZadScreens.showFinancesScreen(context, initialTab: 2),
    ),
    MapDomainKey.pantry => () => unawaited(
      ZadScreens.showHouseholdSection(context, HouseholdSection.pantry),
    ),
    MapDomainKey.shopping => () => unawaited(
      ZadScreens.showHouseholdSection(context, HouseholdSection.shopping),
    ),
    MapDomainKey.pharmacy => () => unawaited(
      ZadScreens.showHouseholdSection(context, HouseholdSection.pharmacy),
    ),
    MapDomainKey.maintenance => () => unawaited(
      ZadScreens.showMaintenanceScreen(context),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final view = ref.watch(knowledgeMapControllerProvider);
    final members = ref.watch(brainMemberNodesProvider);
    final map = view.map;
    final selected = _selected == null ? null : map.domain(_selected!);
    final inputs = map.inputs;
    final nothingYet = map.isBlank;

    return PopScope(
      canPop: _selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _selected = null);
      },
      child: Column(
        children: <Widget>[
          if (selected != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      mapDomainLabel(selected.key, l),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ZadType.titleSmall.copyWith(
                        fontWeight: FontWeight.bold,
                        color: mapDomainColor(selected),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _selected = null),
                    borderRadius: BorderRadius.circular(8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      child: Center(
                        child: Text(
                          '×',
                          style: ZadType.titleMedium.copyWith(
                            color: mapDomainColor(selected),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: nothingYet
                ? ZadEmptyState(
                    icon: ZadIcons.knowledgeMap,
                    title: l.brainNetworkEmptyTitle,
                    message: l.brainNetworkEmptyMessage,
                  )
                : AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : ZadDuration.enter,
                    switchInCurve: ZadCurves.standard,
                    switchOutCurve: ZadCurves.exit,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.92,
                          end: 1,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: switch (selected) {
                      null => BrainMapStage(
                        key: const ValueKey<String>('stage'),
                        map: map,
                        label: (k) => mapDomainLabel(k, l),
                        onSelect: (k) => setState(() => _selected = k),
                        members: members,
                        onSelectMember: (_) =>
                            unawaited(ZadScreens.showFamilyScreen(context)),
                      ),
                      MapDomain(key: MapDomainKey.budget) => _BudgetPanel(
                        key: const ValueKey<String>('budget'),
                        inputs: inputs,
                        currency: currencyLabel(
                          view.currency ?? '',
                          arabic: context.l10n.localeName.startsWith('ar'),
                        ),
                        onAsk: () =>
                            _ask(mapDomainLabel(MapDomainKey.budget, l)),
                      ),
                      final d => _ItemRing(
                        key: ValueKey<MapDomainKey>(d.key),
                        domain: d,
                        onOpen: _opener(d.key),
                        onAsk: () => _ask(mapDomainLabel(d.key, l)),
                        onAskItem: _ask,
                      ),
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// What the lines of the map mean.
class BrainMapLegend extends StatelessWidget {
  /// Creates the legend.
  const new({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 6,
    children: <Widget>[
      _LegendDot(
        color: _textDim,
        dashed: false,
        label: context.l10n.brLegendSolid,
      ),
      _LegendDot(
        color: _textDim,
        dashed: true,
        label: context.l10n.brLegendDashed,
      ),
      _LegendDot(
        color: context.zadExt.primaryLight,
        dashed: false,
        label: context.l10n.brLegendLive,
      ),
    ],
  );
}

class _LegendDot extends StatelessWidget {
  const new({required this.color, required this.dashed, required this.label});

  final Color color;
  final bool dashed;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Container(
        width: 18,
        height: 2,
        color: color.withValues(alpha: dashed ? 0.4 : 0.8),
      ),
      const SizedBox(width: 6),
      // Flexible, so a label wider than the legend wraps instead of running
      // off the screen (39px over on a 360dp phone at 1.3× text).
      Flexible(
        child: Text(label, style: ZadType.labelSmall.copyWith(color: _textDim)),
      ),
    ],
  );
}

/// Kotlin's `DomainActionButton`.
class _ActionButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(label),
        ],
      ),
    ),
  );
}

/// Kotlin's `BudgetDomainPanel`.
class _BudgetPanel extends StatelessWidget {
  const new({
    required this.inputs,
    required this.currency,
    required this.onAsk,
    super.key,
  });

  final MapInputs inputs;
  final String? currency;
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(label, style: ZadType.bodyMedium.copyWith(color: _textDim)),
          Text(
            value,
            style: ZadType.bodyMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: _text,
            ),
          ),
        ],
      ),
    );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _banking.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _banking.withValues(alpha: 0.5)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.account_balance_wallet,
                color: _banking,
                size: 40,
              ),
              const SizedBox(height: 12),
              row(
                context.l10n.brMapBudget,
                _money(inputs.limit ?? 0, currency),
              ),
              row(context.l10n.brReserved, _money(inputs.committed, currency)),
              row(
                context.l10n.brAvailable,
                inputs.available == null
                    ? '—'
                    : _money(inputs.available!, currency),
              ),
              const SizedBox(height: 16),
              _ActionButton(
                icon: Icons.chat,
                label: context.l10n.navFourAskZad,
                color: _banking,
                onTap: onAsk,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kotlin's `ItemRing`.
class _ItemRing extends StatelessWidget {
  const new({
    required this.domain,
    required this.onOpen,
    required this.onAsk,
    required this.onAskItem,
    super.key,
  });

  final MapDomain domain;
  final VoidCallback? onOpen;
  final VoidCallback onAsk;
  final ValueChanged<String> onAskItem;

  @override
  Widget build(BuildContext context) {
    final c = mapDomainColor(domain);
    final still = MediaQuery.disableAnimationsOf(context);
    if (domain.items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: KtEmptyState(
          icon: _icon(domain.key),
          title: context.l10n.brNoItemsHere,
        ),
      );
    }
    return CustomScrollView(
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                child: Icon(_icon(domain.key), color: Colors.white, size: 30),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: <Widget>[
                if (onOpen != null) ...<Widget>[
                  _ActionButton(
                    icon: Icons.open_in_new,
                    label: context.l10n.brOpenScreen,
                    color: c,
                    onTap: onOpen!,
                  ),
                  const SizedBox(width: 12),
                ],
                _ActionButton(
                  icon: Icons.chat,
                  label: context.l10n.navFourAskZad,
                  color: c,
                  onTap: onAsk,
                ),
              ],
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 12,
              mainAxisSpacing: 16,
              mainAxisExtent: 92,
            ),
            itemCount: domain.items.length,
            itemBuilder: (_, i) {
              final item = domain.items[i];
              final node = ZadPressable(
                onPressed: () => onAskItem(item.label),
                semanticLabel: item.label,
                child: Column(
                  children: <Widget>[
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _bg,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: c.withValues(alpha: 0.7),
                          width: 1.5,
                        ),
                      ),
                      child: Icon(Icons.circle, size: 8, color: c),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: ZadType.labelSmall.copyWith(
                        fontWeight: FontWeight.w600,
                        color: _text,
                      ),
                    ),
                    Text(
                      item.detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: ZadType.labelSmall.copyWith(color: _textDim),
                    ),
                  ],
                ),
              );
              if (still) return node;
              return node
                  .animate(delay: ZadDuration.press * math.min(i, 8) * 0.25)
                  .fadeIn(duration: ZadDuration.quick)
                  .scaleXY(
                    begin: 0.7,
                    end: 1,
                    duration: ZadDuration.enter,
                    curve: ZadCurves.springy,
                  );
            },
          ),
        ),
      ],
    );
  }
}
