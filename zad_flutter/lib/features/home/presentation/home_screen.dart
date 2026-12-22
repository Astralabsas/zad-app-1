/// The first screen, and the one that has to be instant.
///
/// It draws whatever is already on the device in its first frame and asks the
/// server afterwards. There is no loading state over the figures: a spinner
/// that resolves into the same number a second later is a worse experience than
/// the number with a mark on it.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' show TemplateType;
import 'package:intl/intl.dart' show NumberFormat;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_appear.dart';
import 'package:zad/core/design/components/zad_balance_card.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/components/zad_scroll_shrink.dart';
import 'package:zad/core/design/components/zad_trailing_gap.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/period/budget_period.dart';
import 'package:zad/features/home/application/home_campaign.dart';
import 'package:zad/features/home/data/rescue_plan_remote.dart';
import 'package:zad/features/home/presentation/bank_listening_pill.dart';
import 'package:zad/features/home/presentation/birthday_celebration.dart';
import 'package:zad/features/home/presentation/campaign_banner.dart';
import 'package:zad/features/home/presentation/campaign_stories.dart';
import 'package:zad/features/home/presentation/close_day_card.dart';
import 'package:zad/features/home/presentation/coverage_note.dart';
import 'package:zad/features/home/presentation/daily_brief_card.dart';
import 'package:zad/features/home/presentation/grocery_purchase_prompt.dart';
import 'package:zad/features/home/presentation/home_activation_card.dart';
import 'package:zad/features/home/presentation/home_blocks.dart';
import 'package:zad/features/home/presentation/home_glance_card.dart';
import 'package:zad/features/home/presentation/home_mode_suggest_card.dart';
import 'package:zad/features/home/presentation/home_picks_strip.dart';
import 'package:zad/features/home/presentation/home_priority_blocks.dart';
import 'package:zad/features/home/presentation/home_shein_strip.dart';
import 'package:zad/features/home/presentation/home_shop_block.dart';
import 'package:zad/features/home/presentation/home_today_card.dart';
import 'package:zad/features/home/presentation/home_tour_button.dart';
import 'package:zad/features/home/presentation/home_world_scene.dart';
import 'package:zad/features/home/presentation/interactive_house_map.dart';
import 'package:zad/features/home/presentation/inventory_check_in_card.dart';
import 'package:zad/features/home/presentation/metrics_duo.dart';
import 'package:zad/features/home/presentation/occasion_card.dart';
import 'package:zad/features/home/presentation/prayer_mode_ask_card.dart';
import 'package:zad/features/home/presentation/quiet_banner.dart';
import 'package:zad/features/home/presentation/rescue_card.dart';
import 'package:zad/features/home/presentation/rescue_plan_card.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/features/home/presentation/simple_home.dart';
import 'package:zad/features/home/presentation/subscribe_pulse_card.dart';
import 'package:zad/features/home/presentation/tasbiha_home_widget.dart';
import 'package:zad/features/home/presentation/today_page.dart';
import 'package:zad/features/home/presentation/travel_banner.dart';
import 'package:zad/features/home/presentation/trip_card.dart';
import 'package:zad/features/home/presentation/urgent_recipe_card.dart';
import 'package:zad/features/home/presentation/who_are_you_card.dart';
import 'package:zad/features/home/presentation/zad_status_card.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';
import 'package:zad/shared/ads/presentation/watch_ad_button.dart';
import 'package:zad/shared/brain/data/home_signals_controller.dart';
import 'package:zad/shared/brain/domain/home_signals.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/data/upcoming_outings.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/budget/domain/event_day_budget.dart';
import 'package:zad/shared/budget/domain/spend_coverage.dart';
import 'package:zad/shared/companion/application/fourth_wall.dart';
import 'package:zad/shared/companion/application/go_bubble.dart';
import 'package:zad/shared/day_close/presentation/close_day_sheet.dart';
import 'package:zad/shared/family/domain/home_style.dart';
import 'package:zad/shared/home_mode/home_mode.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/navigation/new_nav.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/profile/application/call_name.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/presentation/ad_week_card.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_card.dart';
import 'package:zad/shared/quota/presentation/rewards_card.dart';
import 'package:zad/shared/staff/my_trips_card.dart';
import 'package:zad/shared/worlds/presentation/family_stock_card.dart';
import 'package:zad/shared/worlds/presentation/house_home_strips.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Home, as a world: a sky that follows the account's hour with the
/// companion in it, a greeting by name with one line of the money, then white
/// cards — the money, what is urgent, «عوالمك», the day, what to switch on,
/// then prices and offers. Each block enters the way Kotlin's
/// `AppearOnEntry` does, with
/// Kotlin's per-block delays.
class HomeScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({this.onOpenVoice, this.onOpenCamera, super.key});

  /// The companion row: talk to زاد (the shell opens the mic).
  final VoidCallback? onOpenVoice;

  /// The companion row's camera circle (the shell's camera sheet).
  final VoidCallback? onOpenCamera;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final view = ref.watch(budgetControllerProvider);
    final phase = homeDayPhaseNow(ref);
    final name = ref.watch(customerCallNameProvider)?.trim() ?? '';
    final named = name.isNotEmpty;

    // A child or an elder: one card and the voice, nothing to type.
    if (ref.watch(homeStyleProvider) == HomeStyle.simple) {
      return SimpleHome(onOpenVoice: onOpenVoice, name: name);
    }

    final mode = ref.watch(homeModeProvider);
    final opens = _readOpens(ref);
    void selectMode(HomeMode next) {
      ref.read(homeModeProvider.notifier).set(next);
      ref.read(homeModeSuggestedProvider.notifier).done();
    }

    // «شكل زاد» (5.13): big icons, the top four sections, voice first.
    if (mode == HomeMode.simple) {
      final topSections = topSectionsByOpens(
        zadHomeSections,
        (s) => s.id,
        opens,
      );
      return SimpleHome(
        onOpenVoice: onOpenVoice,
        name: name,
        mode: mode,
        onModeChanged: selectMode,
        glance: const HomeGlanceCard(),
        actions: <SimpleAction>[
          for (final s in topSections)
            SimpleAction(icon: s.icon, label: s.label(l10n), onTap: s.open),
        ],
      );
    }

    final greeting = switch (phase) {
      HomeDayPhase.dawn =>
        named ? l10n.homeGreetDawn(name) : l10n.homeGreetDawnAnon,
      HomeDayPhase.morning =>
        named ? l10n.homeGreetMorning(name) : l10n.homeGreetMorningAnon,
      HomeDayPhase.noon =>
        named ? l10n.homeGreetNoon(name) : l10n.homeGreetNoonAnon,
      HomeDayPhase.evening =>
        named ? l10n.homeGreetEvening(name) : l10n.homeGreetEveningAnon,
      HomeDayPhase.night =>
        named ? l10n.homeGreetNight(name) : l10n.homeGreetNightAnon,
    };
    // force: the cooldown exists to stop *automatic* refetching on every
    // re-entry. A user who pulled the screen down asked for it, and being
    // told "not yet" would just make them pull again.
    Future<void> refresh() async {
      // «حالة البيت» too (ZAD_PLAN ٦.٤): the brief's server lines.
      unawaited(
        ref.read(homeSignalsControllerProvider.notifier).refresh(force: true),
      );
      await ref.read(budgetControllerProvider.notifier).refresh(force: true);
    }

    if (ref.watch(newNavEnabledProvider)) {
      return TodayPage(
        greeting: greeting,
        pose: phase.pose,
        onZadoTap: () => onOpenVoice?.call(),
        onCamera: onOpenCamera,
        onRefresh: refresh,
      );
    }

    // The blocks in groups: «الحالي» keeps the order it always had, «الذكي»
    // ranks dynamically from signals and recent usage (urgent first when
    // active).
    final money = <Widget>[_Budget(view: view)];
    final urgent = <Widget>[
      _block(const AiAlertBannerSlot()),
      _block(ZadSlots.homeProposalsSection()),
      _block(const HomeCriticalCard()),
      _block(const RescueCard()),
      _block(const QuietModeBanner()),
      _block(const HomeOfflineBanner()),
      _block(RescuePlanCard(currency: view.snapshot?.currency)),
    ];
    final worlds = <Widget>[
      _block(const ZadAppearOnEntry(child: _WorldsCard())),
    ];
    final today = <Widget>[
      _block(const GroceryPurchasePromptHost()),
      _block(const InventoryCheckInSlot()),
      _block(const OccasionCardSlot()),
      _block(const BirthdayCelebration()),
      _block(const TravelBannerSlot()),
      _block(const TripCardSlot()),
      _block(const ZadAppearOnEntry(child: HomeTodayCard())),
      _block(const HomeFamilyStrip()),
      _block(const MyTripsCard()),
      _block(const ZadAppearOnEntry(child: DailyBriefCard())),
      _block(const ZadAppearOnEntry(child: FamilyStockCard())),
      _block(const HomeViewStrip()),
      _block(const HomeRecentTransactions()),
      _block(const CloseDayCard()),
      _block(ZadSlots.brokeModeSlot()),
      _block(ZadSlots.savingsChallengeSlot()),
      _block(const UrgentRecipeSlot()),
    ];
    final groupOrder = mode == HomeMode.smart
        ? rankSmartHomeGroups(
            signals: _readSignals(ref),
            screenOpens: opens,
            budgetThreat: view.snapshot?.threat.name.toUpperCase(),
            hasCriticalItems: _hasCriticalItems(ref),
          )
        : const <HomeBlockGroup>[
            HomeBlockGroup.money,
            HomeBlockGroup.urgent,
            HomeBlockGroup.worlds,
            HomeBlockGroup.today,
          ];
    final groupWidgets = <HomeBlockGroup, List<Widget>>{
      HomeBlockGroup.money: money,
      HomeBlockGroup.urgent: urgent,
      HomeBlockGroup.worlds: worlds,
      HomeBlockGroup.today: today,
    };

    return ZadWorldScaffold(
      world: ZadWorld.home,
      // Keeps the offset if the shell rebuilds this subtree (the budget
      // gate, kids mode) instead of starting over at the top.
      scrollKey: const PageStorageKey<String>('home'),
      showBack: false,
      title: greeting,
      stateLine: _stateLine(context, ref, view),
      scene: (loop) => HomeWorldScene(loop, phase: phase),
      zado: ZadWorldZado(left: 30, top: 58, state: phase.pose),
      onRefresh: refresh,
      bottomInset: 128,
      onZadoTap: () => onOpenVoice?.call(),
      zadoLine: () => _zadoLine(context, ref),
      momentLine: () => _momentLine(context, ref),
      // One ordered column, nothing folded (owner, 2026-12-06): the money, then
      // only what is urgent, then «عوالمك» (owner, 2026-12-07: they were buried
      // under everything), then today, then what Zad asks to be switched on,
      // then offers and ads. Every block shows real content or takes no room,
      // and each is followed by the same gap.
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            ZadSpacing.gutter,
            ZadSpacing.lg,
            ZadSpacing.gutter,
            ZadSpacing.lg,
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate(<Widget>[
              _block(_TopLookSwitcher(onOpenVoice: onOpenVoice)),
              _block(HomeModeSwitcher(mode: mode, onChanged: selectMode)),
              if (ref.watch(zadLookProvider) == ZadLook.living)
                _block(InteractiveHouseMap(onAsk: onOpenVoice))
              else
                _block(const HomeGlanceCard()),
              if (mode == HomeMode.current) _block(const HomeModeSuggestCard()),
              _block(const PrayerModeAskCard()),
              for (final group in groupOrder) ...groupWidgets[group]!,
              // 5. What Zad asks to be switched on or filled in. Below today's
              // blocks: a list of things that are off must not be the first
              // thing a customer meets.
              _block(const ZadStatusCard()),
              _block(const HomeActivationSlot()),
              _block(ZadSlots.stuckNotificationsSlot()),
              _block(const OutOfAttemptsCard()),
              _block(const WhoAreYouCard()),
              // 6. The rest: prices, offers, ads.
              // The voluntary rewarded ad (owner, 3/12): nothing for a child, a
              // subscriber or where ads are off, and none while the rescue plan
              // shows (owner: no ad on the plan).
              _block(
                ref.watch(rescuePlanProvider).value == null
                    ? const WatchAdButton(kind: AdKind.chat)
                    : const SizedBox.shrink(),
              ),
              _block(ZadAppearOnEntry(child: ZadSlots.liveMarketTickerSlot())),
              _block(const ZadAppearOnEntry(child: CampaignBannerSlot())),
              _block(const ZadAppearOnEntry(child: CampaignStoriesStrip())),
              _block(const FxExcludedNotice()),
              // One native ad between reading sections, never beside a task
              // or a button (owner 11/11); no room until an ad loads.
              _block(const ZadNativeAd(templateType: TemplateType.medium)),
              _block(ZadSlots.homeChefSection()),
              _block(const RewardsCard()),
              _block(const TasbihaHomeSlot()),
              _block(
                ZadSlots.homeDealsCarousel(
                  // The occasion's mark beside the title (HOME_REVIEW ٢),
                  // when its colours read on white.
                  occasion: switch (ref.watch(homeCampaignProvider)?.campaign) {
                    final c? when c.readableOnWhite => c,
                    _ => null,
                  },
                ),
              ),
              _block(const HomePicksStrip()),
              _block(const HomeSheinStrip()),
              _block(const HomeShopBlock()),
              _block(const SubscribePulseCard()),
              _block(const AdWeekCard()),
              _block(ZadSlots.homeTelegramBlocks()),
              _block(ZadSlots.homeInsightsSection(onOpenCamera: onOpenCamera)),
              // Replays the guided tour; last, so it never crowds the top.
              _block(const HomeTourButton()),
            ]),
          ),
        ),
      ],
    );
  }

  /// One block followed by the one gap Home uses; nothing at all while the
  /// block draws nothing.
  Widget _block(Widget child) =>
      ZadTrailingGap(gap: ZadSpacing.lg, child: child);

  Map<String, int> _readOpens(WidgetRef ref) {
    try {
      return ref.watch(screenOpensProvider);
    } on Object {
      return const <String, int>{};
    }
  }

  HomeSignals? _readSignals(WidgetRef ref) {
    try {
      return ref.watch(homeSignalsControllerProvider);
    } on Object {
      return null;
    }
  }

  bool _hasCriticalItems(WidgetRef ref) {
    try {
      final hasPantry = ref.watch(
        pantryControllerProvider.select(
          (v) => v.shortages.any((s) => s.priority == ShoppingPriority.high),
        ),
      );
      if (hasPantry) return true;
      final today = ref.read(nowProvider)();
      return ref.watch(
        pharmacyControllerProvider.select(
          (v) => v.medicines.any((m) {
            if (m.isFinishedCourse) return false;
            final exp = m.expiryDate;
            return m.isOutOfStock ||
                m.isRunningOut ||
                (exp != null && exp.isBefore(today));
          }),
        ),
      );
    } on Object {
      return false;
    }
  }

  /// What Zado says on a tap, from the one throttled engine (silent in kids
  /// mode, when switched off, and with reduced motion).
  String? _zadoLine(BuildContext context, WidgetRef ref) => ref
      .read(zadFourthWallProvider)
      .lineFor(
        FourthWallEvent.pointAtAction,
        l10n: context.l10n,
        reducedMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
      );

  /// A line under the scene, once, for the small hours and the early morning.
  String? _momentLine(BuildContext context, WidgetRef ref) {
    final zone = tz.getLocation(ref.read(accountTimeZoneProvider));
    final hour = tz.TZDateTime.from(ref.read(nowProvider)().toUtc(), zone).hour;
    return ref
        .read(zadFourthWallProvider)
        .lineFor(
          FourthWallEvent.clockHour,
          l10n: context.l10n,
          hour: hour,
          reducedMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
        );
  }

  /// One line of real money: what can be spent and how long it has to last.
  String _stateLine(BuildContext context, WidgetRef ref, BudgetView view) {
    final l10n = context.l10n;
    final snapshot = view.snapshot;
    final spendable = view.spendable;
    if (snapshot == null ||
        snapshot.cycleStart == null ||
        snapshot.cycleEnd == null ||
        spendable == null) {
      return l10n.homeStateIdle;
    }
    final days = math.max(
      1,
      _periodOf(snapshot).daysToLiveOn(ref.read(nowProvider)()),
    );
    return l10n.homeStateMoney(
      NumberFormat('#,##0.##', 'en').format(spendable < 0 ? 0 : spendable),
      currencyLabel(
        snapshot.currency,
        arabic: Localizations.localeOf(context).languageCode == 'ar',
      ),
      l10n.metricsDays(days),
    );
  }
}

/// The part of the day it is in the **account's** market zone, never the
/// device's (a customer in Cairo travelling through Dubai still wakes to
/// Cairo's morning).
HomeDayPhase homeDayPhaseNow(WidgetRef ref) {
  final now = ref.read(nowProvider)().toUtc();
  try {
    final zone = tz.getLocation(ref.watch(accountTimeZoneProvider));
    return homeDayPhaseOf(tz.TZDateTime.from(now, zone).hour);
  } on Object {
    // The SQL's own fallback zone (Africa/Cairo), as a fixed offset.
    return homeDayPhaseOf(now.add(const Duration(hours: 2)).hour);
  }
}

/// «عوالمك»: the sections, drawn per world.
/// Top-level look switcher (outside settings) with immediate save.
class _TopLookSwitcher extends ConsumerWidget {
  const new({this.onOpenVoice});

  final VoidCallback? onOpenVoice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(zadLookProvider);
    String label(ZadLook look) => switch (look) {
      ZadLook.calm => 'هادي',
      ZadLook.luxe => 'فاخر',
      ZadLook.living => 'بيت حي',
    };
    return Container(
      key: const ValueKey<String>('top-look-switcher'),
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
              child: ZadPressable(
                key: ValueKey<String>('top-look-${look.name}'),
                onPressed: () => ref.read(zadLookProvider.notifier).set(look),
                haptic: false,
                semanticLabel: label(look),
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

class _WorldsCard extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => ZadWorldCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          context.l10n.homeWorldsTitle,
          style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          context.l10n.homeWorldsHint,
          style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
        ),
        const SizedBox(height: ZadSpacing.md),
        const SectionsGrid(),
      ],
    ),
  );
}

/// The account's currency as the screen's language writes it.
String _currencyIn(BuildContext context, String currency) => currencyLabel(
  currency,
  arabic: Localizations.localeOf(context).languageCode == 'ar',
);

/// The card's period, taken from the snapshot the money came from.
///
/// Deliberately not recomputed: the server's `days_left` is what its
/// `daily_allowance_left` was divided by, and a card showing a different
/// number of days beside those figures would be quietly inconsistent.
BudgetPeriod _periodOf(BudgetSnapshot snapshot) => BudgetPeriod.fromServer(
  cycleStart: snapshot.cycleStart!,
  cycleEnd: snapshot.cycleEnd!,
  timeZone: snapshot.timeZone,
);

class _Budget extends ConsumerWidget {
  const new({required this.view});

  final BudgetView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = view.snapshot;

    // Nothing cached and nothing fetched yet — a genuinely empty first launch,
    // not a slow one. A snapshot without a cycle is treated the same way: its
    // figures were computed against a range it did not report, so there is
    // nothing honest to draw them beside.
    if (snapshot == null ||
        snapshot.cycleStart == null ||
        snapshot.cycleEnd == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: ZadEmptyState(
          icon: view.error != null ? ZadIcons.failed : ZadIcons.budget,
          title: view.error != null
              ? context.l10n.homeServerDown
              : context.l10n.homePreparing,
          message: view.error != null
              ? context.l10n.homeServerDownHint
              : context.l10n.homePreparingHint,
          tone: view.error != null
              ? ZadEmptyTone.problem
              : ZadEmptyTone.waiting,
        ),
      );
    }

    final period = _periodOf(snapshot);
    final now = ref.read(nowProvider)();
    final spendable = view.spendable;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ZadAppearOnEntry(
          // The money steps back as the list moves on (ZAD_PLAN ٢.٣), by size
          // only: faded over the light canvas, a dark occasion card turned a
          // muddy grey (seen on the emulator, 2026-11-10).
          child: ZadScrollShrink(
            minOpacity: 1,
            child: ZadBalanceCard(
              spendable: spendable,
              balance: view.balance,
              spent: view.spent,
              openingBalance: snapshot.openingBalance,
              committed: snapshot.committed,
              currency: _currencyIn(context, snapshot.currency),
              period: period,
              now: now,
              // Either the server has not confirmed this session's figures, or
              // a local write is still queued and the number on screen is this
              // device's arithmetic rather than the server's.
              isStale: view.isStale || view.pendingSpend > 0,
              // The occasion's colours, when a campaign runs and they read.
              gradient: campaignCardGradient(ref.watch(homeCampaignProvider)),
              glow: campaignCardGlow(ref.watch(homeCampaignProvider)),
              // Kotlin's tap opens WhyChangedSheet — «ليه الرقم اتغيّر؟».
              onTap: () => ZadScreens.openWhyChanged(context),
              onSetBudget: () => ZadScreens.showMonthlyLimitSheet(context),
              onQuickExpense: () => ZadScreens.showQuickExpenseSheet(context),
              onEditBalance: () => ZadScreens.showMonthlyLimitSheet(context),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (spendable != null) ...<Widget>[
          ZadAppearOnEntry(
            delayMs: 40,
            child: HomeMetricsDuo(
              spendable: spendable,
              daysLeft: math.max(1, period.daysToLiveOn(now)),
              event: _eventDay(ref, spendable, period.daysToLiveOn(now), now),
              currency: _currencyIn(context, snapshot.currency),
              payday: period.isCalendarMonth ? null : period.periodEnd,
            ),
          ),
          const SizedBox(height: 14),
        ],
        // ZAD_PLAN ٣.٤: how much of the spending Zad is seeing.
        if (spendCoverage(
              spent: snapshot.spent,
              cap: snapshot.openingBalance,
              capConfirmed: snapshot.limitConfirmed,
              cycleLengthDays: snapshot.cycleLengthDays,
              daysLeft: snapshot.daysLeft,
            )
            case final coverage?) ...<Widget>[
          ZadAppearOnEntry(
            delayMs: 50,
            child: CoverageNote(
              coverage: coverage,
              // Closing the day is what lets Zad see more tonight; the
              // sheet also links the bank.
              onTap: () => showCloseDaySheet(context, ref),
            ),
          ),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 14),
      ],
    );
  }

  /// The day's share once outings in the coming week are weighed in
  /// (الشريحة ٤٢). Null while the week's appointments load, or when none is
  /// an outing — the plain division then stands.
  ({EventDayBudget budget, String caption})? _eventDay(
    WidgetRef ref,
    double spendable,
    int daysLeft,
    DateTime now,
  ) {
    final outings = ref.watch(upcomingOutingsProvider).value;
    if (outings == null || outings.isEmpty) return null;
    final tz.Location zone;
    try {
      zone = tz.getLocation(ref.watch(accountTimeZoneProvider));
    } on Object {
      return null;
    }
    DateTime local(DateTime utc) => tz.TZDateTime.from(utc.toUtc(), zone);
    final e = eventDayBudget(
      spendable: spendable,
      daysLeft: daysLeft,
      appointments: outings,
      now: now,
      toLocal: local,
    );
    if (e == null) return null;
    final day = local(now).add(Duration(days: e.eventInDays));
    return (
      budget: e,
      caption: eventDayCaption(
        e,
        weekday: day.weekday,
        l10n: ref.read(zadL10nProvider),
      ),
    );
  }
}
