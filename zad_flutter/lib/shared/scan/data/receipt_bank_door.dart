/// The server side of the receipt's bank twin: who the candidates are (a read)
/// and the two writes that settle the bank's record, both through the one door.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/scan/domain/bank_twin.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

/// Candidates and settlements for one receipt.
abstract interface class ReceiptBankDoor {
  /// The bank records [total] at [spentAt] may be, best first. The server
  /// decides; [paidWith] is passed along and never filters.
  Future<List<BankCandidate>> candidates({
    required double total,
    required DateTime spentAt,
    Wallet? paidWith,
  });

  /// Makes the bank's recorded [transactionId] the receipt's expense: no second
  /// row, a transfer becomes an expense (`money.logged` with `links_to`).
  Future<void> link(
    String transactionId, {
    required String receiptId,
    required String title,
    String? category,
    String? merchantName,
  });

  /// Says the bank's recorded [transactionId] was a withdrawal to cash
  /// (`money.reclassified_cash_withdrawal`), so the receipt can come out of the
  /// cash wallet.
  Future<void> treatAsWithdrawal(
    String transactionId, {
    required String receiptId,
  });
}

/// The real one.
class SupabaseReceiptBankDoor implements ReceiptBankDoor {
  /// Creates it over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<List<BankCandidate>> candidates({
    required double total,
    required DateTime spentAt,
    Wallet? paidWith,
  }) async {
    final answer = await _client.rpc<dynamic>(
      'zad_receipt_bank_candidates',
      params: <String, dynamic>{
        'p_total': total,
        'p_spent_at': spentAt.toUtc().toIso8601String(),
        'p_paid_with': paidWith?.wireName,
      },
    );
    if (answer is! List) return const <BankCandidate>[];
    return <BankCandidate>[
      for (final row in answer)
        if (row is Map) BankCandidate.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  @override
  Future<void> link(
    String transactionId, {
    required String receiptId,
    required String title,
    String? category,
    String? merchantName,
  }) async {
    await commitMyIntent(
      _client,
      kind: 'money.logged',
      clientEventId: 'receipt_link:$receiptId',
      payload: <String, dynamic>{
        'links_to': transactionId,
        'title': title,
        'category': ?category,
        'merchant_name': ?merchantName,
      },
    );
  }

  @override
  Future<void> treatAsWithdrawal(
    String transactionId, {
    required String receiptId,
  }) async {
    await commitMyIntent(
      _client,
      kind: 'money.reclassified_cash_withdrawal',
      clientEventId: 'receipt_cash:$receiptId',
      payload: <String, dynamic>{'item_id': transactionId},
    );
  }
}

/// The door the scan screens use; tests replace it.
final Provider<ReceiptBankDoor> receiptBankDoorProvider =
    Provider<ReceiptBankDoor>(
      (ref) => SupabaseReceiptBankDoor(ref.watch(supabaseClientProvider)),
    );
