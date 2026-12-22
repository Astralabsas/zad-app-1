/// «النهارده» in the four-tab layout: the greeting with Zado, the one thing
/// that matters now, three figures, the rest of today, the family, then
/// offers. Blocks that ask for a decision appear only when there is one.
/// Everything else the old Home carried lives in its own tab.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' show TemplateType;
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/components/zad_trailing_gap.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/birthday_celebration.dart';
import 'package:zad/features/home/presentation/daily_brief_card.dart';
import 'package:zad/features/home/presentation/errand_inbox_block.dart';
import 'package:zad/features/home/presentation/glance_cards.dart'
    show nextDoseOf;
import 'package:zad/features/home/presentation/grocery_purchase_prompt.dart';
import 'package:zad/features/home/presentation/home_activation_card.dart';
import 'package:zad/features/home/presentation/home_blocks.dart';
import 'package:zad/features/home/presentation/home_needs.dart';
import 'package:zad/features/home/presentation/home_picks_strip.dart';
import 'package:zad/features/home/presentation/home_priority_blocks.dart';
import 'package:zad/features/home/presentation/home_shein_strip.dart';
import 'package:zad/features/home/presentation/home_shop_block.dart';
import 'package:zad/features/home/presentation/home_today_card.dart';
import 'package:zad/features/home/presentation/home_tour_button.dart';
import 'package:zad/features/home/presentation/interactive_house_map.dart';
import 'package:zad/features/home/presentation/inventory_check_in_card.dart';
import 'package:zad/features/home/presentation/occasion_card.dart';
import 'package:zad/features/home/presentation/quiet_banner.dart';
import 'package:zad/features/home/presentation/rescue_card.dart';
import 'package:zad/features/home/presentation/rescue_plan_card.dart';
import 'package:zad/features/home/presentation/saved_card_slot.dart';
import 'package:zad/features/home/presentation/trip_card.dart';
import 'package:zad/features/home/presentation/urgent_recipe_card.dart';
import 'package:zad/features/home/presentation/zad_budget_card.dart';
import 'package:zad/features/home/presentation/zad_status_card.dart'
    show zadStatusChildProvider;
import 'package:zad/shared/ads/presentation/native_ad.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart'
    show amazonStoreAvailableProvider;
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart'
    show isChildRoleProvider;
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_card.dart';
import 'package:zad/shared/worlds/application/world_views.dart'
    show todayViewProvider;
import 'package:zad/shared/worlds/domain/today_view.dart';
import 'package:zad/shared/worlds/presentation/family_stock_card.dart';

/// The page.
class TodayPage extends ConsumerWidget {
  /// Creates the page.
  const new({
    required this.greeting,
    required this.pose,
    required this.onZadoTap,
    required this.onCamera,
    required this.onRefresh,
    super.key,
  });

  /// «صباح الخير …».
  final String greeting;

  /// How Zado stands at this hour.
  final CompanionState pose;

  /// Talk to زاد.
  final VoidCallback onZadoTap;

  /// Photograph a receipt.
  final VoidCallback? onCamera;

  /// Pulling the page down.
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateFormat.MMMMEEEEd(context.dateLocale)
        .format(ref.read(nowProvider)().toLocal());
    // Loading, error or a missing RPC: no ranked cards, the layout as before.
    final ranked = rankedKinds(
      ref.watch(todayViewProvider).value ?? const <TodayCard>[],
    );
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        key: const PageStorageKey<String>('today'),
        padding: const EdgeInsets.fromLTRB(
          ZadSpacing.gutter,
          ZadSpacing.lg,
          ZadSpacing.gutter,
          128,
        ),
        children: <Widget>[
          _block(const _TodayLookSwitcher()),
          _block(
            Row(
              children: <Widget>[
                CompanionOrb(state: pose, size: 64, onTap: onZadoTap),
                const SizedBox(width: ZadSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(greeting, style: ZadType.headlineMedium),
                      Text(
                        today,
                        style: ZadType.bodyMedium.copyWith(
                          color: ZadColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const ValueKey<String>('today-camera'),
                  onPressed: onCamera,
                  tooltip: context.l10n.navCamera,
                  icon: const Icon(Icons.photo_camera_outlined),
                ),
                IconButton(
                  key: const ValueKey<String>('today-expense'),
                  onPressed: () => ZadScreens.showQuickExpenseSheet(context),
                  tooltip: context.l10n.quickExpense,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          ),
          if (ref.watch(zadLookProvider) == ZadLook.living)
            _block(InteractiveHouseMap(onAsk: onZadoTap)),
          _block(const HomeOfflineBanner()),
          _block(const HomeNowCard()),
          _block(const HomeFigures()),
          _block(const SavedCardSlot()),
          TodayRanked(cards: ranked),
          if (!ref.watch(zadStatusChildProvider))
            _block(const ErrandInboxBlock()),
          // Waiting for a yes, or wrong right now: each draws nothing
          // otherwise.
          _block(const AiAlertBannerSlot()),
          _block(ZadSlots.homeProposalsSection()),
          if (!ranked.any((c) => c.kind == 'shortage'))
            _block(const HomeCriticalCard()),
          _block(const RescueCard()),
          if (!ranked.any((c) => c.kind == 'budget')) _block(_rescuePlan(ref)),
          _block(const QuietModeBanner()),
          _block(const OutOfAttemptsCard()),
          _block(const GroceryPurchasePromptHost()),
          _block(const InventoryCheckInSlot()),
          _block(const BirthdayCelebration()),
          _block(const OccasionCardSlot()),
          _block(const TripCardSlot()),
          _block(const HomeTodayCard(skipNow: true)),
          _block(const HomeFamilyStrip()),
          _block(const HomeActivationSlot()),
          _block(ZadSlots.homeDealsCarousel()),
          _block(const HomePicksStrip()),
          _block(const HomeSheinStrip()),
          _block(const ZadNativeAd(templateType: TemplateType.medium)),
          _block(const DailyBriefCard()),
          _block(const FamilyStockCard()),
          _block(ZadSlots.homeInsightsSection()),
          _block(const HomeTourButton()),
        ],
      ),
    );
  }

  static Widget _rescuePlan(WidgetRef ref) => RescuePlanCard(
    currency: ref.watch(
      budgetControllerProvider.select((v) => v.snapshot?.currency),
    ),
  );

  Widget _block(Widget child) =>
      ZadTrailingGap(gap: ZadSpacing.lg, child: child);
}

/// The one thing due now. Draws nothing on a calm day: the card below then
/// says so.
class HomeNowCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = homeNowItem(homeTodayItems(context, ref));
    if (item == null) return const SizedBox.shrink();
    return ZadCard(
      key: const ValueKey<String>('home-now'),
      radius: ZadRadii.cardLarge,
      color: ZadColors.emeraldDeep,
      onTap: item.onTap,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  context.l10n.homeNowTitle,
                  style: ZadType.labelMedium.copyWith(
                    color: ZadColors.mintGlow,
                  ),
                ),
                const SizedBox(height: ZadSpacing.xs),
                Text(
                  item.title,
                  style: ZadType.headlineMedium.copyWith(color: Colors.white),
                ),
                Text(
                  <String>[item.line, ?item.amount].join(' · '),
                  style: ZadType.bodyMedium.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white70),
        ],
      ),
    );
  }
}

/// Money, shopping, doses: one number each, each opening its own place.
class HomeFigures extends ConsumerWidget {
  /// Creates the row.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final money = ref.watch(budgetControllerProvider);
    final spendable = money.spendable;
    final toBuy = ref.watch(homeNeedsProvider.select((v) => v.length));
    final now = ref.read(nowProvider)();
    final doses = ref.watch(
      pharmacyControllerProvider.select(
        (v) => v.today.where((s) => nextDoseOf([s], now) != null).length,
      ),
    );
    final currency = currencyLabel(
      money.snapshot?.currency ?? '',
      arabic: Localizations.localeOf(context).languageCode == 'ar',
    );
    final snap = money.snapshot;
    final fmt = NumberFormat('#,##0', 'en');
    String n(num v) => fmt.format(v);
    final cycle = snap?.cycleLengthDays ?? 0;
    final left = snap?.daysLeft ?? 0;
    final room = money.spent + (spendable ?? 0);
    void openMoney() =>
        ref.read(shellNavigationProvider.notifier).open(ShellTab.money);
    final card = KeyedSubtree(
      // The journeys look for the money figure by this key.
      key: const ValueKey<String>('figure-money'),
      child: ZadBudgetCard(
        tokens: zadLookTokens(ref.watch(zadLookProvider)),
        title: l.homeFigureMoney,
        amount: spendable == null ? '—' : n(spendable),
        currency: currency,
        spentShare: room > 0 ? money.spent / room : 0,
        todayShare: cycle > 0 ? (cycle - left) / cycle : 0,
        todayLabel: l.budgetCardToday,
        figures: <(String, String)>[
          (l.budgetCardSpent, n(money.spent)),
          (l.budgetCardReserved, n(snap?.committed ?? 0)),
          (l.budgetCardDaysLeft, '$left'),
        ],
        primaryLabel: l.budgetCardLog,
        onPrimary: () => ZadScreens.showQuickExpenseSheet(context),
        secondaryLabel: l.budgetCardDetails,
        // With no budget yet, the card is the way to set one.
        onSecondary: () => spendable == null
            ? ZadScreens.showMonthlyLimitSheet(context)
            : openMoney(),
        onTap: () => spendable == null
            ? ZadScreens.showMonthlyLimitSheet(context)
            : openMoney(),
      ),
    );
    return Column(
      spacing: ZadSpacing.sm,
      children: <Widget>[
        card,
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ZadSpacing.sm,
            children: <Widget>[
              _Figure(
                id: 'shopping',
                value: '$toBuy',
                label: l.homeWidgetShortages,
                onTap: () => ZadScreens.showHouseholdSection(
                  context,
                  HouseholdSection.shopping,
                ),
              ),
              _Figure(
                id: 'doses',
                value: '$doses',
                label: l.homeFigureDoses,
                onTap: () => ZadScreens.showHouseholdSection(
                  context,
                  HouseholdSection.pharmacy,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Top-level look switcher (outside settings) with immediate save.
class _TodayLookSwitcher extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(zadLookProvider);
    String label(ZadLook look) => switch (look) {
      ZadLook.calm => 'هادي',
      ZadLook.luxe => 'فاخر',
      ZadLook.living => 'بيت حي',
    };
    return Container(
      key: const ValueKey<String>('today-look-switcher'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ZadColors.surface,
        borderRadius: BorderRadius.circular(ZadRadii.pill),
        border: Border.all(color: ZadColors.outline),
      ),
      child: Row(
        children: <Widget>[
          for (final look in ZadLook.values)
            Expanded(
              child: InkWell(
                key: ValueKey<String>('today-look-${look.name}'),
                borderRadius: BorderRadius.circular(ZadRadii.pill),
                onTap: () => ref.read(zadLookProvider.notifier).set(look),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected == look
                        ? ZadColors.forestEmerald
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(ZadRadii.pill),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    label(look),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZadType.labelMedium.copyWith(
                      color: selected == look
                          ? Colors.white
                          : ZadColors.inkMuted,
                      fontWeight: selected == look
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const new({
    required this.id,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final String id;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: ZadCard(
      key: ValueKey<String>('figure-$id'),
      padding: const EdgeInsets.all(ZadSpacing.md),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: ZadType.figure(24)),
          ),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
          ),
        ],
      ),
    ),
  );
}

/// The server's ranking of what to show first, each card with its «ليه» line.
/// Dose and appointment are already on [HomeNowCard] and the today card.
class TodayRanked extends ConsumerWidget {
  /// Creates the section.
  const new({
    required this.cards,
    @visibleForTesting this.widgetFor,
    super.key,
  });

  /// Cards in server order, one per kind.
  final List<TodayCard> cards;

  /// Replaces the real widgets in tests.
  final Widget? Function(TodayCard card)? widgetFor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop =
        ref.watch(amazonStoreAvailableProvider) &&
        !ref.watch(isChildRoleProvider);
    final out = <Widget>[];
    for (final c in cards) {
      final w =
          widgetFor?.call(c) ??
          switch (c.kind) {
            'expiring' => const UrgentRecipeSlot(),
            'affiliate' => shop ? const HomeShopBlock() : null,
            'shortage' => const HomeCriticalCard(),
            'budget' => TodayPage._rescuePlan(ref),
            _ => null,
          };
      if (w == null) continue;
      out.add(
        ZadTrailingGap(
          gap: ZadSpacing.lg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (c.why.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: ZadSpacing.xs),
                  child: Text(
                    c.why,
                    key: ValueKey<String>('why-${c.kind}'),
                    style: ZadType.labelSmall.copyWith(
                      color: ZadColors.inkMuted,
                    ),
                  ),
                ),
              w,
            ],
          ),
        ),
      );
    }
    return Column(children: out);
  }
}
