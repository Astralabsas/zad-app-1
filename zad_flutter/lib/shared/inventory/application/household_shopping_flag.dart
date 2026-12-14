/// Whether the household shopping list is on (server flag `household_shopping`,
/// default off; failing to ask means off).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';

/// The `household_shopping` flag.
final householdShoppingFlagProvider = FutureProvider<bool>((ref) async {
  try {
    final on = await ref
        .watch(supabaseClientProvider)
        .rpc<dynamic>(
          'zad_flag',
          params: <String, dynamic>{'p_key': 'household_shopping'},
        );
    return on == true;
  } on Object {
    return false;
  }
});
