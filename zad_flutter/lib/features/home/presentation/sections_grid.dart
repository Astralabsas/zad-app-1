/// Every section of the app, in one list — Kotlin's `zadAppSections`, which
/// feeds both Home's grid and the "المزيد" sheet so the two cannot drift.
///
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/close_day_card.dart'
    show kCloseDayFromHour;
import 'package:zad/features/home/presentation/look_switcher.dart';
import 'package:zad/shared/day_close/application/day_close_controller.dart';
import 'package:zad/shared/day_close/presentation/close_day_sheet.dart';
import 'package:zad/shared/family_vault/application/family_vault_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/touched_sections.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Kotlin's `ZadSectionAccent`, light values: a tile's icon colour, with its
/// container at 12%.
abstract final class ZadSectionAccent {
  /// Emerald.
  static const Color emerald = Color(0xFF047857);

  /// Amber.
  static const Color amber = Color(0xFFB45309);

  /// Violet.
  static const Color violet = Color(0xFF6D28D9);

  /// Blue.
  static const Color blue = Color(0xFF1D4ED8);

  /// Indigo.
  static const Color indigo = Color(0xFF4338CA);

  /// Rose.
  static const Color rose = Color(0xFFBE123C);

  /// Teal.
  static const Color teal = Color(0xFF0F766E);

  /// Slate.
  static const Color slate = Color(0xFF334155);

  /// Brown.
  static const Color brown = Color(0xFF92400E);

  /// Green.
  static const Color green = Color(0xFF15803D);
}

/// Which badge a section carries, if any.
enum SectionBadge {
  /// None.
  none,

  /// Pantry lines that need buying.
  shortages,

  /// Shopping lines not bought yet.
  shopping,

  /// Subscriptions renewing within a week.
  renewals,
}

/// One section.
@immutable
class ZadSection {
  /// Creates a section.
  const new({
    required this.id,
    required this.icon,
    required this.label,
    required this.accent,
    required this.open,
    required this.group,
    this.badge = SectionBadge.none,
    this.art,
    this.visibleWhen,
    this.onHome = true,
  });

  /// Kotlin's route name, for deep links later.
  final String id;

  /// Its icon.
  final IconData icon;

  /// Its name, in the app's language.
  final String Function(ZadL10n) label;

  /// Its colour.
  final Color accent;

  /// Opens it.
  final Future<void> Function(BuildContext context) open;

  /// Its badge.
  final SectionBadge badge;

  /// The room it sits in on «كل الأقسام».
  final ZadSectionGroup group;

  /// Its coloured picture on «كل الأقسام»; the home tile's own when null.
  final ZadIconArt? art;

  /// Hides it for a customer it is not for (a child, a switched-off feature);
  /// null means everyone.
  final bool Function(WidgetRef ref)? visibleWhen;

  /// Whether Home's grid draws it. The sections added with the rooms live on
  /// «كل الأقسام» only, so Home does not grow.
  final bool onHome;
}

/// The rooms of «كل الأقسام», in the order they are drawn.
enum ZadSectionGroup {
  /// الفلوس.
  money,

  /// الأكل.
  kitchen,

  /// التسوق.
  shopping,

  /// الصحة.
  health,

  /// العيلة.
  family,

  /// البيت.
  home,

  /// هدوء.
  calm,

  /// زاد وحسابي.
  zad;

  /// Its name, in the app's language.
  String label(ZadL10n l) => switch (this) {
    money => l.sectionGroupMoney,
    kitchen => l.sectionGroupKitchen,
    shopping => l.sectionGroupShopping,
    health => l.sectionGroupHealth,
    family => l.sectionGroupFamily,
    home => l.sectionGroupHome,
    calm => l.sectionGroupCalm,
    zad => l.sectionGroupZad,
  };
}

// The sections' names, resolved in the app's language when drawn.
String _sectionPantry(ZadL10n l) => l.sectionPantry;
String _drawerShopping(ZadL10n l) => l.drawerShopping;
String _drawerAppointments(ZadL10n l) => l.drawerAppointments;
String _drawerPlaces(ZadL10n l) => l.drawerPlaces;
String _drawerPrayer(ZadL10n l) => l.prayerTitle;
String _navFamily(ZadL10n l) => l.navFamily;
String _sectionBudget(ZadL10n l) => l.sectionBudget;
String _sectionSubscriptions(ZadL10n l) => l.sectionSubscriptions;
String _drawerPharmacy(ZadL10n l) => l.drawerPharmacy;
String _drawerTasbiha(ZadL10n l) => l.drawerTasbiha;
String _drawerMaintenance(ZadL10n l) => l.drawerMaintenance;
String _drawerDocuments(ZadL10n l) => l.drawerDocuments;
String _drawerCompanion(ZadL10n l) => l.drawerCompanion;
String _drawerBrain(ZadL10n l) => l.drawerBrain;
String _drawerNotifications(ZadL10n l) => l.drawerNotifications;
String _sectionStatement(ZadL10n l) => l.sectionStatement;
String _sectionPlans(ZadL10n l) => l.sectionPlans;
String _drawerAccount(ZadL10n l) => l.drawerAccount;
String _worldGames(ZadL10n l) => ZadWorld.games.label(l);
String _worldPrices(ZadL10n l) => ZadWorld.prices.label(l);
String _worldOffers(ZadL10n l) => ZadWorld.offers.label(l);
String _worldAch(ZadL10n l) => ZadWorld.ach.label(l);
String _worldTx(ZadL10n l) => ZadWorld.tx.label(l);
String _worldChef(ZadL10n l) => ZadWorld.chef.label(l);
String _drawerSavings(ZadL10n l) => l.drawerSavings;
String _drawerNearby(ZadL10n l) => l.drawerNearby;
String _glucoseTitle(ZadL10n l) => l.glTitle;
String _smartHome(ZadL10n l) => l.smartHomeChip;
String _vaultTitle(ZadL10n l) => l.vaultTitle;
String _insights(ZadL10n l) => l.brainCardAnalysisTitle;
String _familyChat(ZadL10n l) => l.familyChatCardTitle;
String _emergency(ZadL10n l) => l.emergencyCardTitle;
String _closeDay(ZadL10n l) => l.homeCloseDay;
String _privateSpace(ZadL10n l) => l.psTitle;
String _agentLog(ZadL10n l) => l.brainCardLogTitle;
String _memory(ZadL10n l) => l.brainCardMemoryTitle;
String _look(ZadL10n l) => l.zadLookTitle;
String _proposals(ZadL10n l) => l.proposalsTitle;
String _bankLink(ZadL10n l) => l.sectionBankLink;
String _pattern(ZadL10n l) => l.patternTitle;
String _healthContext(ZadL10n l) => l.hcTitle;
String _knowZad(ZadL10n l) => l.acctKnow;

/// The sections, in Kotlin's order (`zadAppSections`, ZadSectionsGrid.kt) —
/// the same fifteen, with the same Material glyphs and accents. «نصايح زاد»
/// is gone (owner, 2026-10-27): the brain says its tips in the brief and the
/// notifications. The first eight are the most used.
final List<ZadSection> zadSections = <ZadSection>[
  const ZadSection(
    id: 'inventory',
    group: ZadSectionGroup.kitchen,
    icon: Icons.inventory_2,
    label: _sectionPantry,
    accent: ZadSectionAccent.emerald,
    badge: SectionBadge.shortages,
    open: _openInventoryTab,
  ),
  ZadSection(
    id: 'shopping',
    group: ZadSectionGroup.shopping,
    icon: Icons.shopping_cart,
    label: _drawerShopping,
    accent: ZadSectionAccent.amber,
    badge: SectionBadge.shopping,
    open: (c) => ZadScreens.showHouseholdSection(c, HouseholdSection.shopping),
  ),
  // مواعيدي third: Kotlin's "a feature for the things that matter" order.
  ZadSection(
    id: 'appointments',
    group: ZadSectionGroup.health,
    icon: Icons.event_note,
    label: _drawerAppointments,
    accent: ZadSectionAccent.teal,
    open: ZadScreens.showAppointmentsScreen,
  ),
  ZadSection(
    id: 'prayer',
    group: ZadSectionGroup.calm,
    icon: Icons.mosque,
    label: _drawerPrayer,
    accent: ZadSectionAccent.violet,
    open: ZadScreens.showPrayerScreen,
  ),
  ZadSection(
    id: 'places',
    group: ZadSectionGroup.home,
    icon: Icons.place,
    label: _drawerPlaces,
    accent: ZadSectionAccent.teal,
    open: ZadScreens.showMyPlaces,
  ),
  const ZadSection(
    id: 'family',
    group: ZadSectionGroup.family,
    icon: Icons.family_restroom,
    label: _navFamily,
    accent: ZadSectionAccent.violet,
    open: _openFamily,
  ),
  const ZadSection(
    id: 'budget',
    group: ZadSectionGroup.money,
    icon: Icons.bar_chart,
    label: _sectionBudget,
    accent: ZadSectionAccent.blue,
    open: _openMoneyTab,
  ),
  ZadSection(
    id: 'subscriptions',
    group: ZadSectionGroup.money,
    icon: Icons.credit_card,
    label: _sectionSubscriptions,
    accent: ZadSectionAccent.indigo,
    badge: SectionBadge.renewals,
    open: ZadScreens.showSubscriptionsScreen,
  ),
  ZadSection(
    id: 'pharmacy',
    group: ZadSectionGroup.health,
    icon: Icons.local_pharmacy,
    label: _drawerPharmacy,
    accent: ZadSectionAccent.rose,
    open: (c) => ZadScreens.showHouseholdSection(c, HouseholdSection.pharmacy),
  ),
  ZadSection(
    id: 'tasbiha',
    group: ZadSectionGroup.calm,
    icon: Icons.yard,
    label: _drawerTasbiha,
    accent: ZadSectionAccent.green,
    open: ZadScreens.showTasbihaScreen,
  ),
  ZadSection(
    id: 'maintenance',
    group: ZadSectionGroup.home,
    icon: Icons.build,
    label: _drawerMaintenance,
    accent: ZadSectionAccent.brown,
    open: ZadScreens.showMaintenanceScreen,
  ),
  ZadSection(
    id: 'documents',
    group: ZadSectionGroup.home,
    icon: Icons.badge_outlined,
    label: _drawerDocuments,
    accent: ZadSectionAccent.slate,
    open: ZadScreens.showDocumentsScreen,
  ),
  ZadSection(
    id: 'companion',
    group: ZadSectionGroup.calm,
    icon: Icons.pets_rounded,
    label: _drawerCompanion,
    accent: ZadSectionAccent.amber,
    open: ZadScreens.showCompanionStudio,
  ),
  const ZadSection(
    id: 'assistant',
    group: ZadSectionGroup.zad,
    icon: Icons.psychology,
    label: _drawerBrain,
    accent: ZadSectionAccent.teal,
    open: _openAssistantTab,
  ),
  ZadSection(
    id: 'notifications',
    group: ZadSectionGroup.zad,
    icon: Icons.notifications,
    label: _drawerNotifications,
    accent: ZadSectionAccent.amber,
    open: ZadScreens.showNotificationCenter,
  ),
  ZadSection(
    id: 'statement',
    group: ZadSectionGroup.money,
    icon: Icons.receipt_long,
    label: _sectionStatement,
    accent: ZadSectionAccent.slate,
    open: ZadScreens.showStatementImportScreen,
  ),
  ZadSection(
    id: 'premium',
    group: ZadSectionGroup.zad,
    icon: Icons.star,
    label: _sectionPlans,
    accent: ZadSectionAccent.amber,
    open: ZadScreens.showPaywallScreen,
  ),
  ZadSection(
    id: 'profile',
    group: ZadSectionGroup.zad,
    icon: Icons.person,
    label: _drawerAccount,
    accent: ZadSectionAccent.slate,
    open: ZadScreens.showProfileScreen,
  ),
  // Worlds that had a screen but no way in from Home (release audit,
  // 2026-11-22). chef/tx/chat are already reached by the bar's tabs.
  ZadSection(
    id: 'prices',
    group: ZadSectionGroup.shopping,
    icon: Icons.sell,
    label: _worldPrices,
    accent: ZadSectionAccent.green,
    open: ZadScreens.showPricesScreen,
  ),
  ZadSection(
    id: 'offers',
    group: ZadSectionGroup.shopping,
    icon: Icons.card_giftcard,
    label: _worldOffers,
    accent: ZadSectionAccent.amber,
    open: ZadScreens.showOffersScreen,
  ),
  ZadSection(
    id: 'achievements',
    group: ZadSectionGroup.family,
    icon: Icons.star,
    label: _worldAch,
    accent: ZadSectionAccent.amber,
    open: ZadScreens.showAchievementsScreen,
  ),
  ZadSection(
    id: 'games',
    group: ZadSectionGroup.family,
    icon: Icons.sports_esports,
    label: _worldGames,
    accent: ZadSectionAccent.blue,
    open: ZadScreens.showGamesHub,
  ),
  // The rooms' own sections: each has a screen, none is drawn on Home.
  ZadSection(
    id: 'transactions',
    icon: Icons.receipt,
    label: _worldTx,
    accent: ZadSectionAccent.blue,
    group: ZadSectionGroup.money,
    art: ZadIconArt.receipt,
    onHome: false,
    open: (c) async => ProviderScope.containerOf(
      c,
      listen: false,
    ).read(shellNavigationProvider.notifier).open(ShellTab.transactions),
  ),
  ZadSection(
    id: 'savings',
    icon: Icons.savings,
    label: _drawerSavings,
    accent: ZadSectionAccent.green,
    group: ZadSectionGroup.money,
    art: ZadIconArt.jar,
    onHome: false,
    open: ZadScreens.showFamilySavingsScreen,
  ),
  ZadSection(
    id: 'chef',
    icon: Icons.restaurant,
    label: _worldChef,
    accent: ZadSectionAccent.amber,
    group: ZadSectionGroup.kitchen,
    art: ZadIconArt.pot,
    onHome: false,
    open: (c) => ZadScreens.showHouseholdSection(c, HouseholdSection.recipes),
  ),
  ZadSection(
    id: 'nearby',
    icon: Icons.storefront,
    label: _drawerNearby,
    accent: ZadSectionAccent.teal,
    group: ZadSectionGroup.shopping,
    art: ZadIconArt.store,
    onHome: false,
    open: ZadScreens.showNearbyStores,
  ),
  ZadSection(
    id: 'glucose',
    icon: Icons.water_drop,
    label: _glucoseTitle,
    accent: ZadSectionAccent.rose,
    group: ZadSectionGroup.health,
    art: ZadIconArt.drop,
    onHome: false,
    open: ZadScreens.showGlucoseScreen,
  ),
  ZadSection(
    id: 'smart_home',
    icon: Icons.home,
    label: _smartHome,
    accent: ZadSectionAccent.indigo,
    group: ZadSectionGroup.home,
    art: ZadIconArt.house,
    onHome: false,
    // Adults only, as the household screen's own chip.
    visibleWhen: _adultOnly,
    open: (c) => ZadScreens.showHouseholdSection(c, HouseholdSection.devices),
  ),
  ZadSection(
    id: 'family_vault',
    icon: Icons.lock,
    label: _vaultTitle,
    accent: ZadSectionAccent.slate,
    group: ZadSectionGroup.home,
    art: ZadIconArt.shield,
    onHome: false,
    visibleWhen: _vaultOn,
    open: ZadScreens.showFamilyVaultScreen,
  ),
  // The doors the design's rooms name that only lived inside other pages.
  ZadSection(
    id: 'insights',
    icon: Icons.insights,
    label: _insights,
    accent: ZadSectionAccent.blue,
    group: ZadSectionGroup.money,
    art: ZadIconArt.chart,
    onHome: false,
    open: ZadScreens.showIntelligenceScreen,
  ),
  ZadSection(
    id: 'family_chat',
    icon: Icons.forum,
    label: _familyChat,
    accent: ZadSectionAccent.violet,
    group: ZadSectionGroup.family,
    art: ZadIconArt.chat,
    onHome: false,
    open: ZadScreens.showFamilyChat,
  ),
  ZadSection(
    id: 'emergency',
    icon: Icons.medical_services_outlined,
    label: _emergency,
    accent: ZadSectionAccent.rose,
    group: ZadSectionGroup.family,
    art: ZadIconArt.heart,
    onHome: false,
    open: ZadScreens.showEmergencyCard,
  ),
  const ZadSection(
    id: 'close_day',
    icon: Icons.nightlight_round,
    label: _closeDay,
    accent: ZadSectionAccent.indigo,
    group: ZadSectionGroup.calm,
    art: ZadIconArt.moon,
    onHome: false,
    visibleWhen: _closeDayDue,
    open: _openCloseDay,
  ),
  // «حاجتي أنا»: hidden from a child, as its row on the account page.
  ZadSection(
    id: 'private_space',
    icon: Icons.shield_outlined,
    label: _privateSpace,
    accent: ZadSectionAccent.slate,
    group: ZadSectionGroup.zad,
    art: ZadIconArt.shield,
    onHome: false,
    visibleWhen: _adultOnly,
    open: ZadScreens.showPrivateSpaceScreen,
  ),
  ZadSection(
    id: 'agent_log',
    icon: Icons.history,
    label: _agentLog,
    accent: ZadSectionAccent.slate,
    group: ZadSectionGroup.zad,
    art: ZadIconArt.receipt,
    onHome: false,
    open: ZadScreens.showAgentActionLog,
  ),
  ZadSection(
    id: 'memory',
    icon: Icons.psychology_alt,
    label: _memory,
    accent: ZadSectionAccent.teal,
    group: ZadSectionGroup.zad,
    art: ZadIconArt.brain,
    onHome: false,
    open: ZadScreens.showMemoryScreen,
  ),
  const ZadSection(
    id: 'look',
    icon: Icons.palette_outlined,
    label: _look,
    accent: ZadSectionAccent.amber,
    group: ZadSectionGroup.zad,
    art: ZadIconArt.sun,
    onHome: false,
    open: _openLook,
  ),
  // Screens that were built with no door, or one too far away (audit).
  ZadSection(
    id: 'proposals',
    icon: Icons.fact_check_outlined,
    label: _proposals,
    accent: ZadSectionAccent.amber,
    group: ZadSectionGroup.money,
    art: ZadIconArt.bell,
    onHome: false,
    visibleWhen: _notChild,
    open: ZadScreens.showProposalsScreen,
  ),
  ZadSection(
    id: 'bank_link',
    icon: Icons.account_balance,
    label: _bankLink,
    accent: ZadSectionAccent.blue,
    group: ZadSectionGroup.money,
    art: ZadIconArt.coin,
    onHome: false,
    visibleWhen: _notChild,
    open: ZadScreens.showBankAccessGuide,
  ),
  ZadSection(
    id: 'pattern',
    icon: Icons.donut_large,
    label: _pattern,
    accent: ZadSectionAccent.brown,
    group: ZadSectionGroup.money,
    art: ZadIconArt.pot,
    onHome: false,
    open: ZadScreens.showConsumptionPatternScreen,
  ),
  ZadSection(
    id: 'health_context',
    icon: Icons.favorite,
    label: _healthContext,
    accent: ZadSectionAccent.rose,
    group: ZadSectionGroup.health,
    art: ZadIconArt.heart,
    onHome: false,
    open: ZadScreens.showHealthContextScreen,
  ),
  ZadSection(
    id: 'know_zad',
    icon: Icons.play_circle_outline,
    label: _knowZad,
    accent: ZadSectionAccent.green,
    group: ZadSectionGroup.zad,
    art: ZadIconArt.sprout,
    onHome: false,
    open: ZadScreens.showKnowZad,
  ),
];

/// The evening rule of the «اقفل يومك» card: from [kCloseDayFromHour] until
/// the day is closed.
bool _closeDayDue(WidgetRef ref) {
  try {
    final closed = ref.watch(dayCloseProvider);
    final day = ref.read(dayCloseProvider.notifier);
    return closed != day.today() && day.hourNow() >= kCloseDayFromHour;
  } on Object {
    return false;
  }
}

Future<void> _openLook(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (_) => const SafeArea(
    child: Padding(
      padding: EdgeInsets.all(ZadSpacing.lg),
      child: ZadLookSwitcher(),
    ),
  ),
);

// The close-day sheet needs a ref that outlives the page it was opened from,
// so it is opened from a see-through route of its own.
Future<void> _openCloseDay(BuildContext context) => Navigator.of(context)
    .push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (_, _, _) => const _CloseDayDoor(),
      ),
    );

class _CloseDayDoor extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_CloseDayDoor> createState() => _CloseDayDoorState();
}

class _CloseDayDoorState extends ConsumerState<_CloseDayDoor> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final navigator = Navigator.of(context);
      final route = ModalRoute.of(context)!;
      await showCloseDaySheet(context, ref);
      if (route.isActive) navigator.removeRoute(route);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

bool _adultOnly(WidgetRef ref) => ref.watch(privateSpaceAllowedProvider);

/// Bank operations are never a child's, as Home's waiting block.
bool _notChild(WidgetRef ref) =>
    !ref.watch(isChildRoleProvider) && !ref.watch(kidsModeActiveProvider);

bool _vaultOn(WidgetRef ref) =>
    ref.watch(familyVaultAvailableProvider).value ?? false;

/// What Home's grid draws: [zadSections] without the room-only ones.
final List<ZadSection> zadHomeSections = <ZadSection>[
  for (final s in zadSections)
    if (s.onHome) s,
];

/// The section a world page belongs to, or null (the sister strip's key).
ZadSection? sectionOfWorld(ZadWorld w) {
  for (final s in zadSections) {
    if (_sectionArt[s.id]?.$2 == w) return s;
  }
  return null;
}

/// A section's coloured picture: its own, else the one Home's tile draws.
ZadIconArt? sectionArtOf(ZadSection s) => s.art ?? _sectionArt[s.id]?.$1;

// بيتي is a tab of the bar, so its tile switches the tab instead of pushing a
// second copy over it; عقل زاد opens over the shell.
Future<void> _openInventoryTab(BuildContext context) async =>
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(shellNavigationProvider.notifier).open(ShellTab.inventory);

Future<void> _openAssistantTab(BuildContext context) async =>
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(shellNavigationProvider.notifier).open(ShellTab.assistant);

// فلوسي and عيلتي are tabs of the bar too (2026-09-30).
Future<void> _openMoneyTab(BuildContext context) async =>
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(shellNavigationProvider.notifier).open(ShellTab.money);

Future<void> _openFamily(BuildContext context) async =>
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(shellNavigationProvider.notifier).open(ShellTab.family);

/// Each section's drawn picture and its world (the world's colour tints the
/// tile). A section with no world of its own keeps its accent.
const Map<String, (ZadIconArt, ZadWorld?)> _sectionArt =
    <String, (ZadIconArt, ZadWorld?)>{
      'inventory': (ZadIconArt.pantry, ZadWorld.inv),
      'shopping': (ZadIconArt.cart, ZadWorld.shop),
      'appointments': (ZadIconArt.calendar, ZadWorld.appt),
      'places': (ZadIconArt.pin, ZadWorld.places),
      'family': (ZadIconArt.family, ZadWorld.family),
      'budget': (ZadIconArt.coin, ZadWorld.budget),
      'subscriptions': (ZadIconArt.repeat, ZadWorld.subs),
      'pharmacy': (ZadIconArt.pill, ZadWorld.ph),
      'tasbiha': (ZadIconArt.beads, ZadWorld.tas),
      'maintenance': (ZadIconArt.wrench, ZadWorld.maint),
      'documents': (ZadIconArt.folder, ZadWorld.docs),
      'companion': (ZadIconArt.sprout, ZadWorld.comp),
      'assistant': (ZadIconArt.brain, ZadWorld.brain),
      'notifications': (ZadIconArt.bell, ZadWorld.notif),
      'statement': (ZadIconArt.chart, ZadWorld.stmt),
      'premium': (ZadIconArt.crown, ZadWorld.prem),
      'profile': (ZadIconArt.person, ZadWorld.profile),
      'prices': (ZadIconArt.tag, ZadWorld.prices),
      'offers': (ZadIconArt.gift, ZadWorld.offers),
      'achievements': (ZadIconArt.star, ZadWorld.ach),
      'games': (ZadIconArt.play, ZadWorld.games),
    };

/// How many columns the grid has.
const int kSectionColumns = 4;

/// Home's grid: every section, none folded (owner, 2026-12-06).
class SectionsGrid extends ConsumerWidget {
  /// Creates the grid.
  const new({this.sections, super.key});

  /// What to draw; [zadHomeSections] when null.
  final List<ZadSection>? sections;

  int _badgeFor(WidgetRef ref, SectionBadge badge) => switch (badge) {
    SectionBadge.none => 0,
    SectionBadge.shortages => ref.watch(
      pantryControllerProvider.select((v) => v.runningLow.length),
    ),
    SectionBadge.shopping => ref.watch(
      shoppingControllerProvider.select((v) => v.outstanding.length),
    ),
    SectionBadge.renewals => ref.watch(
      subscriptionsControllerProvider.select(renewalsWithinAWeek),
    ),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Rows(
    sections: sections ?? zadHomeSections,
    badgeFor: (badge) => _badgeFor(ref, badge),
  );
}

/// The count of running subscriptions renewing within seven days — Kotlin's
/// badge on the subscriptions tile.
int renewalsWithinAWeek(SubscriptionsView view) {
  var n = 0;
  for (final s in view.active) {
    final next = s.nextRenewalFrom(view.today);
    if (next == null) continue;
    final days = next.difference(view.today).inDays;
    if (days >= 0 && days <= 7) n++;
  }
  return n;
}

class _Rows extends StatelessWidget {
  const new({required this.sections, required this.badgeFor});

  final List<ZadSection> sections;
  final int Function(SectionBadge) badgeFor;

  @override
  Widget build(BuildContext context) {
    final rows = <List<ZadSection>>[
      for (var i = 0; i < sections.length; i += kSectionColumns)
        sections.sublist(
          i,
          i + kSectionColumns > sections.length
              ? sections.length
              : i + kSectionColumns,
        ),
    ];
    return Column(
      children: <Widget>[
        for (var r = 0; r < rows.length; r++) ...<Widget>[
          if (r > 0) const SizedBox(height: ZadSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (var c = 0; c < kSectionColumns; c++) ...<Widget>[
                if (c > 0) const SizedBox(width: ZadSpacing.sm),
                Expanded(
                  child: c < rows[r].length
                      ? SectionTile(
                          section: rows[r][c],
                          badge: badgeFor(rows[r][c].badge),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// One tile: a tinted rounded square with the icon, a badge on its corner,
/// the name under it.
class SectionTile extends ConsumerWidget {
  /// Creates a tile.
  const new({required this.section, this.badge = 0, super.key});

  /// The section.
  final ZadSection section;

  /// The number on its corner; nothing when zero.
  final int badge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final art = sectionArtOf(section);
    final tint = _sectionArt[section.id]?.$2?.color ?? section.accent;
    return ZadPressable(
      onPressed: () {
        // Opened from here counts the same as from the drawer.
        ref.read(touchedSectionsProvider.notifier).touch(section.id);
        unawaited(section.open(context));
      },
      semanticLabel: badge > 0
          ? context.l10n.sectionWithBadge(section.label(context.l10n), badge)
          : section.label(context.l10n),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
        child: Column(
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(ZadRadii.card),
                    border: Border.all(color: tint.withValues(alpha: 0.2)),
                  ),
                  child: art == null
                      ? Icon(section.icon, size: 24, color: section.accent)
                      : ZadArt.icon(art, size: 34),
                ),
                if (badge > 0)
                  PositionedDirectional(
                    top: -4,
                    end: -4,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: ZadColors.terracottaRust,
                        borderRadius: BorderRadius.circular(ZadRadii.pill),
                        border: Border.all(
                          color: ZadColors.surface,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        badge > 99 ? '99+' : '$badge',
                        textAlign: TextAlign.center,
                        style: ZadType.labelSmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: ZadSpacing.sm),
            _TileName(section.label(context.l10n)),
          ],
        ),
      ),
    );
  }
}

/// A tile's name, whole: one line when it fits, else two of near-equal width;
/// a name still too wide for the tile is drawn smaller, never cut.
class _TileName extends StatelessWidget {
  const new(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final style = ZadType.labelMedium.copyWith(
      fontWeight: FontWeight.w600,
      // Kotlin's textPrimary: onSurface, ZadNeutralDark.
      color: const Color(0xFF1F1F14),
    );
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    );
    final drawn = DefaultTextStyle.of(context).style.merge(style);
    double widthOf(String text) {
      painter
        ..text = TextSpan(text: text, style: drawn)
        ..layout();
      return painter.maxIntrinsicWidth;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        var width = widthOf(name);
        final words = name.split(' ');
        if (width > constraints.maxWidth) {
          for (var i = 1; i < words.length; i++) {
            width = math.min(
              width,
              math.max(
                widthOf(words.sublist(0, i).join(' ')),
                widthOf(words.sublist(i).join(' ')),
              ),
            );
          }
        }
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            // A pixel of slack, so rounding never wraps a third line.
            width: width.ceilToDouble() + 1,
            child: Text(
              name,
              maxLines: words.length > 1 ? 2 : 1,
              textAlign: TextAlign.center,
              style: style,
            ),
          ),
        );
      },
    );
  }
}
