/// The bank's record of the payment a receipt is for.
///
/// A payment reaches the app twice: the bank's notification (an expense or an
/// InstaPay transfer with `source_type = notification_listener`) and, later,
/// the receipt photographed for its lines. Saved as two expenses it is counted
/// twice. The matching lives on the server (`zad_receipt_bank_candidates`);
/// this file only names what the server answers, for the screen to show.
library;

/// `zad_transactions.source_type` of a row the bank channel recorded.
const String kBankSourceType = 'notification_listener';

/// What to do with the receipt and the bank's record, as the server suggests
/// and the customer picks.
enum BankAction {
  /// The same payment: no second deduction.
  link('link'),

  /// The bank's record is a withdrawal to cash; the receipt was paid with that
  /// cash, so it deducts from the cash wallet.
  treatAsWithdrawal('treat_as_withdrawal'),

  /// Another payment: both are recorded.
  separate('separate');

  new(this.wireName);

  /// The server's word for it.
  final String wireName;

  /// Reads the server's word; [link], the server's own default, otherwise.
  static BankAction fromWire(String? value) => values.firstWhere(
    (a) => a.wireName == value,
    orElse: () => BankAction.link,
  );
}

/// A bank-channel record a receipt may be for.
class BankCandidate {
  /// Creates a candidate.
  const new({
    required this.id,
    required this.isProposal,
    required this.txnKind,
    required this.amount,
    required this.merchant,
    required this.at,
    required this.suggested,
    this.needsClassification = false,
  });

  /// Reads one element of the server's answer.
  factory fromJson(Map<String, dynamic> json) => BankCandidate(
    id: json['id'] as String,
    isProposal: json['kind'] == 'proposal',
    txnKind: (json['txn_kind'] as String?) ?? 'expense',
    amount: (json['amount'] as num).toDouble(),
    merchant: (json['merchant'] as String?) ?? '',
    at: DateTime.parse(json['at'] as String),
    suggested: BankAction.fromWire(json['suggested'] as String?),
    needsClassification: json['status'] == 'needs_classification',
  );

  /// The row's id (a transaction's or a proposal's).
  final String id;

  /// A pending notification rather than a recorded row.
  final bool isProposal;

  /// `expense` or `transfer` (an InstaPay payment or a cash withdrawal).
  final String txnKind;

  /// The bank's amount.
  final double amount;

  /// The shop the bank named, or its own title.
  final String merchant;

  /// When the bank's message came.
  final DateTime at;

  /// What the server suggests.
  final BankAction suggested;

  /// A pending notification the bank could not classify yet: confirming it
  /// means saying it was an expense.
  final bool needsClassification;

  /// Whether the customer can say «paid in cash»: only a recorded row can be
  /// reclassified as a withdrawal.
  bool get canTreatAsWithdrawal => !isProposal;

  /// A recorded transfer, which linking turns into the expense.
  bool get isRecordedTransfer => !isProposal && txnKind == 'transfer';
}
