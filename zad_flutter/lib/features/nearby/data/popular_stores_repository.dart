/// The one place that reads `zad_popular_stores` (RLS: signed-in readers see
/// the active rows). A failed read is an empty list: the section shows its
/// empty state and the page stands without it.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/nearby/domain/popular_stores.dart';

/// The popular stores of a country (two-letter code).
// ignore: specify_nonobvious_property_types
final popularStoresProvider = FutureProvider.family<List<PopularStore>, String>(
  (ref, country) async {
    final cc = country.trim().toUpperCase();
    if (cc.length != 2) return const <PopularStore>[];
    try {
      final rows = await ref
          .watch(supabaseClientProvider)
          .from('zad_popular_stores')
          .select('country,store_key,name,url,rank,is_active')
          .eq('country', cc)
          .eq('is_active', true)
          .order('rank')
          .limit(12);
      return popularStoresFor(rows, cc);
    } on Object catch (e) {
      debugPrint('popular stores not read: $e');
      return const <PopularStore>[];
    }
  },
);
