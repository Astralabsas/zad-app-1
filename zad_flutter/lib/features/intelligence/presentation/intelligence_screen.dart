/// Kotlin's `ZadIntelligenceScreen` («عقل زاد الذكي»), as it actually renders:
/// the SOS banner, the orb hero with four quick prompts, then either the
/// "log three expenses first" card or the three analysis cards — the AI
/// monthly report (on a tap, never on open), the financial stress test with
/// its emergency-fund editor, and the category distribution — each with its
/// «اشرح بالذكاء الاصطناعي» — and the chat card.
///
/// Kotlin embeds its chat here; in Flutter the chat is its own tab, so the
/// prompts and the chat card send to it and open it. The ad gate and ad
/// battery are Kotlin's AdMob path, not in this sideloaded build. The AI report
/// shares as a PDF (Kotlin's `ZadReportPdfBuilder`), with its text alongside.
library;

import 'dart:async';
import 'dart:io' show File;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_anim_icon.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/features/intelligence/data/emergency_fund_remote.dart';
import 'package:zad/features/intelligence/data/monthly_report_pdf.dart';
import 'package:zad/features/intelligence/domain/monthly_analysis.dart';
import 'package:zad/features/intelligence/domain/monthly_report.dart';
import 'package:zad/features/intelligence/presentation/ai_scene.dart';
import 'package:zad/features/intelligence/presentation/behavior_card.dart';
import 'package:zad/features/intelligence/presentation/brain_pulse.dart';
import 'package:zad/features/intelligence/presentation/export_report_button.dart';
import 'package:zad/features/intelligence/presentation/period_report_screen.dart';
import 'package:zad/features/intelligence/presentation/spending_charts.dart';
import 'package:zad/shared/ads/application/interstitials.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/chat/data/zad_explain.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/orb/application/companion_mood.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';
import 'package:zad/shared/transactions/domain/daily_spend.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';
import 'package:zad/shared/worlds/plain_world_scene.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the screen.
Future<void> showIntelligenceScreen(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const IntelligenceScreen()),
    );

List<(String, ZadAnimKind)> _quickPrompts(ZadL10n l) => <(String, ZadAnimKind)>[
  (l.intPromptAnalyze, ZadAnimKind.chart),
  (l.intPromptForecast, ZadAnimKind.sparkle),
  (l.intPromptMeal, ZadAnimKind.apple),
  (l.intPromptSafe, ZadAnimKind.money),
];

const List<Color> _palette = <Color>[
  Color(0xFF0B6B4E),
  Color(0xFFC68216),
  Color(0xFF2B6CB0),
  Color(0xFFD95726),
  Color(0xFF6D28D9),
];

bool _isExpense(ZadTransaction t) => t.kind == TxnKind.expense;

/// The screen.
class IntelligenceScreen extends ConsumerStatefulWidget {
  /// Creates the screen; [embedded] drops the app bar inside BrainFamily.
  const new({this.embedded = false, super.key});

  /// Whether a host screen already shows the title.
  final bool embedded;

  @override
  ConsumerState<IntelligenceScreen> createState() => _IntelligenceState();
}

class _IntelligenceState extends ConsumerState<IntelligenceScreen> {
  bool _chatExpanded = false;
  final GlobalKey _chatKey = GlobalKey();

  /// Kotlin: the orb, a quick prompt or «اتكلم مع زاد» open the chat card on
  /// this screen; a prompt is also sent.
  void _ask([String? prompt]) {
    if (prompt != null) {
      unawaited(ref.read(chatControllerProvider.notifier).send(prompt));
    }
    setState(() => _chatExpanded = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final card = _chatKey.currentContext;
      if (card == null) return;
      Scrollable.ensureVisible(card, duration: ZadDuration.enter);
    });
  }

  @override
  Widget build(BuildContext context) {
    final embedded = widget.embedded;
    final all = ref.watch(transactionsRepositoryProvider).allCached();
    final budget = ref.watch(budgetControllerProvider).snapshot;
    final expenses = all.where(_isExpense).toList();
    final start = budget?.cycleStart;
    final end = budget?.cycleEnd;
    bool inCycle(ZadTransaction t) =>
        start == null ||
        (!t.createdAt.isBefore(start) &&
            (end == null || t.createdAt.isBefore(end)));
    final categories = <String, double>{};
    for (final t in expenses.where(inCycle)) {
      final c = (t.category ?? '').trim().isEmpty
          ? 'أخرى' // l10n: data
          : t.category!;
      categories[c] = (categories[c] ?? 0) + t.amount;
    }
    final categoryList = categories.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final enough = expenses.length >= 3;

    final items =
        <Widget>[
              const _SosBanner(),
              // The numbers are shown from the first expense; only the
              // written report waits for three (owner, 2026-11-09).
              if (expenses.isNotEmpty)
                BrainPulseCard(
                  rows: all,
                  currency: budget?.currency ?? '',
                  onAsk: _ask,
                ),
              _Hero(onOrb: _ask, onPrompt: _ask),
              // Under what opens it: at the page's end a prompt looked dead.
              KeyedSubtree(
                key: _chatKey,
                child: ZadSlots.chatSectionCard(
                  expanded: _chatExpanded,
                  onToggle: () =>
                      setState(() => _chatExpanded = !_chatExpanded),
                ),
              ),
              if (expenses.isNotEmpty)
                SpendingCharts(rows: all, currency: budget?.currency ?? ''),
              if (!enough)
                _NotEnough(count: expenses.length, onTalk: _ask)
              else ...<Widget>[
                BehaviorCard(rows: all, currency: budget?.currency ?? ''),
                _ReportCard(
                  transactions: all,
                  budget: budget?.openingBalance ?? 0,
                  income: budget?.income ?? 0,
                  expense: budget?.spent ?? 0,
                  categories: categoryList.take(5).toList(),
                  cycleStart: start,
                  cycleEnd: end,
                  currency: budget?.currency ?? '',
                ),
                _StressTestCard(
                  expenses: expenses,
                  available: budget?.spendable ?? 0,
                ),
                _DistributionCard(
                  // The same rows as the bars under it: the cycle's
                  // server figure read «EGP 0» over 1,104 of bars
                  // on the first day of a new cycle.
                  total: categoryList.fold<double>(
                    0,
                    (sum, e) => sum + e.value,
                  ),
                  categories: categoryList,
                ),
                const ExportReportButton(),
                ListTile(
                  leading: const Icon(Icons.bar_chart),
                  title: Text(context.l10n.periodReportTitle),
                  subtitle: Text(context.l10n.periodReportBody),
                  onTap: () => unawaited(showPeriodReport(context)),
                ),
              ],
            ]
            .map(
              (w) => Padding(
                padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
                child: w,
              ),
            )
            .toList()
            .animate(interval: 40.ms)
            .fadeIn(duration: ZadDuration.enter)
            .moveY(begin: 10, curve: ZadCurves.standard);

    if (embedded) {
      return DecoratedBox(
        decoration: BoxDecoration(gradient: ZadColors.canvas),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              ZadSpacing.lg,
              ZadSpacing.sm,
              ZadSpacing.lg,
              120,
            ),
            children: items,
          ),
        ),
      );
    }
    final l = context.l10n;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.brain,
        title: l.worldLabelBrain,
        scene: (loop) => PlainWorldScene(loop, ZadWorld.brain.color),
        zado: const ZadWorldZado(state: CompanionState.focused),
        bottomInset: 120,
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              ZadSpacing.lg,
              ZadSpacing.sm,
              ZadSpacing.lg,
              0,
            ),
            sliver: SliverList.list(children: items),
          ),
        ],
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
    return Material(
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
    );
  }
}

final FamilyMessage _none = FamilyMessage.fromJson(const <String, dynamic>{
  'id': '',
  'sender_id': '',
  'message': '',
  'message_type': 'TEXT',
});

// ── Hero ────────────────────────────────────────────────────────────────────

class _Hero extends ConsumerWidget {
  const new({required this.onOrb, required this.onPrompt});

  final VoidCallback onOrb;
  final ValueChanged<String> onPrompt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final typing = ref.watch(
      chatControllerProvider.select((v) => v.isAwaitingReply),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            ZadColors.mint100,
            ZadColors.mint100.withValues(alpha: 0.8),
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: <Widget>[
            // Kotlin: the living orb, 96dp, on the one shared mood; a tap
            // squeezes, blinks and glows, then opens the chat.
            CompanionOrb(state: ref.watch(companionMoodProvider), onTap: onOrb),
            const SizedBox(height: 14),
            Text(
              context.l10n.intHeroTitle,
              style: ZadType.titleLarge.copyWith(
                fontWeight: FontWeight.w800,
                color: ZadColors.green800,
              ),
            ),
            const SizedBox(height: ZadSpacing.xs),
            Text(
              typing ? context.l10n.intHeroTyping : context.l10n.intHeroReady,
              textAlign: TextAlign.center,
              style: ZadType.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: ZadColors.green800.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _quickPrompts(context.l10n).length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: ZadSpacing.sm),
                itemBuilder: (context, i) => ActionChip(
                  onPressed: () => onPrompt(_quickPrompts(context.l10n)[i].$1),
                  backgroundColor: ZadColors.green800.withValues(alpha: 0.12),
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  avatar: ZadAnimIcon(
                    _quickPrompts(context.l10n)[i].$2,
                    size: 18,
                  ),
                  label: Text(
                    _quickPrompts(context.l10n)[i].$1,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: ZadColors.green800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Shared pieces ───────────────────────────────────────────────────────────

class _Card extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: ZadColors.surface,
      borderRadius: BorderRadius.circular(22),
      boxShadow: const <BoxShadow>[
        BoxShadow(
          color: ZadColors.shadowSpot,
          blurRadius: 16,
          offset: Offset(0, 4),
        ),
        BoxShadow(color: ZadColors.shadowAmbient, blurRadius: 2),
      ],
    ),
    child: Padding(padding: const EdgeInsets.all(18), child: child),
  );
}

class _Header extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: ZadColors.green700.withValues(alpha: 0.12),
        ),
        child: Icon(icon, size: 22, color: ZadColors.green700),
      ),
      const SizedBox(width: ZadSpacing.md),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              subtitle,
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            ),
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

/// Kotlin's `AiNarrativeSection`: «اشرح بالذكاء الاصطناعي», then the answer.
class _Narrative extends ConsumerStatefulWidget {
  const new({required this.topic, required this.user});

  final ZadExplainTopic topic;
  final String Function() user;

  @override
  ConsumerState<_Narrative> createState() => _NarrativeState();
}

class _NarrativeState extends ConsumerState<_Narrative> {
  String? _text;
  bool _loading = false;
  // Bumped when an answer lands so each request gets a fresh ad.
  int _answers = 0;

  Future<void> _explain() async {
    setState(() => _loading = true);
    final text = await explainWithZad(
      ref.read(supabaseClientProvider),
      widget.topic,
      widget.user(),
    );
    if (!mounted) return;
    setState(() {
      _text = text;
      _loading = false;
      if (text != null) _answers++;
    });
    if (text == null) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(context.l10n.intNoReply)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: ZadSpacing.sm),
              Text(
                context.l10n.intAnalysing,
                style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
              ),
            ],
          ),
          // One ad per AI request: this one covers the wait.
          const ZadAiWaitAd(),
        ],
      );
    }
    final text = _text;
    if (text != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              color: ZadColors.mint50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(ZadSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    ZadIcons.assistant,
                    size: 16,
                    color: ZadColors.green700,
                  ),
                  const SizedBox(width: ZadSpacing.sm),
                  Expanded(child: Text(text, style: ZadType.bodySmall)),
                ],
              ),
            ),
          ).animate().fadeIn(duration: ZadDuration.enter),
          // One ad per AI request (owner, 11/11).
          ZadInlineAd(key: ValueKey<int>(_answers)),
        ],
      );
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: () => unawaited(_explain()),
        icon: const Icon(ZadIcons.assistant, size: 14),
        label: Text(
          context.l10n.intExplainAi,
          style: const TextStyle(fontSize: 12),
        ),
      ),
    );
  }
}

String _money(WidgetRef ref, double v) {
  final currency = ref.watch(
    budgetControllerProvider.select((s) => s.snapshot?.currency ?? ''),
  );
  return '${formatMoney(v, currency)} $currency'.trim();
}

// ── Not enough data ─────────────────────────────────────────────────────────

class _NotEnough extends StatelessWidget {
  const new({required this.count, required this.onTalk});

  final int count;
  final VoidCallback onTalk;

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      children: <Widget>[
        AiScene(phase: AiPhase.empty, count: count),
        const SizedBox(height: 14),
        Text(
          context.l10n.brainReportWaits,
          textAlign: TextAlign.center,
          style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          context.l10n.intNeedThree,
          textAlign: TextAlign.center,
          style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
        ),
        const SizedBox(height: 14),
        DecoratedBox(
          decoration: BoxDecoration(
            color: ZadColors.surfaceVariant.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        context.l10n.intExpensesLogged(count),
                        style: ZadType.labelSmall.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${(count * 100 ~/ 3).clamp(0, 100)}%',
                      style: ZadType.labelSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: ZadColors.green700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ZadSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (count / 3).clamp(0, 1),
                    minHeight: 8,
                    backgroundColor: ZadColors.green700.withValues(alpha: 0.15),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: onTalk,
            icon: const Icon(ZadIcons.ask, size: 18),
            label: Text(context.l10n.intTalkNow),
          ),
        ),
      ],
    ),
  );
}

// ── AI report ───────────────────────────────────────────────────────────────

class _ReportCard extends ConsumerStatefulWidget {
  const new({
    required this.transactions,
    required this.budget,
    required this.income,
    required this.expense,
    required this.categories,
    required this.cycleStart,
    required this.cycleEnd,
    required this.currency,
  });

  final List<ZadTransaction> transactions;
  final double budget;
  final double income;
  final double expense;
  final List<MapEntry<String, double>> categories;
  final DateTime? cycleStart;
  final DateTime? cycleEnd;
  final String currency;

  @override
  ConsumerState<_ReportCard> createState() => _ReportState();
}

class _ReportState extends ConsumerState<_ReportCard> {
  MonthlyReport? _report;
  bool _loading = false;
  bool _failed = false;
  bool _sharing = false;
  // Bumped when a report lands so each request gets a fresh ad.
  int _reports = 0;

  Future<void> _generate() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final tx = widget.transactions;
    final recent = tx.length > 60 ? tx.sublist(tx.length - 60) : tx;
    final cycle = widget.cycleStart == null
        ? ''
        : DateFormat('MMMM yyyy', 'ar').format(widget.cycleStart!);
    try {
      final client = ref.read(supabaseClientProvider);
      final response = await invokeEdge(
        client,
        'zad-core-intelligence',
        body: <String, dynamic>{
          'action': 'monthly_expense_report',
          'user_id': client.auth.currentUser?.id,
          'payload': <String, dynamic>{
            'cycle': cycle,
            'budget': widget.budget,
            'total_income': widget.income,
            'total_expense': widget.expense,
            'top_categories': widget.categories
                .map((e) => '${e.key}=${e.value}')
                .join(', '),
            'transaction_count': tx.length,
            'transactions': recent
                .map(
                  // l10n: data-begin
                  (t) => '${t.title}:${t.amount}:${t.category ?? 'أخرى'}',
                  // l10n: data-end
                )
                .join(', '),
          },
        },
      );
      final report = MonthlyReport.fromResponse(response.data);
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
        _reports++;
      });
      // A natural break; the pacer and kids mode decide if an ad shows.
      unawaited(
        ref.read(interstitialsProvider).atBreak(InterstitialBreak.aiReport),
      );
    } on Object catch (e) {
      debugPrint('monthly_expense_report failed: $e');
      if (mounted) {
        setState(() {
          _failed = true;
          _loading = false;
        });
      }
    }
  }

  /// Shares the report as `zad_report_yyyyMMdd.pdf`, its text as the body.
  /// If the PDF cannot be built, the text alone still goes out.
  Future<void> _share(MonthlyReport r) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final l = context.l10n;
    final text = r.toShareText(l);
    try {
      final now = DateTime.now();
      // The budget cycle when there is one, otherwise this calendar month.
      final start = widget.cycleStart ?? DateTime(now.year, now.month);
      final end =
          widget.cycleEnd ??
          (widget.cycleStart == null
              ? DateTime(now.year, now.month + 1)
              : now.add(const Duration(days: 1)));
      final bytes = await buildMonthlyReportPdf(
        r,
        font: await rootBundle.load(monthlyReportFontAsset),
        issuedOn: now,
        cycle: DateFormat('MMMM yyyy', l.localeName).format(start),
        l: l,
        currency: widget.currency,
        analysis: analyzeMonth(
          transactions: widget.transactions,
          start: start,
          end: end,
          budget: widget.budget > 0 ? widget.budget : null,
        ),
      );
      final name = monthlyReportFileName(now);
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/$name';
      await File(path).writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(path, mimeType: 'application/pdf', name: name)],
          text: text,
          subject: l.irShareSubject,
        ),
      );
    } on Object catch (e) {
      debugPrint('monthly report PDF failed: $e');
      await SharePlus.instance.share(
        ShareParams(text: text, subject: l.irShareSubject),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final card = _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _Header(
            icon: ZadIcons.assistant,
            title: context.l10n.intReportTitle,
            subtitle: context.l10n.intReportSubtitle,
            trailing: report == null
                ? null
                : _sharing
                ? const Padding(
                    padding: EdgeInsets.all(ZadSpacing.md),
                    child: SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  )
                : IconButton(
                    tooltip: context.l10n.intShareReport,
                    onPressed: () => unawaited(_share(report)),
                    icon: const Icon(ZadIcons.share, color: ZadColors.green700),
                  ),
          ),
          const SizedBox(height: 14),
          if (_loading) ...<Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: ZadColors.surfaceVariant.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Padding(
                padding: EdgeInsets.all(ZadSpacing.lg),
                child: AiScene(phase: AiPhase.waiting),
              ),
            ),
            const ZadAiWaitAd(),
          ] else if (_failed) ...<Widget>[
            Text(
              context.l10n.intSaveFailed,
              style: ZadType.bodySmall.copyWith(
                color: ZadColors.terracottaRust,
              ),
            ),
            const SizedBox(height: ZadSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => unawaited(_generate()),
                child: Text(context.l10n.intRetry),
              ),
            ),
          ] else if (report == null)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => unawaited(_generate()),
                icon: const Icon(ZadIcons.assistant, size: 18),
                label: Text(context.l10n.intReportTitle),
              ),
            )
          else ...<Widget>[
            const AiScene(phase: AiPhase.result),
            if (report.health.isNotEmpty) ...<Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: ZadColors.green700.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  report.health,
                  style: ZadType.labelMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: ZadColors.green700,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (report.summary.isNotEmpty)
              Text(report.summary, style: ZadType.bodyMedium),
            if (report.insights.isNotEmpty) ...<Widget>[
              const SizedBox(height: ZadSpacing.md),
              for (final i in report.insights)
                _Bullet(mark: '• ', color: ZadColors.green700, text: i),
            ],
            if (report.recommendations.isNotEmpty) ...<Widget>[
              const SizedBox(height: ZadSpacing.md),
              Text(
                context.l10n.irAdviceHeading,
                style: ZadType.labelMedium.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: ZadSpacing.xs),
              for (final r in report.recommendations)
                _Bullet(mark: '✓ ', color: ZadColors.green600, text: r),
            ],
            const SizedBox(height: ZadSpacing.md),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => unawaited(_generate()),
                icon: const Icon(ZadIcons.retry, size: 16),
                label: Text(context.l10n.intRefreshReport),
              ),
            ),
          ],
        ],
      ),
    );
    if (report == null) return card;
    // One ad per AI request, under the report and clear of its buttons.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        card,
        ZadInlineAd(key: ValueKey<int>(_reports)),
      ],
    );
  }
}

class _Bullet extends StatelessWidget {
  const new({required this.mark, required this.color, required this.text});

  final String mark;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          mark,
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
        Expanded(
          child: Text(
            text,
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
        ),
      ],
    ),
  );
}

// ── Stress test ─────────────────────────────────────────────────────────────

class _StressTestCard extends ConsumerStatefulWidget {
  const new({required this.expenses, required this.available});

  final List<ZadTransaction> expenses;
  final double available;

  @override
  ConsumerState<_StressTestCard> createState() => _StressState();
}

class _StressState extends ConsumerState<_StressTestCard> {
  double _fund = 0;

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(_loadFund));
  }

  Future<void> _loadFund() async {
    final client = ref.read(supabaseClientProvider);
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final row = await client
          .from('zad_user_budget')
          .select('emergency_fund_balance')
          .eq('user_id', uid)
          .maybeSingle();
      final v = (row?['emergency_fund_balance'] as num?)?.toDouble() ?? 0;
      if (mounted) setState(() => _fund = v);
    } on Object catch (e) {
      debugPrint('emergency fund read failed: $e');
    }
  }

  Future<void> _editFund() async {
    // showFieldDialog owns the controller: disposing it right after the
    // await killed the field mid exit-animation — the owner's red screen,
    // `'_elements.contains(element)'` (2026-09-29).
    final value = await showFieldDialog<double>(
      context: context,
      initial: <String>[if (_fund > 0) '$_fund' else ''],
      builder: (dialogContext, fields) => AlertDialog(
        title: Text(
          context.l10n.intUpdateBalance,
          style: ZadType.titleLarge.copyWith(fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: fields[0],
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: context.l10n.intFundLabel,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(context.l10n.intCancel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext)
                    .pop(double.tryParse(fields[0].text.trim()) ?? 0),
            child: Text(context.l10n.intSave),
          ),
        ],
      ),
    );
    if (value == null || !mounted) return;
    setState(() => _fund = value);
    final client = ref.read(supabaseClientProvider);
    try {
      await writeEmergencyFund(client, value);
    } on Object catch (e) {
      debugPrint('emergency fund write failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // 90-day target, the gap closed over six months. The daily figure is the
    // app's one average; without it there is no coverage to claim.
    const targetDays = 90;
    final daily = averageDailySpend(widget.expenses, now: DateTime.now());

    final usingAvailable = _fund <= 0 && widget.available > 0;
    final savings = _fund > 0 ? _fund : widget.available;
    // 1000 / (250 / 30) is 119.999…: the margin keeps it 120.
    final coverage = daily == null
        ? null
        : (savings / daily + 1e-9).floor().clamp(0, 1 << 30);
    final gap = coverage == null
        ? 0
        : (targetDays - coverage).clamp(0, targetDays);
    final suggested = daily != null && gap > 0 ? gap * daily / 6 : 0.0;
    final (color, label) = coverage == null
        ? (ZadColors.inkMuted, null)
        : coverage < 30
        ? (ZadColors.terracottaRust, context.l10n.intLevelCritical)
        : coverage < targetDays
        ? (const Color(0xFFD97706), context.l10n.intLevelLow)
        : (ZadColors.green600, context.l10n.intLevelHealthy);

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.security, size: 22),
              const SizedBox(width: ZadSpacing.sm),
              Expanded(
                child: Text(
                  context.l10n.intStressTitle,
                  style: ZadType.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => unawaited(_editFund()),
                child: Text(
                  context.l10n.intUpdateBalance,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            context.l10n.intStressQuestion,
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
          const SizedBox(height: ZadSpacing.lg),
          if (coverage == null)
            Text(context.l10n.intStressNotEnough, style: ZadType.bodyMedium)
          else ...<Widget>[
            Text(
              context.l10n.intCoverageDays(coverage),
              style: ZadType.headlineMedium.copyWith(
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: ZadSpacing.xs),
            Text(
              context.l10n.intTargetDays(targetDays),
              style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: (coverage / targetDays).clamp(0, 1)),
                duration: ZadDuration.settle,
                curve: ZadCurves.standard,
                builder: (context, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 8,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                ),
              ),
            ),
          ],
          const SizedBox(height: ZadSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      usingAvailable
                          ? context.l10n.intUsingAvailable
                          : context.l10n.intFundBalance,
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                    Text(
                      _money(ref, savings),
                      style: ZadType.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (label != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    label,
                    style: ZadType.labelMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
            ],
          ),
          if (daily != null) ...<Widget>[
            const SizedBox(height: ZadSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    context.l10n.intDailyAvg,
                    style: ZadType.labelSmall.copyWith(
                      color: ZadColors.inkMuted,
                    ),
                  ),
                ),
                Text(
                  _money(ref, daily),
                  style: ZadType.labelSmall.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
          if (suggested > 0) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              context.l10n.intSaveMonthly(_money(ref, suggested)),
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            ),
          ],
          const SizedBox(height: ZadSpacing.md),
          if (coverage != null)
            _Narrative(
              topic: ZadExplainTopic.resilience,
              // l10n: data-begin
              user: () =>
                  '=== بيانات اختبار الصمود المالي ===\n'
                  'أيام التغطية عند الطوارئ: $coverage\n'
                  'متوسط الصرف اليومي: $daily\n'
                  'رصيد الطوارئ الحالي: $savings\n'
                  'الهدف: $targetDays يوم تغطية\n'
                  'التوفير الشهري المقترح للوصول للهدف: $suggested\n'
                  'الحالة: $label\n'
                  '=== نهاية البيانات ===',
              // l10n: data-end
            ),
        ],
      ),
    );
  }
}

// ── Distribution ────────────────────────────────────────────────────────────

class _DistributionCard extends ConsumerWidget {
  const new({required this.total, required this.categories});

  final double total;
  final List<MapEntry<String, double>> categories;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sum = categories.fold<double>(0, (s, e) => s + e.value);
    final safeTotal = total > 0 ? total : (sum < 1 ? 1 : sum);
    final maxAmount = categories.isEmpty || categories.first.value <= 0
        ? 1.0
        : categories.first.value;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _Header(
            icon: Icons.pie_chart,
            title: context.l10n.intDistTitle,
            subtitle: context.l10n.intDistSubtitle,
            trailing: Text(
              _money(ref, total),
              style: ZadType.titleMedium.copyWith(
                fontWeight: FontWeight.w800,
                color: ZadColors.green700,
              ),
            ),
          ),
          if (categories.isNotEmpty) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            DecoratedBox(
              decoration: BoxDecoration(
                color: ZadColors.surfaceVariant.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: <Widget>[
                    const ZadAnimIcon(ZadAnimKind.sparkle, size: 20),
                    const SizedBox(width: ZadSpacing.sm),
                    Expanded(
                      child: Text(
                        context.l10n.intTopCategory(
                          categories.first.key,
                          categories.first.value * 100 ~/ safeTotal,
                        ),
                        style: ZadType.bodySmall.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          for (final (i, e) in categories.take(5).indexed) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    e.key,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${(e.value / safeTotal * 100).toInt()}% • '
                  '${_money(ref, e.value)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: ZadColors.inkMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZadSpacing.xs),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: (e.value / maxAmount).clamp(0, 1)),
                duration: ZadDuration.settle,
                curve: ZadCurves.standard,
                builder: (context, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 7,
                  color: _palette[i % _palette.length],
                  backgroundColor: ZadColors.ink.withValues(alpha: 0.08),
                ),
              ),
            ),
          ],
          const SizedBox(height: ZadSpacing.md),
          _Narrative(
            topic: ZadExplainTopic.spendingBehavior,
            // l10n: data-begin
            user: () =>
                '=== بيانات توزيع المصروفات ===\n'
                'إجمالي المصروفات: $total\n'
                'توزيع الفئات:\n'
                '${_summary(categories)}\n'
                '=== نهاية البيانات ===',
            // l10n: data-end
          ),
        ],
      ),
    );
  }
}

String _summary(List<MapEntry<String, double>> c) =>
    c.take(5).map((e) => '${e.key}: ${e.value}').join(', ');
