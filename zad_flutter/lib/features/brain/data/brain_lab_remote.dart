/// The server side of the lab: `brain_lab` on zad-core-intelligence.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/brain/domain/brain_lab.dart';

/// Asks the server for a lab computation. Nothing is written by either.
abstract interface class BrainLabRemote {
  /// The resilience projection of a decision.
  Future<ResilienceResult> resilience({
    double oneTimeCost,
    double monthlyCost,
    double monthlyIncomeChange,
  });

  /// The cheapest basket of the open shopping list.
  Future<BasketResult> basket();
}

/// The real edge function.
class EdgeBrainLabRemote implements BrainLabRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  Future<Map<String, dynamic>> _ask(Map<String, dynamic> payload) async {
    final response = await invokeEdge(
      _client,
      'zad-core-intelligence',
      body: <String, dynamic>{'action': 'brain_lab', 'payload': payload},
    );
    final data = response.data;
    if (data is! Map || data['ok'] != true) {
      throw StateError('brain_lab answered $data');
    }
    return Map<String, dynamic>.from(data);
  }

  @override
  Future<ResilienceResult> resilience({
    double oneTimeCost = 0,
    double monthlyCost = 0,
    double monthlyIncomeChange = 0,
  }) async => ResilienceResult.fromJson(
    await _ask(<String, dynamic>{
      'kind': 'resilience',
      'one_time_cost': oneTimeCost,
      'monthly_cost': monthlyCost,
      'monthly_income_change': monthlyIncomeChange,
    }),
  );

  @override
  Future<BasketResult> basket() async =>
      BasketResult.fromJson(await _ask(<String, dynamic>{'kind': 'basket'}));
}

/// The remote, replaceable in tests.
final Provider<BrainLabRemote> brainLabRemoteProvider =
    Provider<BrainLabRemote>(
      (ref) => EdgeBrainLabRemote(ref.watch(supabaseClientProvider)),
    );
