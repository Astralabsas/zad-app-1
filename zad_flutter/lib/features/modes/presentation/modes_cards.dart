/// Broke mode and the savings challenge — Kotlin's `BrokeModeCards.kt` and
/// `SavingsChallengeCards.kt`: the banner and card while running, the entry
/// cards and dialogs to start them, the stop confirmation, and the share.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_anim_icon.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/components/zad_hero_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/domain/safe_daily_spend.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/modes/domain/modes.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';
import 'package:zad/shared/transactions/domain/daily_spend.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

String _money(double v, String currency) =>
    '${formatMoney(v, currency)} $currency'.trim();

/// Broke mode where it belongs: the banner while it runs, the entry card
/// otherwise when [offerEntry] (the budget screen offers it; Home does not).
class BrokeModeSlot extends ConsumerWidget {
  /// Creates the slot.
  const new({this.offerEntry = false, super.key});

  /// Show the entry card when broke mode is off.
  final bool offerEntry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(modesControllerProvider);
    final now = ref.read(nowProvider)();
    final broke = view.broke;
    final daysLeft =
        ref.watch(
          budgetControllerProvider.select((v) => v.snapshot?.daysLeft),
        ) ??
        1;
    if (broke != null && broke.isActiveAt(now)) {
      return _BrokeBanner(mode: broke, daysLeft: daysLeft);
    }
    if (!offerEntry) return const SizedBox.shrink();
    return _EntryCard(
      art: ZadIconArt.coin,
      title: context.l10n.modesBrokeTitle,
      subtitle: context.l10n.modesBrokeSubtitle,
      action: context.l10n.modesBrokeAction,
      onTap: () => unawaited(showBrokeModeDialog(context, ref, daysLeft)),
    );
  }
}

class _BrokeBanner extends ConsumerWidget {
  const new({required this.mode, required this.daysLeft});

  final BrokeMode mode;
  final int daysLeft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const ink = Color(0xFF5C1D0C);
    final cap = mode.dailyCap;
    final days = daysLeft < 1 ? 1 : daysLeft;
    return Container(
      padding: const EdgeInsets.all(ZadSpacing.lg),
      decoration: BoxDecoration(
        color: const Color(0xFFFBE3D9),
        borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ZadArt.icon(ZadIconArt.shield, size: 40),
              const SizedBox(width: ZadSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.l10n.modesEmergencyActive,
                      style: ZadType.titleSmall.copyWith(
                        color: ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      cap == null
                          ? context.l10n.modesBrokePrompt
                          : context.l10n.modesBrokeAllowance(
                              _money(
                                cap,
                                currencyLabel(
                                  mode.currency ?? '',
                                  arabic: context.l10n.localeName.startsWith(
                                    'ar',
                                  ),
                                ),
                              ),
                              days,
                            ),
                      style: ZadType.bodyMedium.copyWith(color: ink),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.sm),
          Text(
            context.l10n.modesBrokeBannerHint,
            style: ZadType.bodySmall.copyWith(
              color: ink.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: ZadSpacing.sm),
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              if (cap == null)
                FilledButton(
                  onPressed: () =>
                      unawaited(showBrokeModeDialog(context, ref, days)),
                  child: Text(context.l10n.modesHowMuchHave),
                ),
              TextButton(
                onPressed: () => unawaited(
                  ref.read(modesControllerProvider.notifier).endBroke(),
                ),
                style: TextButton.styleFrom(foregroundColor: ink),
                child: Text(context.l10n.modesGotPaidEndMode),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// «معاك كام لآخر الشهر؟» — blank means "use my confirmed balance".
Future<void> showBrokeModeDialog(
  BuildContext context,
  WidgetRef ref,
  int daysLeft,
) async {
  final result = await showFieldDialog<({double? cash})>(
    context: context,
    initial: const <String>[''],
    builder: (c, fields) => StatefulBuilder(
      builder: (c, setState) {
        final controller = fields[0];
        final text = controller.text.trim();
        final parsed = parseMoneyInput(text);
        // parseMoneyInput refuses zero; a customer with nothing left can
        // still say so.
        final zero = RegExp(r'^[0٠]+([.,][0٠]*)?$').hasMatch(text);
        final ok = text.isEmpty || parsed != null || zero;
        return ZadHeroDialog(
          art: ZadArt.icon(ZadIconArt.coin, size: 64),
          scrollable: true,
          title: Text(c.l10n.modesEmergencyTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(c.l10n.modesBrokeDialogHint(daysLeft < 1 ? 1 : daysLeft)),
              const SizedBox(height: ZadSpacing.md),
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: c.l10n.modesHowMuchMonthEnd,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(c).pop(),
              child: Text(c.l10n.commonCancel),
            ),
            FilledButton(
              onPressed: ok
                  ? () => Navigator.of(c).pop((cash: zero ? 0.0 : parsed))
                  : null,
              child: Text(c.l10n.modesBrokeAction),
            ),
          ],
        );
      },
    ),
  );
  if (result == null) return;
  await ref.read(modesControllerProvider.notifier).activateBroke(result.cash);
}

/// The challenge: its card while running, else the entry card when
/// [offerEntry], and under the card the stop button when [offerStop].
class SavingsChallengeSlot extends ConsumerWidget {
  /// Creates the slot.
  const new({this.offerEntry = false, this.offerStop = false, super.key});

  /// Show the entry card when no challenge runs.
  final bool offerEntry;

  /// Show "إيقاف التحدي" under a running one.
  final bool offerStop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(modesControllerProvider);
    final challenge = view.challenge;
    final controller = ref.read(modesControllerProvider.notifier);
    if (challenge == null) {
      if (!offerEntry) return const SizedBox.shrink();
      return _EntryCard(
        art: ZadIconArt.star,
        title: context.l10n.modesChallengeTitle,
        subtitle: context.l10n.modesChallengeSubtitle,
        action: context.l10n.modesStartChallenge,
        onTap: () => unawaited(showChallengeDialog(context, ref)),
      );
    }
    // Watched so a new expense moves the bar; the rows come from the whole
    // cache, since "today" may straddle a period boundary.
    ref.watch(transactionsControllerProvider);
    final rows = ref.read(transactionsRepositoryProvider).allCached();
    final spent = spentToday(rows, controller.isToday);
    final day = challengeDayIndex(challenge, controller.today());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _ChallengeCard(challenge: challenge, dayIndex: day, todaySpent: spent),
        if (offerStop)
          TextButton(
            onPressed: () => unawaited(_confirmStop(context, ref)),
            style: TextButton.styleFrom(
              foregroundColor: ZadColors.inkMuted,
              minimumSize: const Size(0, 44),
            ),
            child: Text(context.l10n.modesStopChallenge),
          ),
      ],
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const new({
    required this.challenge,
    required this.dayIndex,
    required this.todaySpent,
  });

  final SavingsChallenge challenge;
  final int dayIndex;
  final double todaySpent;

  @override
  Widget build(BuildContext context) {
    final cap = challenge.dailyCap;
    final over = todaySpent > cap;
    final currency = currencyLabel(
      challenge.currency ?? '',
      arabic: context.l10n.localeName.startsWith('ar'),
    );
    return Container(
      padding: const EdgeInsets.all(ZadSpacing.lg),
      decoration: BoxDecoration(
        color: ZadColors.surface,
        borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
        border: Border.all(color: ZadColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ZadArt.icon(ZadIconArt.star, size: 32),
              const SizedBox(width: ZadSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.l10n.modesChallengeDays(challenge.lengthDays),
                      style: ZadType.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      context.l10n.modesChallengeDayOf(
                        dayIndex,
                        challenge.lengthDays,
                      ),
                      style: ZadType.bodySmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => unawaited(
                  SharePlus.instance.share(
                    ShareParams(
                      text: context.l10n.modesShareText(
                        dayIndex,
                        challenge.lengthDays,
                        challenge.streak,
                      ),
                    ),
                  ),
                ),
                tooltip: context.l10n.modesShareChallenge,
                icon: Icon(ZadIcons.send, color: ZadColors.forestEmerald),
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.sm),
          Row(
            children: <Widget>[
              _Stat(
                value: '${challenge.streak}',
                label: context.l10n.modesStreak,
                icon: ZadAnimKind.fire,
              ),
              const SizedBox(width: ZadSpacing.lg),
              _Stat(
                value: '${challenge.daysWon}',
                label: context.l10n.modesDaysWon,
              ),
              const SizedBox(width: ZadSpacing.lg),
              _Stat(
                value: '${challenge.bestStreak}',
                label: context.l10n.modesBestStreak,
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.sm),
          Text(
            context.l10n.modesSpentToday(
              _money(todaySpent, currency),
              _money(cap, currency),
            ),
            style: ZadType.bodyMedium.copyWith(
              color: over ? ZadColors.terracottaRust : ZadColors.ink,
            ),
          ),
          const SizedBox(height: ZadSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: cap > 0 ? (todaySpent / cap).clamp(0, 1) : 1,
              minHeight: 8,
              color: over ? ZadColors.terracottaRust : ZadColors.forestEmerald,
              backgroundColor: ZadColors.outlineVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const new({required this.value, required this.label, this.icon});

  final ZadAnimKind? icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            ZadAnimIcon(icon!, size: 20),
            const SizedBox(width: ZadSpacing.xs),
          ],
          Text(
            value,
            style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
      Text(
        label,
        style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
      ),
    ],
  );
}

class _EntryCard extends StatelessWidget {
  const new({
    required this.art,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.onTap,
  });

  final ZadIconArt art;
  final String title;
  final String subtitle;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: ZadSpacing.lg,
      vertical: ZadSpacing.md,
    ),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(ZadRadii.card),
      border: Border.all(color: ZadColors.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ZadArt.icon(art, size: 40),
            const SizedBox(width: ZadSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: ZadType.bodyLarge.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: ZadType.bodySmall.copyWith(
                      color: ZadColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: ZadSpacing.sm),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: OutlinedButton(
            onPressed: onTap,
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
            child: Text(action),
          ),
        ),
      ],
    ),
  );
}

/// Kotlin's `SavingsChallengeDialog`: a daily cap (suggested when there is a
/// basis for one) and a length of 7, 14 or 30 days.
Future<void> showChallengeDialog(BuildContext context, WidgetRef ref) async {
  final controller = ref.read(modesControllerProvider.notifier);
  final budget = ref.read(budgetControllerProvider);
  final spendable = budget.spendable;
  final daysLeft = budget.snapshot?.daysLeft ?? 0;
  final average = averageDailySpend(
    ref.read(transactionsRepositoryProvider).allCached(),
    now: ref.read(nowProvider)(),
  );
  final suggested = suggestChallengeCap(
    avgDailySpend: average,
    dailyAllowanceLeft: spendable == null
        ? null
        : safeDailySpend(spendable: spendable, daysLeft: daysLeft),
  );
  var length = 30;
  final result = await showFieldDialog<(double, int)>(
    context: context,
    initial: <String>[
      if (suggested == null) '' else suggested.toStringAsFixed(0),
    ],
    builder: (c, fields) => StatefulBuilder(
      builder: (c, setState) {
        final cap = fields[0];
        final parsed = parseMoneyInput(cap.text);
        final valid = parsed != null && parsed >= 1;
        return ZadHeroDialog(
          art: ZadArt.icon(ZadIconArt.star, size: 64),
          scrollable: true,
          title: Text(c.l10n.modesChallengeTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                average != null
                    ? c.l10n.modesCapSuggestion
                    : c.l10n.modesCapSpecify,
              ),
              const SizedBox(height: ZadSpacing.md),
              TextField(
                controller: cap,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: c.l10n.modesDailyCap),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: ZadSpacing.md),
              Wrap(
                spacing: ZadSpacing.sm,
                children: <Widget>[
                  for (final d in const <int>[7, 14, 30])
                    ChoiceChip(
                      label: Text(c.l10n.modesDaysChoice(d)),
                      selected: length == d,
                      onSelected: (_) => setState(() => length = d),
                    ),
                ],
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(c).pop(),
              child: Text(c.l10n.commonCancel),
            ),
            FilledButton(
              onPressed: valid
                  ? () => Navigator.of(c).pop((parsed, length))
                  : null,
              child: Text(c.l10n.modesStartChallenge),
            ),
          ],
        );
      },
    ),
  );
  if (result == null) return;
  await controller.startChallenge(result.$1, result.$2);
}

Future<void> _confirmStop(BuildContext context, WidgetRef ref) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => ZadHeroDialog(
      art: ZadArt.icon(ZadIconArt.flame, size: 64),
      scrollable: true,
      title: Text(c.l10n.modesStopConfirmTitle),
      content: Text(c.l10n.modesStopConfirmBody),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(c).pop(false),
          child: Text(c.l10n.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(c).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: ZadColors.terracottaRust,
          ),
          child: Text(c.l10n.modesStopChallenge),
        ),
      ],
    ),
  );
  if (ok == true) {
    await ref.read(modesControllerProvider.notifier).stopChallenge();
  }
}
