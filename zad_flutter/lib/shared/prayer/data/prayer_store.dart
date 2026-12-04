/// The prayer choices and the point they are computed for, kept on this
/// device only.
library;

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/prayer/domain/prayer_day.dart';

const String _settingsKey = 'prayer_settings';
const String _pointKey = 'prayer_point';

/// Reads and writes the prayer choices.
class PrayerStore {
  /// Wraps a provider container's reader.
  new(this._ref);

  final Ref _ref;

  /// The saved choices, or the defaults.
  PrayerSettings settings() {
    final raw = _ref.read(localStoreProvider).device.get(_settingsKey);
    if (raw == null) return const PrayerSettings();
    try {
      return PrayerSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return const PrayerSettings();
    }
  }

  /// Saves [value].
  Future<void> save(PrayerSettings value) => _ref
      .read(localStoreProvider)
      .device
      .put(_settingsKey, jsonEncode(value.toJson()));

  /// Where to compute for: the phone's last position when location is already
  /// allowed (never asked here), else the last one seen, else the market's
  /// capital. `fromPhone` is false for the capital.
  Future<({GeoPoint at, bool fromPhone})> point() async {
    final device = _ref.read(localStoreProvider).device;
    try {
      final source = _ref.read(locationSourceProvider);
      if (await source.access() == LocationAccess.granted) {
        final fix = await source.lastKnown();
        if (fix != null) {
          await device.put(_pointKey, '${fix.at.lat},${fix.at.lon}');
          return (at: fix.at, fromPhone: true);
        }
      }
    } on Object {
      // No location on this phone: the saved point or the capital.
    }
    return savedPoint();
  }

  /// [point] without touching the phone's location.
  ({GeoPoint at, bool fromPhone}) savedPoint() {
    final raw = _ref.read(localStoreProvider).device.get(_pointKey);
    final parts = raw?.split(',');
    if (parts != null && parts.length == 2) {
      final lat = double.tryParse(parts[0]);
      final lon = double.tryParse(parts[1]);
      if (lat != null && lon != null) {
        return (at: GeoPoint(lat, lon), fromPhone: true);
      }
    }
    final country = _ref.read(accountCountryProvider)?.toUpperCase();
    return (
      at: kMarketCapitals[country] ?? kMarketCapitals['EG']!,
      fromPhone: false,
    );
  }
}

/// The store.
final prayerStoreProvider = Provider<PrayerStore>(PrayerStore.new);
