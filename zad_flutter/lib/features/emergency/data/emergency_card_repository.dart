/// Loads the emergency card: the server when there is a connection, else the
/// copy kept on this phone (the card is for the moment there is no signal).
///
/// The copy lives in [ScreenCache] (the documents box), which sign-out clears
/// and which is keyed by account.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/local/screen_cache.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/emergency/domain/emergency_card.dart';

/// A card and whether it is the saved copy.
typedef EmergencyCardResult = ({EmergencyCard card, bool fromCache});

/// The screen key in [ScreenCache].
const String kEmergencyCardCacheKey = 'emergency_card';

/// Fetches the server's `card` object, or throws.
typedef EmergencyCardFetcher = Future<Object?> Function();

/// Server first; on any failure the saved copy; null when there is neither.
Future<EmergencyCardResult?> loadEmergencyCard({
  required EmergencyCardFetcher fetch,
  required ScreenCache cache,
  required String? userId,
}) async {
  try {
    final card = EmergencyCard.tryParse(await fetch());
    if (card != null) {
      await cache.write(kEmergencyCardCacheKey, userId, <Map<String, dynamic>>[
        card.toJson(),
      ]);
      return (card: card, fromCache: false);
    }
  } on Object catch (e) {
    debugPrint('emergency card: server unavailable, using the saved copy: $e');
  }
  final rows = cache.read(kEmergencyCardCacheKey, userId);
  final saved = rows == null || rows.isEmpty
      ? null
      : EmergencyCard.tryParse(rows.first);
  return saved == null ? null : (card: saved, fromCache: true);
}

/// The card for the signed-in customer, asked again each time the screen opens.
final FutureProvider<EmergencyCardResult?> emergencyCardProvider =
    FutureProvider.autoDispose<EmergencyCardResult?>((ref) {
      final client = ref.watch(supabaseClientProvider);
      return loadEmergencyCard(
        cache: ref.watch(screenCacheProvider),
        userId: client.auth.currentUser?.id,
        fetch: () async {
          final response = await invokeEdge(
            client,
            'zad-brain',
            body: <String, dynamic>{'action': 'emergency_card_data'},
          );
          final data = response.data;
          return data is Map && data['ok'] == true ? data['card'] : null;
        },
      );
    });

/// The signed-in account (the lock choice is kept per account on this phone).
final Provider<String?> emergencyUserIdProvider = Provider<String?>((ref) {
  try {
    return ref.watch(supabaseClientProvider).auth.currentUser?.id;
  } on Object {
    return null; // no client (a widget test): no saved choice, so no lock
  }
});

const String _kBiometricKey = 'emergency_card_biometric';

/// Whether this person chose the fingerprint/face lock on this phone. Off by
/// default; only they can turn it on, and nothing in the family reaches it.
bool emergencyBiometricOn(ScreenCache cache, String? userId) =>
    cache.read(_kBiometricKey, userId)?.firstOrNull?['on'] == true;

/// Keeps the choice.
Future<void> setEmergencyBiometric(
  ScreenCache cache,
  String? userId, {
  required bool on,
}) => cache.write(_kBiometricKey, userId, <Map<String, dynamic>>[
  <String, dynamic>{'on': on},
]);
