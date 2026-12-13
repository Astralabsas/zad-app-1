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
