/// «لو الدخل وقف»: how many days the emergency fund, or what is available,
/// lasts, with its editor and «اشرح بالذكاء الاصطناعي».
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/features/intelligence/data/emergency_fund_remote.dart';
import 'package:zad/features/intelligence/presentation/ai_report_screen.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/chat/data/zad_explain.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';
import 'package:zad/shared/transactions/domain/daily_spend.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';
import 'package:zad/shared/worlds/plain_world_scene.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the page.
Future<void> showStressTest(BuildContext context) => Navigator.of(
  context,
).push<void>(MaterialPageRoute<void>(builder: (_) => const StressTestScreen()));

/// The page.
class StressTestScreen extends ConsumerWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenses = <ZadTransaction>[
      for (final t in ref.watch(transactionsRepositoryProvider).allCached())
        if (t.kind == TxnKind.expense) t,
    ];
    final budget = ref.watch(budgetControllerProvider).snapshot;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.brain,
        title: context.l10n.anReportStress,
        scene: (loop) => PlainWorldScene(loop, ZadWorld.brain.color),
        zado: const ZadWorldZado(state: CompanionState.focused),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
            sliver: SliverToBoxAdapter(
              child: _StressTestCard(
                expenses: expenses,
                available: budget?.spendable ?? 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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

    return ReportSurface(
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
  final currency = ref.watch(shownCurrencyProvider);
  return '${formatMoney(v, currency)} $currency'.trim();
}
