/// What the server says matters most now. The house (Zado's walk) and
/// «دلوقتي» both read it, so they cannot disagree.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/today_view.dart';

/// The room of each kind that can lead; null is a screen with no room.
const Map<String, String?> kLeadRooms = <String, String?>{
  'dose': 'health',
  'budget': 'office',
  'shortage': 'kitchen',
  'expiring': 'kitchen',
  'appointment': null,
};

/// The first card of `zad_view_today` that can lead (never an ad); null when
/// the view gave none (offline, error), and each screen then decides locally.
final Provider<TodayCard?> homeLeadProvider = Provider.autoDispose<TodayCard?>((
  ref,
) {
  for (final card
      in ref.watch(todayViewProvider).value ?? const <TodayCard>[]) {
    if (kLeadRooms.containsKey(card.kind)) return card;
  }
  return null;
});
