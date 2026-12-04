/// The server side of the signals page: `stock_signals` on
/// zad-core-intelligence (read only) and `zad_stock_suggestion_add` (one list
/// line, recorded so `zad_agent_undo` can take it back).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/brain/domain/stock_signals.dart';

/// Asks for the signals and adds a suggestion to the list.
abstract interface class StockSignalsRemote {
  /// The signals. Throws a [FunctionException] with 403 for a minor.
  Future<StockSignals> fetch();

  /// Adds [itemName] to the shopping list; null when the server refused.
  Future<SuggestionAdded?> addToList(String itemName);
}

/// The real edge function and RPC.
class EdgeStockSignalsRemote implements StockSignalsRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<StockSignals> fetch() async {
    final response = await invokeEdge(
      _client,
      'zad-core-intelligence',
      body: <String, dynamic>{
        'action': 'stock_signals',
        'payload': <String, dynamic>{},
      },
    );
    final data = response.data;
    if (data is! Map || data['ok'] != true) {
      throw StateError('stock_signals answered $data');
    }
    return StockSignals.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  Future<SuggestionAdded?> addToList(String itemName) async {
    final result = await _client.rpc<dynamic>(
      'zad_stock_suggestion_add',
      params: <String, dynamic>{'p_item_name': itemName},
    );
    return SuggestionAdded.tryParse(result);
  }
}

/// The remote, replaceable in tests.
final Provider<StockSignalsRemote> stockSignalsRemoteProvider =
    Provider<StockSignalsRemote>(
      (ref) => EdgeStockSignalsRemote(ref.watch(supabaseClientProvider)),
    );
