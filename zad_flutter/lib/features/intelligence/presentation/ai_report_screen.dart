/// «رأي زاد في الشهر»: the AI monthly report, written on a tap and never on
/// open. It shares as a PDF (Kotlin's `ZadReportPdfBuilder`), its text with it.
library;

import 'dart:async';
import 'dart:io' show File;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/data/monthly_report_pdf.dart';
import 'package:zad/features/intelligence/domain/monthly_analysis.dart';
import 'package:zad/features/intelligence/domain/monthly_report.dart';
import 'package:zad/features/intelligence/presentation/ai_scene.dart';
import 'package:zad/shared/ads/application/interstitials.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';
import 'package:zad/shared/worlds/plain_world_scene.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the page.
Future<void> showAiReport(BuildContext context) => Navigator.of(
  context,
).push<void>(MaterialPageRoute<void>(builder: (_) => const AiReportScreen()));

/// The page.
class AiReportScreen extends ConsumerWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(transactionsRepositoryProvider).allCached();
    final budget = ref.watch(budgetControllerProvider).snapshot;
    final currency = ref.watch(shownCurrencyProvider);
    final start = budget?.cycleStart;
    final end = budget?.cycleEnd;
    final categories = <String, double>{};
    for (final t in all) {
      if (t.kind != TxnKind.expense) continue;
      if (start != null &&
          (t.createdAt.isBefore(start) ||
              (end != null && !t.createdAt.isBefore(end)))) {
        continue;
      }
      final c = (t.category ?? '').trim().isEmpty
          ? 'أخرى' // l10n: data
          : t.category!;
      categories[c] = (categories[c] ?? 0) + t.amount;
    }
    final top = categories.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.brain,
        title: context.l10n.anReportAi,
        scene: (loop) => PlainWorldScene(loop, ZadWorld.brain.color),
        zado: const ZadWorldZado(state: CompanionState.focused),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
            sliver: SliverToBoxAdapter(
              child: _ReportCard(
                transactions: all,
                budget: budget?.cycleMoney ?? 0,
                income: budget?.income ?? 0,
                expense: budget?.spent ?? 0,
                categories: top.take(5).toList(),
                cycleStart: start,
                cycleEnd: end,
                currency: currency,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
    final card = ReportSurface(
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

/// The white card of the report pages.
class ReportSurface extends StatelessWidget {
  /// Creates the card.
  const new({required this.child, super.key});

  /// The content.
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
