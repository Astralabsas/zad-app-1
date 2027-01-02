/// «النهارده»: the house, the money, what waits for an answer, the day, one
/// shopping section, and the page's buttons docked under it all.
///
/// Each thing has one place (owner, 2026-12-23: «الواجهة بقت متاهة»): nothing
/// here repeats what the house already says, what has a page of its own is on
/// that page, and of the cards that ask, celebrate or offer, one shows at a
/// time. A card that is not here is in `_elsewhere` of
/// `test/architecture/home_parity_test.dart`, with the page it is on.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' show TemplateType;
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/components/zad_first_shown.dart';
import 'package:zad/core/design/components/zad_trailing_gap.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/features/home/application/home_lead.dart';
import 'package:zad/features/home/data/home_plan_remote.dart';
import 'package:zad/features/home/presentation/all_sections_screen.dart';
import 'package:zad/features/home/presentation/bank_listening_pill.dart';
import 'package:zad/features/home/presentation/birthday_celebration.dart';
import 'package:zad/features/home/presentation/campaign_banner.dart';
import 'package:zad/features/home/presentation/campaign_stories.dart';
import 'package:zad/features/home/presentation/close_day_card.dart';
import 'package:zad/features/home/presentation/errand_inbox_block.dart';
import 'package:zad/features/home/presentation/glance_cards.dart'
    show nextDoseOf;
import 'package:zad/features/home/presentation/grocery_purchase_prompt.dart';
import 'package:zad/features/home/presentation/home_activation_card.dart';
import 'package:zad/features/home/presentation/home_family_strip.dart';
import 'package:zad/features/home/presentation/home_mode_suggest_card.dart';
import 'package:zad/features/home/presentation/home_needs.dart';
import 'package:zad/features/home/presentation/home_offline_banner.dart';
import 'package:zad/features/home/presentation/home_plan_card.dart';
import 'package:zad/features/home/presentation/home_shop_tabs.dart';
import 'package:zad/features/home/presentation/home_today_card.dart';
import 'package:zad/features/home/presentation/house_scene.dart';
import 'package:zad/features/home/presentation/interactive_house_map.dart';
import 'package:zad/features/home/presentation/inventory_check_in_card.dart';
import 'package:zad/features/home/presentation/occasion_card.dart';
import 'package:zad/features/home/presentation/prayer_mode_ask_card.dart';
import 'package:zad/features/home/presentation/quiet_banner.dart';
import 'package:zad/features/home/presentation/rescue_card.dart';
import 'package:zad/features/home/presentation/rescue_plan_card.dart';
import 'package:zad/features/home/presentation/salary_ask_card.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/features/home/presentation/subscribe_pulse_card.dart';
import 'package:zad/features/home/presentation/travel_banner.dart';
import 'package:zad/features/home/presentation/trip_card.dart';
import 'package:zad/features/home/presentation/under_header_list.dart';
import 'package:zad/features/home/presentation/urgent_recipe_card.dart';
import 'package:zad/features/home/presentation/who_are_you_card.dart';
import 'package:zad/features/home/presentation/zad_budget_card.dart';
import 'package:zad/features/home/presentation/zad_status_card.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';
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
import 'package:zad/shared/onboarding/presentation/explainer_video.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/quota/presentation/ad_week_card.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_card.dart';
import 'package:zad/shared/quota/presentation/rewards_card.dart';
import 'package:zad/shared/staff/my_trips_card.dart';
import 'package:zad/shared/worlds/application/world_views.dart'
    show todayViewProvider;
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/domain/today_view.dart';
import 'package:zad/shared/worlds/presentation/page_actions.dart';
import 'package:zad/shared/worlds/world_row.dart';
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
    final l = context.l10n;
    // Loading, error or a missing RPC: no ranked cards, the layout as before.
    final ranked = rankedKinds(
      ref.watch(todayViewProvider).value ?? const <TodayCard>[],
    );
    bool leads(String kind) => ranked.any((c) => c.kind == kind);
    final look = ref.watch(zadLookProvider);
    final living = look == ZadLook.living;
    final child = ref.watch(zadStatusChildProvider);
    return ZadDocked(
      actions: ZadPageActions(
        photoKey: ZadTourKeys.camera,
        photo: onCamera == null
            ? null
            : (label: l.actionPhoto, hint: l.navCamera, onTap: onCamera!),
        onTalk: onZadoTap,
        add: (
          label: l.txExpense,
          hint: l.quickExpense,
          onTap: () => ZadScreens.showQuickExpenseSheet(context),
        ),
      ),
      child: RefreshIndicator(
        onRefresh: () {
          ref.invalidate(homePlanProvider);
          return onRefresh();
        },
        child: UnderHeaderList(
          key: const PageStorageKey<String>('today'),
          padding: EdgeInsets.only(
            top: living ? 0 : ZadSpacing.lg,
            bottom: ZadSpacing.lg,
          ),
          children: <Widget>[
            // 1. Where things stand: the house, the money, the way in.
            if (living) ...<Widget>[
              // Edge to edge: no gutter, no card around the house. It says
              // what matters now and what each room is short of, so no card
              // under it says that again.
              ZadTrailingGap(
                gap: ZadSpacing.lg,
                child: InteractiveHouseMap(
                  onAsk: onZadoTap,
                  pose: pose,
                  header: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      ZadSpacing.gutter,
                      ZadSpacing.md,
                      ZadSpacing.gutter,
                      0,
                    ),
                    child: _Hello(greeting: greeting),
                  ),
                ),
              ),
            ] else
              _block(
                _Hello(greeting: greeting, pose: pose, onZadoTap: onZadoTap),
              ),
            _block(const HomeMoneyCard()),
            _block(const SalaryAskCard()),
            if (!living) ...<Widget>[
              _block(const HomeFigures()),
              _block(const HomeNowCard()),
            ],
            // What the family agreed for today, before any door to a section.
            if (!child) _block(const HomePlanCard()),
            _block(_HomeTiles(look: look)),
            _block(const _GuideDoors()),
            _block(const HomeOfflineBanner()),
            _block(const FxExcludedNotice()),
            // 2. Waiting for an answer, or wrong right now: each draws nothing
            // otherwise.
            _block(const AiAlertBannerSlot()),
            _block(ZadSlots.stuckNotificationsSlot()),
            _block(ZadSlots.homeProposalsSection()),
            if (!child) _block(const ErrandInboxBlock()),
            _block(const RescueCard()),
            if (!leads('budget')) _block(_rescuePlan(ref)),
            _block(const QuietModeBanner()),
            _block(const OutOfAttemptsCard()),
            _block(const GroceryPurchasePromptHost()),
            _block(const TravelBannerSlot()),
            _block(const CloseDayCard()),
            Padding(
              padding: _gutter,
              child: TodayRanked(cards: ranked),
            ),
            // 3. The day.
            _block(HomeTodayCard(skipNow: !living)),
            if (!leads('expiring')) _block(const UrgentRecipeSlot()),
            _block(const TripCardSlot()),
            _block(const MyTripsCard()),
            _block(const HomeFamilyStrip()),
            // Shopping, in one place, with the day's things: at the foot of the
            // page nobody reached it. The server's ranking may lift it higher.
            if (!leads('affiliate')) _block(const HomeShopTabs()),
            _block(ZadSlots.homeInsightsSection(onOpenCamera: onCamera)),
            // 4. One question about the customer at a time; the next one comes
            // when this one is answered. The set-up steps come last: they stay
            // until all four are done.
            _block(
              ZadFirstShown(
                children: <Widget>[
                  const HomeModeSuggestCard(),
                  const InventoryCheckInSlot(),
                  const WhoAreYouCard(),
                  const PrayerModeAskCard(),
                  ZadSlots.homeTelegramBlocks(),
                  const HomeActivationSlot(),
                ],
              ),
            ),
            // One way to more attempts, kept well above the page's ad.
            _block(
              const ZadFirstShown(
                children: <Widget>[
                  AdWeekCard(),
                  SubscribePulseCard(),
                  RewardsCard(),
                ],
              ),
            ),
            // One line: what works on this phone, and what needs a fix.
            _block(const ZadStatusCard()),
            // 5. One occasion, and the page's one ad, last.
            _block(
              const ZadFirstShown(
                children: <Widget>[
                  BirthdayCelebration(),
                  OccasionCardSlot(),
                  CampaignBannerSlot(),
                  CampaignStoriesStrip(),
                ],
              ),
            ),
            // The cards above can be empty: this gap keeps a finger off the ad.
            const SizedBox(height: 56),
            _block(const ZadNativeAd(templateType: TemplateType.medium)),
          ],
        ),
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

/// The greeting and the day. In the living look Zado stands in the house
/// itself, so [pose] is left out and the words follow its sky.
class _Hello extends ConsumerWidget {
  const new({required this.greeting, this.pose, this.onZadoTap});

  final String greeting;
  final CompanionState? pose;
  final VoidCallback? onZadoTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.read(nowProvider)().toLocal();
    final overSky = pose == null;
    final night = overSky && HouseSky.at(now.hour) == HouseSky.night;
    return Row(
      children: <Widget>[
        if (pose case final pose?) ...<Widget>[
          CompanionOrb(state: pose, size: 64, onTap: onZadoTap),
          const SizedBox(width: ZadSpacing.md),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                greeting,
                maxLines: overSky ? 2 : null,
                overflow: overSky ? TextOverflow.ellipsis : null,
                style: ZadType.headlineMedium.copyWith(
                  color: overSky
                      ? (night ? Colors.white : const Color(0xFF23201A))
                      : null,
                ),
              ),
              Text(
                DateFormat.MMMMEEEEd(context.dateLocale).format(now),
                maxLines: overSky ? 1 : null,
                style: ZadType.bodyMedium.copyWith(
                  color: overSky
                      ? (night ? Colors.white70 : const Color(0xFF3F4A45))
                      : ZadColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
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

/// The doors the house has no room for, each always in the same place.
const List<String> _livingTiles = <String>[
  'chef',
  'appointments',
  'prices',
  'offers',
  'nearby',
  'savings',
  'prayer',
  'games',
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

/// The sections of the home page, with the way to all of them.
class _HomeTiles extends ConsumerWidget {
  const new({required this.look});

  final ZadLook look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final byId = <String, ZadSection>{for (final s in zadSections) s.id: s};
    List<ZadSection> visible(Iterable<ZadSection> all) => <ZadSection>[
      for (final s in all)
        if (s.visibleWhen?.call(ref) ?? true) s,
    ];
    if (look == ZadLook.living) {
      return ZadCard(
        child: _titled(
          context,
          context.l10n.homeSectionsTitle,
          SectionsGrid(
            sections: visible(<ZadSection>[
              for (final id in _livingTiles) byId[id]!,
            ]),
          ),
        ),
      );
    }
    final luxe = look == ZadLook.luxe;
    final picks = luxe ? _luxeTiles : _calmTiles;
    var opens = const <String, int>{};
    try {
      opens = ref.watch(screenOpensProvider);
    } on Object {
      // The design's order stands.
    }
    final top = topSectionsByOpens(
      visible(<ZadSection>[
        for (final id in picks) byId[id]!,
        for (final s in zadHomeSections)
          if (!picks.contains(s.id)) s,
      ]),
      (s) => s.id,
      opens,
      limit: picks.length,
    );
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
            art: ZadIconArt.puzzle,
            open: showAllSectionsScreen,
          ),
      ],
    );
    return luxe
        ? _titled(context, context.l10n.homeMostUsed, grid)
        : ZadCard(child: grid);
  }

  static Widget _titled(BuildContext context, String title, Widget grid) =>
      Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: ZadType.titleSmall.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey<String>('today-all-sections'),
                onPressed: () => unawaited(showAllSectionsScreen(context)),
                child: Text(context.l10n.allSectionsTitle),
              ),
            ],
          ),
          grid,
        ],
      );
}

/// «فيديو عن زاد» and «جولة في زاد», side by side. The video speaks Arabic
/// only; in another language the tour has the row.
class _GuideDoors extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget door(
      String key,
      ZadIconArt art,
      Color color,
      String label,
      Future<void> Function(BuildContext) open,
    ) => Expanded(
      child: ZadCard(
        key: ValueKey<String>(key),
        padding: const EdgeInsets.all(ZadSpacing.md),
        onTap: () => unawaited(open(context)),
        child: Row(
          spacing: ZadSpacing.sm,
          children: <Widget>[
            ZadWorldTile(color: color, child: ZadArt.icon(art, size: 30)),
            Expanded(
              child: Text(
                label,
                style: ZadType.labelLarge.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ZadSpacing.sm,
        children: <Widget>[
          if (explainerSpeaks(Localizations.localeOf(context)))
            door(
              'home-video',
              ZadIconArt.clapper,
              ZadSectionAccent.violet,
              l.tourVideo,
              showExplainerVideo,
            ),
          door(
            'home-tour',
            ZadIconArt.compass,
            ZadSectionAccent.amber,
            l.tourOpen,
            ZadScreens.showGuidedTour,
          ),
        ],
      ),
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
    final item =
        homeNowItem(homeTodayItems(context, ref), leadKind: lead?.kind) ??
        // The server leads with an appointment the list has not read yet.
        (lead?.kind == 'appointment'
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
            : null);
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

/// The money in hand, with «سجّل مصروف» and the pencil that changes the
/// budget on the card itself.
class HomeMoneyCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final money = ref.watch(budgetControllerProvider);
    final balance = money.balance;
    final snap = money.snapshot;
    final fmt = NumberFormat('#,##0', 'en');
    String n(num v) => fmt.format(v);
    final currency = currencyLabel(
      snap?.currency ?? '',
      arabic: Localizations.localeOf(context).languageCode == 'ar',
    );
    String cash(num v) => '${formatMoney(v, currency)} $currency'.trim();
    final cycle = snap?.cycleLengthDays ?? 0;
    final left = snap?.daysLeft ?? 0;
    final room = money.spent + (balance ?? 0);
    void edit() => unawaited(ZadScreens.showMonthlyLimitSheet(context));
    // With no budget yet, the card is the way to set one.
    void details() => balance == null
        ? edit()
        : ref.read(shellNavigationProvider.notifier).open(ShellTab.money);
    return KeyedSubtree(
      // The journeys look for the money figure by this key.
      key: const ValueKey<String>('figure-money'),
      child: ZadBudgetCard(
        tokens: zadLookTokens(ref.watch(zadLookProvider)),
        title: l.homeFigureMoney,
        // "≈" until the server confirms it, as on the money page.
        amount: balance == null
            ? '—'
            : '${money.isStale || money.pendingSpend > 0 ? '≈ ' : ''}'
                  '${n(balance)}',
        currency: currency,
        spentShare: room > 0 ? money.spent / room : 0,
        todayShare: cycle > 0 ? (cycle - left) / cycle : 0,
        todayLabel: l.budgetCardToday,
        figures: <(String, String)>[
          (l.budgetCardSpent, cash(money.spent)),
          (l.budgetCardReserved, cash(snap?.committed ?? 0)),
          (l.budgetCardDaysLeft, '$left'),
        ],
        primaryLabel: l.budgetCardLog,
        onPrimary: () => ZadScreens.showQuickExpenseSheet(context),
        secondaryLabel: l.budgetCardDetails,
        onSecondary: details,
        editLabel: l.financesEditBalance,
        onEdit: edit,
        onTap: details,
      ),
    );
  }
}

/// Shopping and doses: one number each, each opening its own place. The
/// living look has them on the house's rooms.
class HomeFigures extends ConsumerWidget {
  /// Creates the row.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final toBuy = ref.watch(homeNeedsProvider.select((v) => v.length));
    final now = ref.read(nowProvider)();
    final doses = ref.watch(
      pharmacyControllerProvider.select(
        (v) => v.today.where((s) => nextDoseOf([s], now) != null).length,
      ),
    );
    return IntrinsicHeight(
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
    final child = ref.watch(isChildRoleProvider);
    final out = <Widget>[];
    for (final c in cards) {
      final w =
          widgetFor?.call(c) ??
          switch (c.kind) {
            'expiring' => const UrgentRecipeSlot(),
            'affiliate' => child ? null : const HomeShopTabs(),
            'budget' => TodayPage._rescuePlan(ref),
            // A shortage, a dose and an appointment are rows of «النهارده».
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
