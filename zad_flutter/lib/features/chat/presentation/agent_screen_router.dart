/// Carries out the agent's `app_command`: opens the screen it named, over the
/// chat, so back returns to the conversation. `add_item` also opens that
/// screen's add form where it has one.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/shared/chat/domain/agent_screen.dart';
import 'package:zad/shared/companion/application/go_bubble.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/pending_add_form.dart';
import 'package:zad/shared/navigation/pending_highlight.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

/// Opens what [command] names. Returns once the screen is pushed, not when
/// it closes.
void openAgentScreen(
  BuildContext context,
  WidgetRef ref,
  AgentAppCommand command,
) {
  final add = command.action == AgentScreenAction.addItem;
  if (command.action == AgentScreenAction.highlight) {
    final name = command.highlightName;
    if (name != null && name.isNotEmpty) {
      ref
          .read(pendingHighlightProvider.notifier)
          .ask(command.screen.wireName, name);
    }
  }
  ref.read(screenOpensProvider.notifier).bump(command.screen);

  void household(HouseholdSection section, [Future<void> Function()? form]) {
    unawaited(ZadScreens.showHouseholdSection(context, section));
    if (add && form != null) unawaited(form());
  }

  void withForm(String key) {
    if (add) ref.read(pendingAddFormProvider.notifier).ask(key);
  }

  switch (command.screen) {
    case AgentScreen.home:
      // The one destination that is the shell itself, not a page over it.
      Navigator.of(context).popUntil((r) => r.isFirst);
      ref.read(shellNavigationProvider.notifier).open(ShellTab.home);
    case AgentScreen.inventory:
      household(
        HouseholdSection.pantry,
        () => ZadScreens.showAddPantrySheet(context),
      );
    case AgentScreen.shopping:
      household(
        HouseholdSection.shopping,
        () => ZadScreens.showAddShoppingSheet(context),
      );
    case AgentScreen.pharmacy:
      household(
        HouseholdSection.pharmacy,
        () => ZadScreens.showAddMedicineSheet(context),
      );
    case AgentScreen.recipes:
      household(HouseholdSection.recipes);
    case AgentScreen.budget:
      unawaited(ZadScreens.showFinancesScreen(context));
    case AgentScreen.obligations:
      unawaited(ZadScreens.showFinancesScreen(context, initialTab: 1));
    case AgentScreen.debts:
      unawaited(ZadScreens.showFinancesScreen(context, initialTab: 2));
    case AgentScreen.subscriptions:
      unawaited(ZadScreens.showSubscriptionsScreen(context));
      if (add) unawaited(ZadScreens.showAddEditSubscriptionDialog(context));
    case AgentScreen.family:
      unawaited(ZadScreens.showFamilyScreen(context));
    case AgentScreen.tasks:
      unawaited(ZadScreens.showFamilyScreen(context, initialTab: 1));
    case AgentScreen.maintenance:
      unawaited(ZadScreens.showMaintenanceScreen(context));
    case AgentScreen.documents:
      unawaited(ZadScreens.showDocumentsScreen(context));
    case AgentScreen.insights:
      unawaited(ZadScreens.showIntelligenceScreen(context));
    case AgentScreen.camera:
      unawaited(ZadScreens.openZadCamera(context));
    case AgentScreen.cameraReceipt:
      unawaited(ZadScreens.showReceiptScanSheet(context, ref));
    case AgentScreen.tasbiha:
      unawaited(ZadScreens.showTasbihaScreen(context));
    case AgentScreen.notifications:
      unawaited(ZadScreens.showNotificationCenter(context));
    case AgentScreen.profile:
      unawaited(ZadScreens.showProfileScreen(context));
    case AgentScreen.statement:
      unawaited(ZadScreens.showStatementImportScreen(context));
    case AgentScreen.appointments:
      withForm('appointments');
      unawaited(ZadScreens.showAppointmentsScreen(context));
    case AgentScreen.zadMemory:
      unawaited(ZadScreens.showMemoryScreen(context));
    case AgentScreen.agentActionLog:
      unawaited(ZadScreens.showAgentActionLog(context));
    case AgentScreen.assistantAlerts:
      unawaited(ZadScreens.showAssistantAlertsScreen(context));
    case AgentScreen.prices:
      unawaited(ZadScreens.showPricesScreen(context));
    case AgentScreen.goals:
      unawaited(ZadScreens.showLifeGoalPickerSheet(context));
    case AgentScreen.nearby:
      unawaited(ZadScreens.showNearbyStores(context));
    case AgentScreen.savings:
      withForm('savings');
      unawaited(ZadScreens.showFamilySavingsScreen(context));
    case AgentScreen.games:
      unawaited(ZadScreens.showGamesHub(context));
    case AgentScreen.companion:
      unawaited(ZadScreens.showCompanionStudio(context));
    case AgentScreen.settings:
      unawaited(ZadScreens.showSettingsScreen(context));
    case AgentScreen.achievements:
      unawaited(ZadScreens.showAchievementsScreen(context));
    case AgentScreen.familyChat:
      unawaited(ZadScreens.showFamilyChat(context));
    case AgentScreen.places:
      withForm('places');
      unawaited(ZadScreens.showMyPlaces(context));
    case AgentScreen.offers:
      unawaited(ZadScreens.showOffersScreen(context));
    case AgentScreen.glucose:
      unawaited(ZadScreens.showGlucoseScreen(context));
    case AgentScreen.prayer:
      unawaited(ZadScreens.showPrayerScreen(context));
    case AgentScreen.emergency:
      unawaited(ZadScreens.showEmergencyCard(context));
    case AgentScreen.helpSupport:
      unawaited(ZadScreens.showHelpSupportScreen(context));
    case AgentScreen.pharmacyRadar:
      unawaited(ZadScreens.showPharmacyRadar(context));
  }
}
