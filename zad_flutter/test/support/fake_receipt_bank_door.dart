// A receipt bank door that answers from a list and remembers what it was
// asked to settle. The real one is the server's `zad_receipt_bank_candidates`
// and the one door; nothing here decides anything.

import 'package:zad/shared/scan/data/receipt_bank_door.dart';
import 'package:zad/shared/scan/domain/bank_twin.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

/// A bank-channel record as the server answers for it.
BankCandidate bankCandidate(
  String id, {
  double amount = 248.75,
  String txnKind = 'expense',
  bool proposal = false,
  BankAction suggested = BankAction.link,
  String merchant = 'كازيون',
  DateTime? at,
  bool needsClassification = false,
}) => BankCandidate(
  id: id,
  isProposal: proposal,
  txnKind: txnKind,
  amount: amount,
  merchant: merchant,
  at: at ?? DateTime.utc(2026, 9, 20, 7),
  suggested: suggested,
  needsClassification: needsClassification,
);

/// The fake.
class FakeReceiptBankDoor implements ReceiptBankDoor {
  /// What the server answers with.
  List<BankCandidate> answer = <BankCandidate>[];

  /// When set, every call throws it.
  Error? failWith;

  /// What was asked and settled, in order: `candidates:<total>:<paidWith>`,
  /// `link:<id>`, `cash:<id>`.
  final List<String> calls = <String>[];

  @override
  Future<List<BankCandidate>> candidates({
    required double total,
    required DateTime spentAt,
    Wallet? paidWith,
  }) async {
    calls.add('candidates:$total:${paidWith?.wireName}');
    if (failWith != null) throw failWith!;
    return answer;
  }

  @override
  Future<void> link(
    String transactionId, {
    required String receiptId,
    required String title,
    String? category,
    String? merchantName,
  }) async {
    calls.add('link:$transactionId');
    if (failWith != null) throw failWith!;
  }

  @override
  Future<void> treatAsWithdrawal(
    String transactionId, {
    required String receiptId,
  }) async {
    calls.add('cash:$transactionId');
    if (failWith != null) throw failWith!;
  }
}
