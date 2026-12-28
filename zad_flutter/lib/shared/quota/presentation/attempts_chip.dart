/// «طاقة زاد»: the balance on the chat's bar, and the sheet behind it.
///
/// The chip is the one number the customer needs: how many attempts are left.
/// Tapping it says what each request costs, when the free tier's messages
/// come back (every day; voice and images every 2 hours), and
/// offers both ways on: «شاهد وخد» (one rewarded ad, when ads may show and
/// the server would grant it) and a plan with no ads.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/domain/attempts_balance.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';
import 'package:zad/shared/quota/presentation/attempts_text.dart';
import 'package:zad/shared/worlds/art/art.dart';

/// The chip. Draws nothing until there is a real balance to show.
class AttemptsChip extends ConsumerWidget {
  /// Creates the chip.
  const new({this.photos = false, super.key});

  /// On the camera screen, show photos left when images are separate.
  final bool photos;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(attemptsBalanceProvider).value;
    if (balance == null) return const SizedBox.shrink();
    final showPhotos = photos && balance.imagesSeparate;
    final count = showPhotos ? balance.imagesLeft! : balance.left;
    final low = showPhotos ? count <= 0 : balance.isLow;
    final fg = low ? ZadColors.mustardOchre : ZadColors.forestEmerald;
    final amount = showPhotos
        ? (count == 1
              ? context.l10n.rewardImageOne
              : context.l10n.rewardImageMany(plainDigits(count)))
        : attemptsLabel(context.l10n, balance.left);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: ZadSpacing.xs),
      child: Semantics(
        button: true,
        label: context.l10n.attBalance(amount),
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Center(
            child: Material(
              color: low
                  ? ZadColors.mustardOchre.withValues(alpha: .14)
                  : ZadColors.isDark
                  ? ZadColors.surface
                  : ZadColors.mint100,
              shape: const StadiumBorder(),
              child: InkWell(
                key: const ValueKey<String>('attempts-chip'),
                customBorder: const StadiumBorder(),
                onTap: () => showAttemptsSheet(
                  context,
                  balance,
                  ref.read(accountTimeZoneProvider),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ZadSpacing.md,
                    vertical: ZadSpacing.xs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        showPhotos ? ZadIcons.scan : ZadIcons.bill,
                        size: 18,
                        color: fg,
                      ),
                      const SizedBox(width: ZadSpacing.xs),
                      // LTR so a number like «١٢» does not reverse in Arabic.
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          plainDigits(count),
                          style: ZadType.labelLarge.copyWith(
                            color: fg,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sheet: the balance, what things cost, when it refills, and the plans.
Future<void> showAttemptsSheet(
  BuildContext context,
  AttemptsBalance balance,
  String zone,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  // Scrolls instead of overflowing on a short phone or at large text.
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheetContext) => SafeArea(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          ZadSpacing.gutter,
          0,
          ZadSpacing.gutter,
          ZadSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ZadSheetHero(
              art: ZadArt.icon(ZadIconArt.bolt, size: 64),
              title: context.l10n.attTitle,
              tint: ZadColors.mustardOchre,
            ),
            const SizedBox(height: ZadSpacing.xs),
            // Live: an ad's reward lands here a few seconds after the ad.
            Consumer(
              builder: (context, ref, _) {
                final now = ref.watch(attemptsBalanceProvider).value ?? balance;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      context.l10n.attYouHave(
                        attemptsLabel(context.l10n, now.left),
                      ),
                      style: ZadType.headlineMedium.copyWith(
                        color: ZadColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: ZadSpacing.xs),
                    Text(
                      refillLine(context.l10n, now, DateTime.now(), zone),
                      style: ZadType.bodyMedium.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                    if (now.imagesSeparate) ...<Widget>[
                      const SizedBox(height: ZadSpacing.md),
                      _KindRow(
                        icon: ZadIcons.ask,
                        label: context.l10n.quotaKindMessages,
                        left: now.left,
                        perCycle: now.perCycle,
                      ),
                      _KindRow(
                        icon: ZadIcons.voice,
                        label: context.l10n.quotaKindVoice,
                        left: now.voiceLeft ?? 0,
                        perCycle: now.voicePerCycle ?? 3,
                      ),
                      _KindRow(
                        icon: ZadIcons.scan,
                        label: context.l10n.quotaKindImages,
                        left: now.imagesLeft ?? 0,
                        perCycle: now.imagesPerCycle ?? 2,
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: ZadSpacing.lg),
            _CostRow(
              label: sheetContext.l10n.attCostRecord,
              cost: sheetContext.l10n.attFree,
            ),
            _CostRow(
              label: sheetContext.l10n.attCostChat,
              cost: attemptsLabel(sheetContext.l10n, AttemptCosts.chat),
            ),
            _CostRow(
              label: sheetContext.l10n.attCostScan,
              cost: balance.imagesSeparate
                  ? sheetContext.l10n.quotaScanFromImages
                  : attemptsLabel(sheetContext.l10n, AttemptCosts.scan),
            ),
            _CostRow(
              label: sheetContext.l10n.attCostBrain,
              cost: attemptsLabel(sheetContext.l10n, AttemptCosts.brain),
            ),
            const SizedBox(height: ZadSpacing.xl),
            AdOrPremiumActions(
              premiumKey: 'attempts-subscribe',
              paidLabel: sheetContext.l10n.outOfAttemptsPlans,
              onPremium: () {
                Navigator.of(sheetContext).pop();
                unawaited(ZadScreens.showPaywallScreen(context));
              },
            ),
          ],
        ),
      ),
    ),
  ),
);

/// One kind's balance on the free tier: «رسايل ١٢ من ٢٠».
class _KindRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.left,
    required this.perCycle,
  });

  final IconData icon;
  final String label;
  final int left;
  final int perCycle;

  @override
  Widget build(BuildContext context) {
    final empty = left <= 0;
    final fg = empty ? ZadColors.mustardOchre : ZadColors.forestEmerald;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: ZadSpacing.sm),
          Expanded(
            child: Text(
              label,
              style: ZadType.bodyMedium.copyWith(color: ZadColors.ink),
            ),
          ),
          Text(
            context.l10n.quotaOfTotal(
              plainDigits(left < 0 ? 0 : left),
              plainDigits(perCycle),
            ),
            style: ZadType.labelLarge.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CostRow extends StatelessWidget {
  const new({required this.label, required this.cost});

  final String label;
  final String cost;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: ZadType.bodyMedium.copyWith(color: ZadColors.ink),
          ),
        ),
        Text(
          cost,
          style: ZadType.labelLarge.copyWith(
            color: ZadColors.forestEmerald,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

/// When the balance comes back, on the account's clock:
/// «بيرجع ٥ الساعة ٦:٣٠ م»، «بيرجع ٥ بكرة الساعة ١:١٥ ص»، or for a plan
/// «باقتك الأساسية — بتتجدد يوم ١٢ نوفمبر».
String refillLine(ZadL10n l, AttemptsBalance b, DateTime now, String zone) {
  final next = b.nextRefillAt;
  if (!b.isFree) {
    if (next == null) return l.attPlan(planName(l, b.tier));
    final at = _inZone(next, zone);
    final day =
        '${plainDigits(at.day)} ${DateFormat.MMMM(l.localeName).format(at)}';
    return l.attPlanRenews(planName(l, b.tier), day);
  }
  if (b.cycleLeft >= b.perCycle) return l.attFull;
  if (next == null || !next.isAfter(now)) return l.attNow;
  final at = _inZone(next, zone);
  final today = _inZone(now, zone);
  final sameDay =
      at.year == today.year && at.month == today.month && at.day == today.day;
  final h12 = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final mm = '${plainDigits(at.minute ~/ 10)}${plainDigits(at.minute % 10)}';
  final clock = '${plainDigits(h12)}:$mm ${at.hour < 12 ? l.attAm : l.attPm}';
  final count = plainDigits(b.perCycle);
  return sameDay
      ? l.attBackToday(count, clock)
      : l.attBackTomorrow(count, clock);
}

DateTime _inZone(DateTime t, String zone) {
  try {
    return tz.TZDateTime.from(t.toUtc(), tz.getLocation(zone));
  } on Object {
    return t.toLocal();
  }
}
