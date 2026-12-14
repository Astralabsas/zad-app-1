/// The accent in force: the customer's switch (kept on the device) and
/// today's [seasonAccent] in the account's zone.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/market/application/network_country.dart';
import 'package:zad/shared/seasons/season_accent.dart';

/// Whether the accent changes by itself. On unless the customer turned it off.
class AutoAccentController extends Notifier<bool> {
  static const String _key = 'auto_accent';

  @override
  bool build() {
    try {
      return ref.read(localStoreProvider).device.get(_key) != 'off';
    } on Object {
      // No device store (a test host without bootstrap): the default, on.
      return true;
    }
  }

  /// Sets it.
  void set({required bool enabled}) {
    state = enabled;
    unawaited(
      ref.read(localStoreProvider).device.put(_key, enabled ? 'on' : 'off'),
    );
  }
}

/// The switch.
final autoAccentProvider = NotifierProvider<AutoAccentController, bool>(
  AutoAccentController.new,
);

/// Today's accent, or null when the customer turned the auto-change off.
final seasonAccentProvider = Provider<SeasonAccent?>((ref) {
  if (!ref.watch(autoAccentProvider)) return null;
  final local = tz.TZDateTime.from(
    ref.watch(nowProvider)().toUtc(),
    tz.getLocation(ref.watch(accountTimeZoneProvider)),
  );
  return seasonAccent(
    DateTime(local.year, local.month, local.day),
    country:
        ref.watch(networkCountryProvider).value ??
        ref.watch(accountCountryProvider) ??
        '',
  );
});
