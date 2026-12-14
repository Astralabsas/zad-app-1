/// «تعالى نروح …»: Zado's once-a-day pointer at a screen (ZAD_ECOSYSTEM_PLAN
/// 4b). Chosen on the phone from what it already knows, no model call:
/// what is needed now (a medicine running out, the budget in danger), else a
/// useful screen not opened yet, else the one opened most.
///
/// Opens are counted on this phone only, where the app opens a screen by
/// name (the agent's `app_command` and this bubble). It is off with the
/// «كلام زادو» setting and in kids mode.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/brain/data/home_signals_controller.dart';
import 'package:zad/shared/brain/domain/home_signals.dart';
import 'package:zad/shared/chat/domain/agent_screen.dart';
import 'package:zad/shared/companion/application/fourth_wall.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

/// The screens Zado may point at, in the order he suggests the new ones.
const List<AgentScreen> kGoBubbleScreens = <AgentScreen>[
  AgentScreen.pharmacy,
  AgentScreen.budget,
  AgentScreen.shopping,
  AgentScreen.inventory,
  AgentScreen.recipes,
  AgentScreen.subscriptions,
  AgentScreen.documents,
  AgentScreen.insights,
];

/// Needed now, else not yet opened, else opened most. [opens] is wire name
/// to count.
AgentScreen chooseGoTarget(HomeSignals? signals, Map<String, int> opens) {
  if (signals != null) {
    if (signals.medicinesLow.isNotEmpty) return AgentScreen.pharmacy;
    if (signals.threat == 'DANGER' || signals.threat == 'OVER') {
      return AgentScreen.budget;
    }
  }
  int n(AgentScreen s) => opens[s.wireName] ?? 0;
  for (final s in kGoBubbleScreens) {
    if (n(s) == 0) return s;
  }
  return kGoBubbleScreens.reduce((a, b) => n(b) > n(a) ? b : a);
}

/// Per-screen open counts on this phone.
class ScreenOpensController extends Notifier<Map<String, int>> {
  static const String _key = 'screen_opens';

  @override
  Map<String, int> build() {
    try {
      final raw = ref.read(localStoreProvider).device.get(_key);
      if (raw == null) return const <String, int>{};
      return <String, int>{
        for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
          e.key: (e.value as num).toInt(),
      };
    } on Object {
      // No store (a test) or a damaged value: nothing counted.
      return const <String, int>{};
    }
  }

  /// One more open of [screen].
  void bump(AgentScreen screen) {
    state = <String, int>{
      ...state,
      screen.wireName: (state[screen.wireName] ?? 0) + 1,
    };
    try {
      unawaited(
        ref.read(localStoreProvider).device.put(_key, jsonEncode(state)),
      );
    } on Object {
      // Not saved: the count lives this run only.
    }
  }
}

/// The opens.
final screenOpensProvider =
    NotifierProvider<ScreenOpensController, Map<String, int>>(
      ScreenOpensController.new,
    );

/// The screen the bubble points at now, or null: shown already today, off,
/// or dismissed.
class GoBubbleController extends Notifier<AgentScreen?> {
  static const String _key = 'go_bubble_day';

  String _today() {
    final d = ref.read(nowProvider)();
    return '${d.year}-${d.month}-${d.day}';
  }

  @override
  AgentScreen? build() {
    if (!ref.watch(fourthWallEnabledProvider) ||
        ref.watch(kidsModeActiveProvider)) {
      return null;
    }
    try {
      final device = ref.read(localStoreProvider).device;
      if (device.get(_key) == _today()) return null;
      // Marked when it is offered: a day gets one, seen or not.
      unawaited(device.put(_key, _today()));
    } on Object {
      return null; // no store, no way to keep to once a day
    }
    return chooseGoTarget(
      ref.read(homeSignalsControllerProvider),
      ref.read(screenOpensProvider),
    );
  }

  /// Hides it for the day.
  void dismiss() => state = null;
}

/// The bubble's target.
final goBubbleProvider = NotifierProvider<GoBubbleController, AgentScreen?>(
  GoBubbleController.new,
);

/// Whether the customer put the bank bubble away this run.
class BankBubbleDismissed extends Notifier<bool> {
  @override
  bool build() => false;

  /// Hides it until the app starts again (or the channel is fixed and breaks
  /// again later).
  void dismiss() => state = true;
}

/// The bank bubble's dismissal.
final bankBubbleDismissedProvider = NotifierProvider<BankBubbleDismissed, bool>(
  BankBubbleDismissed.new,
);

/// Whether Zado says «البنك وقف»: the channel worked and stopped, and the
/// customer has not put it away. Beats the once-a-day pointer: it is the
/// thing that makes every purchase go unrecorded.
final bankBubbleProvider = Provider<bool>(
  (ref) =>
      ref.watch(fourthWallEnabledProvider) &&
      !ref.watch(kidsModeActiveProvider) &&
      !ref.watch(bankBubbleDismissedProvider) &&
      ref.watch(bankAccessControllerProvider).stoppedAfterWorking,
);

/// Whether Android still limits Zad in the background (false when it cannot
/// be told), so the bubble can add the battery step.
final FutureProvider<bool> bankBatteryRestrictedProvider =
    FutureProvider.autoDispose<bool>((ref) async {
      try {
        return await ref.read(batteryUnrestrictedProvider)() == false;
      } on Object {
        return false;
      }
    });
