/// «تحليل زاد»: the money day by day with the home, health, family and what Zad
/// did on one line, then what Zad found, the hours, the categories and what is
/// still missing. Every figure is the server's (`zad_view_analysis`); without
/// an answer the phone's own cards stand in.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/application/analysis_provider.dart';
import 'package:zad/features/intelligence/domain/analysis_view.dart';
import 'package:zad/features/intelligence/domain/spending_series.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_ask_sheet.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_categories.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_findings.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_format.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_hours.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_needs.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_reports.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_rows.dart';
import 'package:zad/features/intelligence/presentation/behavior_card.dart';
import 'package:zad/features/intelligence/presentation/brain_pulse.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/application/companion_mood.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/world_tone.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the screen.
Future<void> showIntelligenceScreen(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const IntelligenceScreen()),
    );

/// The screen.
class IntelligenceScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  ConsumerState<IntelligenceScreen> createState() => _IntelligenceState();
}

class _IntelligenceState extends ConsumerState<IntelligenceScreen> {
  final GlobalKey _plot = GlobalKey();
  int _days = 30;

  /// The last answer that arrived; null before the first one.
  ({AnalysisView? view})? _answer;
  int? _selected;
  FindingId? _lit;
  bool _all = false;

  void _period(int days) {
    if (days == _days) return;
    setState(() {
      _days = days;
      _selected = null;
      _lit = null;
      _all = false;
    });
  }

  /// Asks again, past the thirty-second cache.
  Future<void> _refresh() async {
    await ref
        .read(worldViewsRepositoryProvider)
        .fetch(
          kAnalysisFn,
          params: <String, dynamic>{'p_days': _days},
          force: true,
        );
    if (!mounted) return;
    ref.invalidate(analysisProvider(_days));
    await ref.read(analysisProvider(_days).future);
  }

  void _ask([String? question]) {
    if (question != null) {
      unawaited(ref.read(chatControllerProvider.notifier).send(question));
    }
    unawaited(showAnalysisAskSheet(context));
  }

  void _show(FindingId id) {
    setState(() {
      _lit = _lit == id ? null : id;
      _selected = null;
    });
    final plot = _plot.currentContext;
    if (_lit == null || plot == null) return;
    Scrollable.ensureVisible(
      plot,
      alignment: 0.5,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
    );
  }

  List<Widget> _page(AnalysisView view, String currency) {
    final l = context.l10n;
    final selected = (_selected ?? view.points.length) < view.points.length
        ? _selected
        : null;
    final needs = view.locked.isEmpty
        ? const <Widget>[]
        : <Widget>[
            _Heading(view.findings.isEmpty ? l.anNeedsFirst : l.anNeedsLater),
            AnalysisNeeds(needs: view.locked),
          ];
    return <Widget>[
      AnalysisHero(
        view: view,
        currency: currency,
        selected: selected,
        lit: view.findings.where((f) => f.id == _lit).firstOrNull?.days,
        plotKey: _plot,
        onPick: (i) => setState(() {
          _selected = i;
          _lit = null;
        }),
      ),
      if (view.findings.isEmpty) ...needs,
      if (view.findings.isNotEmpty) ...<Widget>[
        _Heading(l.anFindingsTitle),
        AnalysisFindings(
          findings: view.findings,
          currency: currency,
          lit: _lit,
          all: _all,
          onShow: _show,
          onAsk: _ask,
          onMore: () => setState(() => _all = true),
        ),
      ],
      // Under four cells a week of squares says nothing.
      if (view.heat.length >= 4) ...<Widget>[
        _Heading(l.anHoursTitle),
        AnalysisHours(
          key: ValueKey<String>('hours-${view.days}'),
          view: view,
          currency: currency,
        ),
      ],
      if (view.categories.isNotEmpty) ...<Widget>[
        _Heading(l.anCategoriesTitle),
        AnalysisCategories(
          key: ValueKey<String>('categories-${view.days}'),
          categories: view.categories,
          currency: currency,
        ),
      ],
      if (view.findings.isNotEmpty) ...needs,
    ];
  }

  /// The last 30 days by category, from the phone.
  List<AnalysisCategory> _phoneCategories(List<ZadTransaction> all) {
    final since = ref.read(nowProvider)().subtract(const Duration(days: 30));
    final shares = categoryShares(all.where((t) => t.createdAt.isAfter(since)));
    final total = shares.fold<double>(0, (sum, e) => sum + e.$2);
    return <AnalysisCategory>[
      for (final (name, amount) in shares)
        (
          name: name,
          amount: amount,
          prev: null,
          sharePct: (100 * amount / total).round(),
          places: const <AnalysisSum>[],
        ),
    ];
  }

  /// No answer: the phone's own figures.
  List<Widget> _offline(String currency) {
    final l = context.l10n;
    final all = ref.watch(transactionsRepositoryProvider).allCached();
    final spent = all.any((t) => t.kind == TxnKind.expense);
    final categories = _phoneCategories(all);
    return <Widget>[
      Text(
        l.anOffline,
        style: ZadType.bodyMedium.copyWith(color: ZadWorldColors.darkInk),
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          onPressed: () => unawaited(_refresh()),
          child: Text(l.anRetry),
        ),
      ),
      if (spent) ...<Widget>[
        BrainPulseCard(rows: all, currency: currency, onAsk: _ask),
        BehaviorCard(rows: all, currency: currency),
      ],
      if (categories.isNotEmpty) ...<Widget>[
        _Heading(l.anCategoriesTitle),
        AnalysisCategories(categories: categories, currency: currency),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(analysisProvider(_days));
    // The old page stays while the next one loads: never a flash of nothing.
    if (!async.isLoading) _answer = (view: async.value);
    final view = _answer?.view;
    final currency = ref.watch(shownCurrencyProvider);
    final first = view?.findings.firstOrNull;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: ZadTheme.overlayStyleFor(Brightness.dark),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ZadWorldScaffold(
          world: ZadWorld.brain,
          tone: ZadWorldTone.dark,
          eyebrow: view == null
              ? null
              : l.anRange(shortDay(view.from), shortDay(view.to)),
          title: l.brainCardAnalysisTitle,
          stateLine: view == null
              ? null
              : first == null
              ? l.anStateFallback
              : findingText(l, first, currency).title,
          stage: const SizedBox.shrink(),
          headerAction: CompanionOrb(
            size: 72,
            state: ref.watch(companionMoodProvider),
            onTap: _ask,
          ),
          onRefresh: _refresh,
          bottomBar: Padding(
            padding: const EdgeInsets.fromLTRB(
              ZadSpacing.gutter,
              ZadSpacing.sm,
              ZadSpacing.gutter,
              ZadSpacing.md,
            ),
            child: FilledButton(
              onPressed: _ask,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: ZadWorldColors.darkGlow,
                foregroundColor: ZadWorldColors.darkTop,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ZadRadii.card),
                ),
              ),
              child: Text(l.anAskAll, textAlign: TextAlign.center),
            ),
          ),
          slivers: <Widget>[
            const SliverToBoxAdapter(child: _SosBanner()),
            SliverLayoutBuilder(
              builder: (context, c) => PinnedHeaderSliver(
                // Solid once the page passes under it.
                child: ColoredBox(
                  color: c.scrollOffset > 0
                      ? ZadWorldColors.darkTop
                      : Colors.transparent,
                  child: _Periods(
                    days: _days,
                    loading: async.isLoading,
                    onPick: _period,
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZadSpacing.gutter,
              ),
              // One box, so «وريني الأيام دي» can scroll back to the plot.
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (_answer != null) ...<Widget>[
                      if (view != null)
                        ..._page(view, currency)
                      else
                        ..._offline(currency),
                      _Heading(l.anReportsTitle),
                      const AnalysisReports(),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: ZadSpacing.xl, bottom: ZadSpacing.sm),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: ZadType.titleMedium.copyWith(color: ZadWorldColors.darkInk),
      ),
    ),
  );
}

/// Week, month or three months.
class _Periods extends StatelessWidget {
  const new({required this.days, required this.loading, required this.onPick});

  final int days;
  final bool loading;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ZadSpacing.gutter,
        vertical: ZadSpacing.sm,
      ),
      child: Material(
        color: ZadWorldColors.darkSurface,
        borderRadius: BorderRadius.circular(ZadRadii.card),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(ZadSpacing.xs),
              child: Row(
                children: <Widget>[
                  for (final (value, label) in <(int, String)>[
                    (7, l.anPeriodWeek),
                    (30, l.anPeriodMonth),
                    (90, l.anPeriodQuarter),
                  ])
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: value == days,
                        child: Material(
                          color: value == days
                              ? ZadWorldColors.darkRaised
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(ZadRadii.chip),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(ZadRadii.chip),
                            onTap: () => onPick(value),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Center(
                                heightFactor: 1,
                                child: Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  style: ZadType.titleSmall.copyWith(
                                    color: value == days
                                        ? ZadWorldColors.darkInk
                                        : ZadWorldColors.darkInkMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 2,
              child: loading ? const LinearProgressIndicator() : null,
            ),
          ],
        ),
      ),
    );
  }
}

// ── SOS ─────────────────────────────────────────────────────────────────────

class _SosBanner extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyControllerProvider).family;
    if (family == null) return const SizedBox.shrink();
    final messages = ref.watch(familyLifeControllerProvider).messages;
    final sos = messages.lastWhere(
      (m) => m.type == FamilyMessageType.sos,
      orElse: () => messages.isEmpty ? _none : messages.first,
    );
    final at = sos.createdAt;
    if (sos.type != FamilyMessageType.sos ||
        at == null ||
        DateTime.now().difference(at) > const Duration(hours: 2)) {
      return const SizedBox.shrink();
    }
    final alias = family.members
        .where((m) => m.id == sos.senderId)
        .firstOrNull
        ?.alias;
    if (alias == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
      child: Material(
        color: ZadColors.terracottaRust.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => unawaited(ZadScreens.showFamilyScreen(context)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Icon(ZadIcons.sos, color: ZadColors.terracottaRust),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.l10n.intSosFrom(alias),
                    style: ZadType.bodyMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: ZadColors.terracottaRust,
                    ),
                  ),
                ),
                Icon(
                  ZadIcons.rowArrow,
                  size: 18,
                  color: ZadColors.terracottaRust,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final FamilyMessage _none = FamilyMessage.fromJson(const <String, dynamic>{
  'id': '',
  'sender_id': '',
  'message': '',
  'message_type': 'TEXT',
});
