/// أرقام البيت (E15): the numbers the server computes about the house, shown
/// with their source — the stock status ("running out / still there / out",
/// needed vs impulse), medicine by dose, the day's trends, where short items
/// are likely in stock, risen prices, and bills against the same month last
/// year. Every figure is the server's (`stock_signals`); the only write is the
/// customer's tap on "add to the list", recorded so it can be taken back.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/design/tokens/zad_palette.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/features/brain/application/agent_actions_controller.dart';
import 'package:zad/features/brain/data/agent_actions_repository.dart';
import 'package:zad/features/brain/data/stock_signals_remote.dart';
import 'package:zad/features/brain/domain/agent_action.dart';
import 'package:zad/features/brain/domain/stock_signals.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/domain/orb_occasion.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/world_tone.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the page.
Future<void> showStockSignals(BuildContext context) => Navigator.of(context)
    .push<void>(
      MaterialPageRoute<void>(builder: (_) => const StockSignalsScreen()),
    );

/// The signals, read each time the page opens.
final FutureProvider<StockSignals> stockSignalsProvider =
    FutureProvider.autoDispose<StockSignals>(
      (ref) => ref.watch(stockSignalsRemoteProvider).fetch(),
    );

bool _isForbidden(Object e) => e is FunctionException && e.status == 403;

String _money(num v, String currency) =>
    '${formatMoney(v, currency)} $currency'.trim();

/// The page.
class StockSignalsScreen extends ConsumerWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final look = ref.watch(companionLookProvider) ?? const CompanionLook();
    final signals = ref.watch(stockSignalsProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.brain,
        tone: ZadWorldTone.dark,
        eyebrow: l.stockSignalsEyebrow,
        title: l.stockSignalsCardTitle,
        stateLine: l.stockSignalsState,
        stage: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
            child: DecoratedBox(
              decoration: const BoxDecoration(color: ZadPalette.sciFiBg),
              child: SizedBox(
                height: 150,
                child: Center(
                  child: SizedBox.square(
                    dimension: 96,
                    child: CompanionOrb(
                      look: look,
                      occasion: OrbOccasion.none,
                      state: CompanionState.focused,
                      animated: !MediaQuery.disableAnimationsOf(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              ZadSpacing.gutter,
              ZadSpacing.lg,
              ZadSpacing.gutter,
              ZadSpacing.xl,
            ),
            sliver: SliverToBoxAdapter(
              child: signals.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(ZadSpacing.lg),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (e, _) => _Failure(
                  forbidden: _isForbidden(e),
                  onRetry: () => ref.invalidate(stockSignalsProvider),
                ),
                data: (s) => _Body(signals: s),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Failure extends StatelessWidget {
  const new({required this.forbidden, required this.onRetry});

  final bool forbidden;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _Title(
            forbidden
                ? l.stockSignalsNotAllowedTitle
                : l.stockSignalsFailedTitle,
          ),
          const SizedBox(height: ZadSpacing.xs),
          _Muted(
            forbidden ? l.stockSignalsNotAllowedBody : l.stockSignalsFailedBody,
          ),
          if (!forbidden) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            _ActionButton(label: l.stockSignalsRetry, onPressed: onRetry),
          ],
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: ZadType.titleSmall.copyWith(color: ZadWorldTone.dark.ink),
  );
}

class _Muted extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: ZadType.bodySmall.copyWith(color: ZadWorldTone.dark.inkMuted),
  );
}

class _ActionButton extends StatelessWidget {
  const new({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 44),
        backgroundColor: ZadWorldColors.darkGlow,
        foregroundColor: ZadPalette.sciFiBg,
      ),
      onPressed: onPressed,
      child: Text(label),
    ),
  );
}

/// A tag on a row ("خلص", "ضروري").
class _Tag extends StatelessWidget {
  const new(this.text, {this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    const tone = ZadWorldTone.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: strong ? ZadWorldColors.darkGlow : Colors.transparent,
        border: Border.all(
          color: strong ? ZadWorldColors.darkGlow : tone.inkMuted,
        ),
        borderRadius: BorderRadius.circular(ZadRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZadSpacing.sm,
          vertical: ZadSpacing.xs,
        ),
        child: Text(
          text,
          style: ZadType.labelSmall.copyWith(
            color: strong ? ZadPalette.sciFiBg : tone.ink,
          ),
        ),
      ),
    );
  }
}

/// One line with its source underneath.
class _Entry extends StatelessWidget {
  const new({
    required this.title,
    this.source,
    this.tags = const <Widget>[],
    this.trailing,
  });

  final String title;
  final String? source;
  final List<Widget> tags;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    const tone = ZadWorldTone.dark;
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: ZadType.bodyMedium.copyWith(color: tone.ink),
                ),
                if (tags.isNotEmpty) ...<Widget>[
                  const SizedBox(height: ZadSpacing.xs),
                  Wrap(
                    spacing: ZadSpacing.xs,
                    runSpacing: ZadSpacing.xs,
                    children: tags,
                  ),
                ],
                if (source != null && source!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: ZadSpacing.xs),
                    child: Text(
                      source!,
                      style: ZadType.bodySmall.copyWith(color: tone.inkMuted),
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A section card: title, what the numbers are, then rows or an honest empty.
class _Section extends StatelessWidget {
  const new({
    required this.title,
    required this.body,
    required this.empty,
    required this.children,
    this.failed = false,
  });

  final String title;
  final String body;
  final String empty;
  final List<Widget> children;

  /// The channel could not be read: that is not the same as nothing to show.
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.md),
      child: ZadWorldCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _Title(title),
            const SizedBox(height: ZadSpacing.xs),
            _Muted(body),
            if (failed)
              Padding(
                padding: const EdgeInsets.only(top: ZadSpacing.sm),
                child: _Muted(l.stockSignalsChannelFailed),
              )
            else if (children.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: ZadSpacing.sm),
                child: Text(
                  empty,
                  style: ZadType.bodyMedium.copyWith(
                    color: ZadWorldTone.dark.ink,
                  ),
                ),
              )
            else
              ...children,
          ],
        ),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const new({required this.signals});

  final StockSignals signals;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  final Set<String> _onList = <String>{};
  String? _adding;

  Future<void> _add(StockSuggestion s) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _adding = s.name);
    SuggestionAdded? added;
    try {
      added = await ref.read(stockSignalsRemoteProvider).addToList(s.name);
    } on Object {
      added = null;
    }
    if (!mounted) return;
    setState(() => _adding = null);
    if (added == null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l.stockSignalsAddFailed)));
      return;
    }
    setState(() => _onList.add(s.name));
    ref.invalidate(shoppingControllerProvider);
    final repo = ref.read(agentActionsRepositoryProvider);
    final actions = ref.read(agentActionsControllerProvider.notifier);
    final id = added.actionId;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            added.already
                ? l.stockSignalsAlready(s.name)
                : l.stockSignalsAdded(s.name),
          ),
          persist: false,
          action: id == null
              ? null
              : SnackBarAction(
                  label: l.stockSignalsUndo,
                  onPressed: () =>
                      unawaited(_undo(id, s.name, l, messenger, repo, actions)),
                ),
        ),
      );
  }

  /// The page may be closed when this is tapped, so it asks nothing of `ref`
  /// or `context`.
  Future<void> _undo(
    String id,
    String name,
    ZadL10n l,
    ScaffoldMessengerState messenger,
    AgentActionsRepository repo,
    AgentActionsController actions,
  ) async {
    final outcome = await repo.undo(
      AgentAction(
        id: id,
        toolName: 'stock_suggestion_add',
        source: 'app_chat',
        status: 'applied',
        createdAt: DateTime.now().toUtc(),
        targetTable: 'zad_shopping_list',
      ),
    );
    if (!messenger.mounted) return;
    final String message;
    switch (outcome) {
      case Undone():
        if (mounted) setState(() => _onList.remove(name));
        actions.afterUndoElsewhere(outcome.table ?? 'zad_shopping_list');
        message = l.stockSignalsUndone(name);
      case UndoRefused(:final failure):
        message = failure.text(l);
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _reason(ZadL10n l, StockSuggestion s) => switch (s.reason) {
    'out' => l.stockSignalsOut,
    'soon' => l.stockSignalsSoon,
    'medicine_out' => l.stockSignalsMedOut,
    _ => l.stockSignalsMedSoon,
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = widget.signals;
    final cur = currencyLabel(
      s.currency,
      arabic: l.localeName.startsWith('ar'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Section(
          title: l.stockSignalsSugTitle,
          body: l.stockSignalsSugBody(s.suggestionBudget),
          empty: l.stockSignalsSugEmpty,
          children: <Widget>[
            for (final g in s.suggestions)
              _Entry(
                title: g.name,
                source: g.source,
                tags: <Widget>[
                  _Tag(_reason(l, g), strong: true),
                  _Tag(
                    g.essential
                        ? l.stockSignalsEssential
                        : l.stockSignalsRegular,
                  ),
                ],
                trailing: _ActionButton(
                  label: _onList.contains(g.name)
                      ? l.stockSignalsOnList
                      : l.stockSignalsSugAdd,
                  onPressed: _onList.contains(g.name) || _adding != null
                      ? null
                      : () => unawaited(_add(g)),
                ),
              ),
            if (s.suggestions.isNotEmpty && s.suggestionsDeferred > 0)
              Padding(
                padding: const EdgeInsets.only(top: ZadSpacing.sm),
                child: _Muted(l.stockSignalsSugHeld(s.suggestionsDeferred)),
              ),
          ],
        ),
        _Section(
          title: l.stockSignalsStockTitle,
          body: l.stockSignalsStockBody,
          empty: l.stockSignalsStockEmpty,
          children: <Widget>[
            for (final i in s.stock)
              _Entry(
                title: i.name,
                source: i.source,
                tags: <Widget>[
                  _Tag(
                    i.out ? l.stockSignalsOut : l.stockSignalsSoon,
                    strong: i.out,
                  ),
                  _Tag(
                    i.essential
                        ? l.stockSignalsEssential
                        : l.stockSignalsRegular,
                  ),
                ],
              ),
          ],
        ),
        _Section(
          title: l.stockSignalsMedTitle,
          body: l.stockSignalsMedBody,
          empty: l.stockSignalsMedEmpty,
          children: <Widget>[
            for (final m in s.medicine)
              _Entry(
                title: m.name,
                source: m.status == 'as_needed'
                    ? l.stockSignalsMedAsNeeded
                    : m.source,
                tags: <Widget>[
                  if (m.status == 'out')
                    _Tag(l.stockSignalsMedOut, strong: true)
                  else if (m.status == 'as_needed')
                    _Tag(l.stockSignalsMedNoForecast)
                  else
                    _Tag(
                      l.stockSignalsMedDays(m.daysLeft ?? 0),
                      strong: m.status == 'soon',
                    ),
                ],
              ),
          ],
        ),
        _Section(
          title: l.stockSignalsTrendsTitle,
          body: l.stockSignalsTrendsBody,
          empty: l.stockSignalsTrendsEmpty,
          failed: s.failed('trends'),
          children: <Widget>[
            for (final t in s.trends)
              _Entry(
                title: l.stockSignalsTrendLine(t.item, t.count),
                source: t.source,
              ),
          ],
        ),
        _Section(
          title: l.stockSignalsAudTitle,
          body: l.stockSignalsAudBody,
          empty: l.stockSignalsAudEmpty,
          failed: s.failed('audience'),
          children: <Widget>[
            for (final a in s.audience)
              _Entry(
                title: l.stockSignalsAudLine(a.item, a.store, a.probPct),
                source: a.source,
              ),
          ],
        ),
        _Section(
          title: l.stockSignalsPriceTitle,
          body: l.stockSignalsPriceBody,
          empty: l.stockSignalsPriceEmpty,
          failed: s.failed('price_rises'),
          children: <Widget>[
            for (final p in s.priceRises)
              _Entry(
                title: l.stockSignalsPriceLine(
                  p.item,
                  p.pct,
                  _money(p.before, cur),
                  _money(p.recent, cur),
                ),
                source: l.stockSignalsPriceSource(p.recentN, p.beforeN),
              ),
          ],
        ),
        _Section(
          title: l.stockSignalsBillTitle,
          body: l.stockSignalsBillBody,
          empty: l.stockSignalsBillEmpty,
          failed: s.failed('bills'),
          children: <Widget>[
            for (final b in s.bills)
              _Entry(
                title: l.stockSignalsBillLine(
                  b.label,
                  b.month,
                  _money(b.amount, cur),
                ),
                source: b.lastYear == null || b.pctVsLastYear == null
                    ? l.stockSignalsBillNoLastYear
                    : l.stockSignalsBillVs(
                        _money(b.lastYear!, cur),
                        b.pctVsLastYear!,
                      ),
              ),
          ],
        ),
      ],
    );
  }
}
