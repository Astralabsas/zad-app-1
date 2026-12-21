/// Kids mode, as Kotlin's `MainScreen` + `KidsModePin` run it.
///
/// On when the signed-in member is a child (until a parent's PIN unlocks the
/// phone for this run), or when a parent switched it on by hand to hand the
/// phone over. The manual switch survives a restart so a closed app does not
/// reopen in full mode without the PIN. The PIN is local friction only — a
/// SHA-256 on this phone, never synced, not a server security boundary.
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';

/// What the phone knows about kids mode.
typedef KidsModeState = ({bool manual, bool pinUnlocked});

/// Holds the switch and the PIN.
class KidsModeController extends Notifier<KidsModeState> {
  static const String _manualKey = 'kids_manual_active';
  static const String _hashKey = 'kids_pin_hash';
  static const String _failsKey = 'kids_pin_fails';
  static const String _failedAtKey = 'kids_pin_failed_at';
  static const Duration _shortBackoff = Duration(milliseconds: 1500);

  // The delay after the [failures]th miss in a row: a beat for the first four,
  // then 30 s doubling up to 15 min, so a 4-digit PIN cannot be walked through.
  // Kept on the device, not per dialog or per run: reopening the dialog or
  // restarting the app cannot reset it.
  /// How long a guess waits after [failures] misses in a row.
  static Duration backoffFor(int failures) {
    if (failures < 5) return _shortBackoff;
    final seconds = 30 * (1 << (failures - 5).clamp(0, 5));
    return Duration(seconds: seconds.clamp(30, 900));
  }

  int get _failures =>
      int.tryParse(ref.read(localStoreProvider).device.get(_failsKey) ?? '') ??
      0;

  DateTime get _lastFailure => DateTime.fromMillisecondsSinceEpoch(
    int.tryParse(ref.read(localStoreProvider).device.get(_failedAtKey) ?? '') ??
        0,
  );

  @override
  KidsModeState build() => (
    manual: ref.read(localStoreProvider).device.get(_manualKey) == 'true',
    pinUnlocked: false,
  );

  /// Turns the hand-over mode on or off.
  void setManual({required bool active}) {
    state = (manual: active, pinUnlocked: state.pinUnlocked);
    unawaited(ref.read(localStoreProvider).device.put(_manualKey, '$active'));
  }

  /// Kotlin's unlock: a child's lock lifts for this run, a manual mode ends.
  void unlocked({required bool isChild}) {
    state = (manual: state.manual, pinUnlocked: isChild || state.pinUnlocked);
    if (state.manual) setManual(active: false);
  }

  /// Puts a child's lock back.
  void relock() => state = (manual: state.manual, pinUnlocked: false);

  /// Whether a PIN was ever set on this phone.
  bool get hasPin => ref.read(localStoreProvider).device.get(_hashKey) != null;

  static String _sha(String pin) => sha256.convert(utf8.encode(pin)).toString();

  /// Sets the PIN.
  void setPin(String pin) =>
      unawaited(ref.read(localStoreProvider).device.put(_hashKey, _sha(pin)));

  /// Checks [pin]; a miss starts the guessing delay.
  bool verify(String pin) {
    final stored = ref.read(localStoreProvider).device.get(_hashKey);
    if (stored == null) return false;
    if (backoffRemaining > Duration.zero) return false;
    final ok = stored == _sha(pin);
    final device = ref.read(localStoreProvider).device;
    if (ok) {
      unawaited(device.delete(_failsKey));
      unawaited(device.delete(_failedAtKey));
    } else {
      unawaited(device.put(_failsKey, '${_failures + 1}'));
      unawaited(
        device.put(_failedAtKey, '${DateTime.now().millisecondsSinceEpoch}'),
      );
    }
    return ok;
  }

  /// Kotlin's `clearAccountState` on sign-out: the next account on this phone
  /// starts with no PIN and no hand-over mode.
  static Future<void> clearAccountState(Box<String> device) async {
    await device.delete(_manualKey);
    await device.delete(_hashKey);
    await device.delete(_failsKey);
    await device.delete(_failedAtKey);
  }

  /// Time left before another guess is allowed.
  Duration get backoffRemaining {
    final left =
        backoffFor(_failures) - DateTime.now().difference(_lastFailure);
    return left.isNegative ? Duration.zero : left;
  }
}

/// Kids mode's switch and PIN.
final kidsModeProvider = NotifierProvider<KidsModeController, KidsModeState>(
  KidsModeController.new,
);

/// Whether the signed-in member is a child of the family.
final isChildRoleProvider = Provider<bool>((ref) {
  final view = ref.watch(familyControllerProvider);
  return view.family?.me(view.userId)?.role == FamilyRole.child;
});

/// The explicit Child Mode flag an admin set on the signed-in member. Only
/// this makes the phone a child's: not the role name, the kind or the age.
final isChildModeMemberProvider = Provider<bool>((ref) {
  final view = ref.watch(familyControllerProvider);
  return view.family?.me(view.userId)?.childMode ?? false;
});

/// Whether «حاجتي أنا» exists for whoever holds the phone: never for a child
/// account or in kids mode, and not before the family has been read at all,
/// so a child's new phone cannot show it for a moment.
final privateSpaceAllowedProvider = Provider<bool>((ref) {
  final view = ref.watch(familyControllerProvider);
  return view.status is! FamilyUnknown &&
      !ref.watch(isChildRoleProvider) &&
      !ref.watch(kidsModeActiveProvider);
});

/// Kotlin's `kidsModeEffective`.
final kidsModeActiveProvider = Provider<bool>((ref) {
  final s = ref.watch(kidsModeProvider);
  return (ref.watch(isChildModeMemberProvider) && !s.pinUnlocked) || s.manual;
});
