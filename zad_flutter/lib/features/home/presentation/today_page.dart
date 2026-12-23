/// «النهارده» in the four-tab layout: the greeting with Zado, the one thing
/// that matters now, three figures, the rest of today, the family, then
/// offers. Blocks that ask for a decision appear only when there is one.
/// Everything else the old Home carried lives in its own tab.
library;

import 'dart:async';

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
import 'package:zad/features/home/application/home_lead.dart';
import 'package:zad/features/home/data/rescue_plan_remote.dart';
import 'package:zad/features/home/presentation/all_sections_screen.dart';
import 'package:zad/features/home/presentation/bank_listening_pill.dart';
import 'package:zad/features/home/presentation/birthday_celebration.dart';
import 'package:zad/features/home/presentation/campaign_banner.dart';
import 'package:zad/features/home/presentation/campaign_stories.dart';
import 'package:zad/features/home/presentation/close_day_card.dart';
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
import 'package:zad/features/home/presentation/house_scene.dart';
import 'package:zad/features/home/presentation/interactive_house_map.dart';
import 'package:zad/features/home/presentation/inventory_check_in_card.dart';
import 'package:zad/features/home/presentation/look_switcher.dart';
import 'package:zad/features/home/presentation/occasion_card.dart';
import 'package:zad/features/home/presentation/prayer_mode_ask_card.dart';
import 'package:zad/features/home/presentation/quiet_banner.dart';
import 'package:zad/features/home/presentation/rescue_card.dart';
import 'package:zad/features/home/presentation/rescue_plan_card.dart';
import 'package:zad/features/home/presentation/saved_card_slot.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/features/home/presentation/subscribe_pulse_card.dart';
import 'package:zad/features/home/presentation/tasbiha_home_widget.dart';
import 'package:zad/features/home/presentation/travel_banner.dart';
import 'package:zad/features/home/presentation/trip_card.dart';
import 'package:zad/features/home/presentation/under_header_list.dart';
import 'package:zad/features/home/presentation/urgent_recipe_card.dart';
import 'package:zad/features/home/presentation/week_card.dart';
import 'package:zad/features/home/presentation/who_are_you_card.dart';
import 'package:zad/features/home/presentation/zad_budget_card.dart';
import 'package:zad/features/home/presentation/zad_status_card.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';
import 'package:zad/shared/ads/presentation/watch_ad_button.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart'
    show amazonStoreAvailableProvider;
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/companion/application/go_bubble.dart';
import 'package:zad/shared/home_mode/home_mode.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart'
    show isChildRoleProvider;
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/tour_keys.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/presentation/ad_week_card.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_card.dart';
import 'package:zad/shared/quota/presentation/rewards_card.dart';
import 'package:zad/shared/staff/my_trips_card.dart';
import 'package:zad/shared/worlds/application/world_views.dart'
    show todayViewProvider;
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/domain/today_view.dart';
import 'package:zad/shared/worlds/presentation/family_stock_card.dart';
import 'package:zad/shared/worlds/presentation/house_home_strips.dart';
import 'package:zad/shared/worlds/zad_world.dart';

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
    final look = ref.watch(zadLookProvider);
    final living = look == ZadLook.living;
    final dark =
        living &&
        HouseSky.at(ref.read(nowProvider)().toLocal().hour) == HouseSky.night;
    final buttons = living
        ? IconButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF23201A),
          )
        : null;
    final hello = Row(
      children: <Widget>[
        // In the living look Zado stands in the house itself.
        if (!living) ...<Widget>[
          CompanionOrb(state: pose, size: 64, onTap: onZadoTap),
          const SizedBox(width: ZadSpacing.md),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                greeting,
                maxLines: living ? 2 : null,
                overflow: living ? TextOverflow.ellipsis : null,
                style: ZadType.headlineMedium.copyWith(
                  color: living
                      ? (dark ? Colors.white : const Color(0xFF23201A))
                      : null,
                ),
              ),
              Text(
                today,
                maxLines: living ? 1 : null,
                style: ZadType.bodyMedium.copyWith(
                  color: living
                      ? (dark ? Colors.white70 : const Color(0xFF3F4A45))
                      : ZadColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: ZadSpacing.sm),
        IconButton(
          key: const ValueKey<String>('today-mic'),
          onPressed: onZadoTap,
          style: buttons,
          tooltip: context.l10n.navVoiceAssistant,
          icon: const Icon(Icons.mic_none_rounded),
        ),
        KeyedSubtree(
          key: ZadTourKeys.camera,
          child: IconButton(
            key: const ValueKey<String>('today-camera'),
            onPressed: onCamera,
            style: buttons,
            tooltip: context.l10n.navCamera,
            icon: const Icon(Icons.photo_camera_outlined),
          ),
        ),
        IconButton(
          key: const ValueKey<String>('today-expense'),
          onPressed: () => ZadScreens.showQuickExpenseSheet(context),
          style: buttons,
          tooltip: context.l10n.quickExpense,
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: UnderHeaderList(
        key: const PageStorageKey<String>('today'),
        padding: EdgeInsets.only(top: living ? 0 : ZadSpacing.lg, bottom: 128),
        children: <Widget>[
          if (living) ...<Widget>[
            // Edge to edge: no gutter, no card around the house.
            ZadTrailingGap(
              gap: ZadSpacing.lg,
              child: InteractiveHouseMap(
                onAsk: onZadoTap,
                showBudget: false,
                pose: pose,
                header: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ZadSpacing.gutter,
                    ZadSpacing.md,
                    ZadSpacing.gutter,
                    0,
                  ),
                  child: hello,
                ),
              ),
            ),
            _block(const ZadLookSwitcher()),
          ] else ...<Widget>[_block(const ZadLookSwitcher()), _block(hello)],
          _block(const HomeFigures()),
          _block(const HomeNowCard()),
          if (living)
            _block(const _AllSectionsButton())
          else ...<Widget>[
            _block(_HomeTiles(look: look)),
            _block(const HomeFamilyStrip()),
          ],
          _block(const HomeOfflineBanner()),
          _block(const FxExcludedNotice()),
          _block(ZadSlots.stuckNotificationsSlot()),
          _block(const SavedCardSlot()),
          Padding(
            padding: _gutter,
            child: TodayRanked(cards: ranked),
          ),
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
          _block(const TravelBannerSlot()),
          _block(const TripCardSlot()),
          _block(const MyTripsCard()),
          _block(const HomeTodayCard(skipNow: true)),
          // Calm and luxe show the family under their tiles.
          if (living) _block(const HomeFamilyStrip()),
          _block(const CloseDayCard()),
          _block(const HomeRecentTransactions()),
          _block(const WeekCard()),
          _block(const HomeViewStrip()),
          _block(ZadSlots.brokeModeSlot()),
          _block(ZadSlots.savingsChallengeSlot()),
          if (!ranked.any((c) => c.kind == 'expiring'))
            _block(const UrgentRecipeSlot()),
          _block(const PrayerModeAskCard()),
          _block(const WhoAreYouCard()),
          _block(const ZadStatusCard()),
          _block(const HomeActivationSlot()),
          // What the home is short of, from Amazon and the shops nearby; the
          // server's own card above takes its place when it ranks one.
          if (!ref.watch(isChildRoleProvider) &&
              !ranked.any((c) => c.kind == 'affiliate'))
            _block(const HomeShopBlock()),
          _block(ZadSlots.homeDealsCarousel()),
          _block(const HomePicksStrip()),
          _block(const HomeSheinStrip()),
          _block(ZadSlots.liveMarketTickerSlot()),
          _block(const CampaignBannerSlot()),
          _block(const CampaignStoriesStrip()),
          _block(ZadSlots.homeChefSection()),
          _block(const TasbihaHomeSlot()),
          _block(const RewardsCard()),
          // No ad beside the rescue plan (owner).
          if (ref.watch(rescuePlanProvider).value == null)
            _block(const WatchAdButton(kind: AdKind.chat)),
          _block(const ZadNativeAd(templateType: TemplateType.medium)),
          _block(const SubscribePulseCard()),
          _block(const AdWeekCard()),
          _block(ZadSlots.homeTelegramBlocks()),
          _block(const DailyBriefCard()),
          _block(const FamilyStockCard()),
          _block(ZadSlots.homeInsightsSection()),
          _block(const HomeTourButton()),
        ],
      ),
    );
  }

  static Widget _rescuePlan(WidgetRef ref) =>
      RescuePlanCard(currency: ref.watch(shownCurrencyProvider));

  static const EdgeInsets _gutter = EdgeInsets.symmetric(
    horizontal: ZadSpacing.gutter,
  );

  Widget _block(Widget child) => Padding(
    padding: _gutter,
    child: ZadTrailingGap(gap: ZadSpacing.lg, child: child),
  );
}

/// «كل أقسام زاد», under the house's money and now cards.
class _AllSectionsButton extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => FilledButton.tonal(
    key: const ValueKey<String>('today-all-sections'),
    onPressed: () => unawaited(showAllSectionsScreen(context)),
    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    child: Text(context.l10n.homeAllZadSections),
  );
}

/// The design's picks, in its order; the customer's most opened come first.
const List<String> _luxeTiles = <String>[
  'inventory',
  'pharmacy',
  'shopping',
  'family',
  'chef',
  'appointments',
  'offers',
  'smart_home',
];
const List<String> _calmTiles = <String>[
  'inventory',
  'shopping',
  'pharmacy',
  'chef',
  'smart_home',
  'appointments',
  'offers',
];

/// The sections grid of the calm and luxe homes.
class _HomeTiles extends ConsumerWidget {
  const new({required this.look});

  final ZadLook look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final luxe = look == ZadLook.luxe;
    final picks = luxe ? _luxeTiles : _calmTiles;
    var opens = const <String, int>{};
    try {
      opens = ref.watch(screenOpensProvider);
    } on Object {
      // The design's order stands.
    }
    final byId = <String, ZadSection>{for (final s in zadSections) s.id: s};
    final top = topSectionsByOpens(
      <ZadSection>[
        for (final s in <ZadSection>[
          for (final id in picks) byId[id]!,
          for (final s in zadHomeSections)
            if (!picks.contains(s.id)) s,
        ])
          if (s.visibleWhen?.call(ref) ?? true) s,
      ],
      (s) => s.id,
      opens,
      limit: picks.length,
    );
    void openAll() => unawaited(showAllSectionsScreen(context));
    final grid = SectionsGrid(
      sections: <ZadSection>[
        ...top,
        if (!luxe)
          ZadSection(
            id: 'all_sections',
            icon: Icons.apps_rounded,
            label: (l) => l.allSectionsTitle,
            accent: ZadSectionAccent.slate,
            group: ZadSectionGroup.zad,
            art: ZadIconArt.folder,
            open: showAllSectionsScreen,
          ),
      ],
    );
    if (!luxe) return ZadCard(child: grid);
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                context.l10n.homeMostUsed,
                style: ZadType.titleSmall.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            TextButton(
              key: const ValueKey<String>('today-all-sections'),
              onPressed: openAll,
              child: Text(context.l10n.allSectionsTitle),
            ),
          ],
        ),
        grid,
      ],
    );
  }
}

/// The one thing due now. Draws nothing on a calm day: the card below then
/// says so.
class HomeNowCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lead = ref.watch(homeLeadProvider);
    // No other card on the page carries an appointment.
    final item = lead?.kind == 'appointment'
        ? HomeTodayItem(
            world: ZadWorld.appt,
            art: ZadIconArt.calendar,
            title: context.l10n.drawerAppointments,
            // The server's line is Arabic only.
            line: Localizations.localeOf(context).languageCode == 'ar'
                ? lead!.why
                : '',
            onTap: () => ZadScreens.showAppointmentsScreen(context),
          )
        : homeNowItem(homeTodayItems(context, ref), leadKind: lead?.kind);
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
/// Dose and appointment are drawn by [HomeNowCard].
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
