// One thing, one place. Every block the old and the new Home ever stacked is
// either on Home once, or on the page named here: a clean-up can neither lose
// one by accident nor quietly put it back on Home as well.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/app/shell/zad_chrome.dart';

const String _home = 'lib/features/home/presentation';

/// What Home shows, each written once in its sources.
const List<String> _onHome = <String>[
  'InteractiveHouseMap',
  'HomeMoneyCard',
  'SalaryAskCard',
  '_GuideDoors',
  'HomeFigures',
  'HomeNowCard',
  '_HomeTiles',
  'HomeOfflineBanner',
  'FxExcludedNotice',
  'AiAlertBannerSlot',
  'stuckNotificationsSlot',
  'homeProposalsSection',
  'ErrandInboxBlock',
  'RescueCard',
  'RescuePlanCard',
  'QuietModeBanner',
  'OutOfAttemptsCard',
  'GroceryPurchasePromptHost',
  'TravelBannerSlot',
  'CloseDayCard',
  'TodayRanked',
  'HomeTodayCard',
  'TripCardSlot',
  'MyTripsCard',
  'HomeFamilyStrip',
  'homeInsightsSection',
  'HomeModeSuggestCard',
  'InventoryCheckInSlot',
  'WhoAreYouCard',
  'PrayerModeAskCard',
  'homeTelegramBlocks',
  'HomeActivationSlot',
  'ZadStatusCard',
  'HomeSheinStrip',
  'homeDealsCarousel',
  'HomePicksStrip',
  'BirthdayCelebration',
  'OccasionCardSlot',
  'CampaignBannerSlot',
  'CampaignStoriesStrip',
  'ZadNativeAd',
  'AdWeekCard',
  'SubscribePulseCard',
  'RewardsCard',
];

/// Written twice: the server's ranking may lift it to the top, and then the
/// usual place leaves it out; and the shops nearby stand in for أمازون.
const Set<String> _liftable = <String>{
  'UrgentRecipeSlot',
  'HomeShopTabs',
  'HomeShopBlock',
};

/// What left Home, and the page that has it now.
const Map<String, String> _elsewhere = <String, String>{
  // الفلوس
  'SavedCardSlot': 'lib/features/budget/presentation/budget_world.dart',
  'WeekCard': 'lib/features/budget/presentation/budget_world.dart',
  'BudgetDaily': 'lib/features/budget/presentation/budget_world.dart',
  'MoneyStatusCard': 'lib/features/budget/presentation/budget_world.dart',
  'brokeModeSlot': 'lib/features/budget/presentation/budget_world.dart',
  'savingsChallengeSlot': 'lib/features/budget/presentation/budget_world.dart',
  'BudgetTransactionsSection':
      'lib/features/budget/presentation/budget_world.dart',
  'openWhyChanged':
      'lib/features/budget/presentation/budget_available_card.dart',
  // العيلة
  'FamilyStockCard': 'lib/features/family/presentation/family_hub.dart',
  // عقل زاد
  'DailyBriefCard': 'lib/features/brain/presentation/brain_hub_screen.dart',
  // أسعار النهارده
  'LiveMarketTickerSlot': 'lib/features/prices/presentation/prices_screen.dart',
  // شيف زاد
  'addMissingToList':
      'lib/features/recipes/presentation/recipe_detail_screen.dart',
  // حسابي
  'showGuidedTour': 'lib/features/profile/presentation/account_pages.dart',
  'showExplainerVideo': 'lib/features/profile/presentation/account_pages.dart',
};

String _read(String path) => File(path).readAsStringSync();

int _uses(String source, String name) =>
    RegExp('(?<!class )(?<![A-Za-z])${RegExp.escape(name)}\\(')
        .allMatches(source)
        .length;

void main() {
  final today = _read('$_home/today_page.dart');
  final shop = _read('$_home/home_shop_tabs.dart');

  test('each block of Home is there, and there once', () {
    for (final name in _onHome) {
      expect(_uses(today, name) + _uses(shop, name), 1, reason: name);
    }
    for (final name in _liftable) {
      expect(_uses(today, name) + _uses(shop, name), 2, reason: name);
    }
  });

  test('what left Home is on its own page, and no longer on Home', () {
    for (final MapEntry(key: name, value: page) in _elsewhere.entries) {
      expect(_read(page), contains(name), reason: '$name left $page');
      expect(_uses(today, name), 0, reason: '$name is back on Home');
    }
  });

  test('the menu has a door for every section and every room', () {
    final doors = <String>{for (final e in zadHouseMapEntries) e.id};
    expect(
      doors,
      containsAll(<String>[
        'home',
        'budget',
        'inventory',
        'family',
        'companion',
        'assistant',
        'appointments',
        'places',
        'subscriptions',
        'premium',
        'shopping',
        'pharmacy',
        'maintenance',
        'documents',
        'deals',
        'tasbiha',
        'notifications',
        'profile',
        'settings',
        'all_sections',
      ]),
    );
  });
}
