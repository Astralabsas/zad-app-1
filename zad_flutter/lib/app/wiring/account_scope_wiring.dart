/// Everything on the phone that belongs to one account, for [AccountScope].
///
/// When a feature starts holding account data in memory, its provider goes
/// in [forgetPreviousAccount]; the session itself never changes.
library;

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/alerts/data/push_registrar.dart';
import 'package:zad/features/bank/presentation/app_choice_screen.dart';
import 'package:zad/features/brain/application/agent_actions_controller.dart';
import 'package:zad/features/brain/application/brain_health_controller.dart';
import 'package:zad/features/brain/application/knowledge_map_controller.dart';
import 'package:zad/features/obligations/application/obligations_controller.dart';
import 'package:zad/features/smart_home/application/smart_home_controller.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/auth/application/auth_controller.dart';
import 'package:zad/shared/auth/data/auth_gateway.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';
import 'package:zad/shared/bank/data/notification_drain.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/data/home_signals_controller.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/application/category_budgets_controller.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family_vault/application/family_vault_controller.dart';
import 'package:zad/shared/glucose/application/glucose_controller.dart';
import 'package:zad/shared/insights/application/insights_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/notifications/application/notifications_controller.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/proposals/application/proposals_controller.dart';
import 'package:zad/shared/session/account_scope.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';
import 'package:zad/shared/tasbiha/application/tasbiha_controller.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';

/// Binds [AccountScope].
void wireAccountScope() => AccountScope.bind(
  forgetPreviousAccount: forgetPreviousAccount,
  beforeSignOut: _beforeSignOut,
  afterSignOut: _afterSignOut,
  onSignIn: _onSignIn,
);

/// Drops every screen's in-memory copy of the last account's data.
///
/// Clearing the boxes is not enough on its own: the controllers already read
/// those boxes into state, and a `Notifier` that is not invalidated keeps
/// holding what it read. Invalidating marks them stale without building
/// them, so the screens that are actually on display refetch and the ones
/// that are not cost nothing.
void forgetPreviousAccount(Ref ref) {
  ref
    ..invalidate(kidsModeProvider)
    ..invalidate(tasbihaControllerProvider)
    ..invalidate(transactionsControllerProvider)
    ..invalidate(budgetControllerProvider)
    ..invalidate(proposalsControllerProvider)
    // The zone is a plain provider computed from the last account's
    // country; left alone, the next account's doses and pantry dates would
    // be placed on the previous account's clock until the app restarted.
    ..invalidate(accountTimeZoneProvider)
    // And the settings screen's copy, which otherwise shows the previous
    // account's ceiling for as long as its ten-minute cooldown lasts.
    ..invalidate(settingsControllerProvider)
    ..invalidate(subscriptionsControllerProvider)
    ..invalidate(notificationsControllerProvider)
    ..invalidate(familyControllerProvider)
    ..invalidate(homeSignalsControllerProvider)
    ..invalidate(pharmacySyncVersionProvider)
    // The four brain screens hold the last account's notes, profile,
    // actions and map in memory; the cleared box alone would leave them
    // on screen until each one's refresh landed.
    ..invalidate(agentActionsControllerProvider)
    ..invalidate(memoryControllerProvider)
    ..invalidate(brainHealthControllerProvider)
    ..invalidate(knowledgeMapControllerProvider)
    ..invalidate(insightsControllerProvider)
    // Health data: never left on screen for the next account.
    ..invalidate(glucoseControllerProvider)
    ..invalidate(obligationsControllerProvider)
    ..invalidate(modesControllerProvider)
    ..invalidate(smartHomeControllerProvider)
    ..invalidate(categoryBudgetsProvider)
    // The form too. Without this a failed sign-in leaves "الإيميل أو كلمة
    // السر مش مظبوطة" sitting under the button, and the next person to sign
    // out on this device is greeted by it before they have typed anything.
    ..invalidate(authControllerProvider);
}

const String _chosenAppsOwnerKey = 'app_choice_owner';
String _chosenAppsKey(String userId) => 'app_choice_apps:$userId';

// At the same time: each has its own network time limit, and they would add up.
Future<void> _beforeSignOut(Ref ref, String? userId) =>
    Future.wait(<Future<void>>[
      // While the session can still delete its own row: this phone stops
      // receiving the account's alerts.
      _step(() => ref.read(pushRegistrarProvider).unregister()),
      // The same for the bank channel's send key (٢.٧ب): the next account on
      // this phone must not send its bank messages into this one. Offline, the
      // key stays unheld on the server until pruning drops it.
      _step(() => ref.read(deviceSendKeyProvider).forget()),
      // The family vault's key and its encrypted copy leave with the session
      // (8.9); the recovery code is the only way back in.
      _step(() => wipeFamilyVault(ref)),
      // Kotlin's PharmacyReminderScheduler.cancelAll: the next account on this
      // phone must not be reminded of the last one's medicines.
      _step(() => ref.read(localRemindersProvider).cancelAll()),
      // Keep this account's chosen apps per user id before afterSignOut clears
      // the listener, so signing back into the same account restores them.
      _step(() => _stashChosenApps(ref, userId)),
    ]);

Future<void> _stashChosenApps(Ref ref, String? userId) async {
  final id = userId ?? ref.read(authGatewayProvider).currentUserId;
  if (id == null || id.isEmpty) return;
  final chosen = await ref.read(bankListenerProvider).chosenApps();
  final device = ref.read(localStoreProvider).device;
  final key = _chosenAppsKey(id);
  if (chosen.isEmpty) {
    await device.delete(key);
  } else {
    await device.put(key, jsonEncode(chosen));
  }
}

/// The kept choice of the account that signed out comes back. A session that
/// ended by itself never ran [_afterSignOut], so the list on the phone is still
/// the last account's: it stays for that account and is cleared for another.
Future<void> _onSignIn(Ref ref, String userId) => _step(() async {
  final device = ref.read(localStoreProvider).device;
  final listener = ref.read(bankListenerProvider);
  final raw = device.get(_chosenAppsKey(userId));
  final owner = device.get(_chosenAppsOwnerKey);
  if (raw != null) {
    await listener.setChosenApps(
      (jsonDecode(raw) as List<Object?>).whereType<String>().toList(),
    );
    await device.put(kAppChoiceAskedKey, 'true');
    await device.delete(_chosenAppsKey(userId));
  } else if (owner != null && owner != userId) {
    await listener.setChosenApps(const <String>[]);
    await device.delete(kAppChoiceAskedKey);
  }
  if (owner != userId) await device.put(_chosenAppsOwnerKey, userId);
});

Future<void> _afterSignOut(Ref ref) async {
  // Kotlin's LocalAccountData: the next account on this phone starts with
  // no kids-mode PIN and no hand-over mode.
  await _step(
    () => KidsModeController.clearAccountState(
      ref.read(localStoreProvider).device,
    ),
  );
  // The previous account's Home Assistant address and token, off the keystore.
  await _step(() => ref.read(haCredentialStoreProvider).clear());
  // Nor with the last one's choice of apps to read (item 60).
  await _step(() async {
    await ref.read(localStoreProvider).device.delete(kAppChoiceAskedKey);
    final listener = ref.read(bankListenerProvider);
    await listener.setChosenApps(const <String>[]);
    await listener.setChildAccount(child: false);
  });
}

/// One cleanup step. Never in the way of a sign-out, whatever fails (no
/// plugin, keystore or Supabase on a test host).
Future<void> _step(Future<void> Function() body) async {
  try {
    await body();
  } on Object {
    // The other steps still run.
  }
}
