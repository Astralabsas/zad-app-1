/// The receipt scanner's state.
///
/// Nothing here writes on its own. The model's reading is shown, the customer
/// corrects it if it is wrong, and only then does it become a transaction —
/// the same preview-before-write rule the Kotlin camera screen follows and the
/// same one the proposals screen is built on. A scan that silently recorded
/// what it thought it saw would be the worst of both: wrong figures, and no
/// moment where anybody could have caught them.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/scan/application/receipt_purchase.dart';
import 'package:zad/shared/inventory/application/pantry_intake.dart';
import 'package:zad/shared/inventory/domain/receipt_intake.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/pharmacy/domain/pharmacy_intake.dart';
import 'package:zad/shared/proposals/application/proposals_controller.dart';
import 'package:zad/shared/proposals/domain/transaction_proposal.dart';
import 'package:zad/shared/purchases/data/purchases_repository.dart';
import 'package:zad/shared/purchases/domain/purchase.dart';
import 'package:zad/shared/scan/data/receipt_bank_door.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/bank_twin.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/transactions/data/cash_left.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

/// Where a scan has got to.
enum ScanStage {
  /// Nothing in hand.
  idle,

  /// The picker is open, or the image is with the model.
  working,

  /// A reading is on screen, waiting to be confirmed.
  ready,

  /// The call succeeded and read nothing usable. A steadier photograph fixes
  /// this; retrying the same image does not.
  unreadable,

  /// The call itself failed. Retrying the same image is exactly right.
  failed,
}

/// What a saved pharmacy receipt did to the pharmacy.
class PharmacyIntakeResult {
  /// Creates a result.
  const new({
    required this.added,
    required this.toppedUp,
    required this.ticked,
    this.uncounted = 0,
    this.failed = false,
  });

  /// New medicines.
  final int added;

  /// Tracked medicines that got more.
  final int toppedUp;

  /// Shopping-list lines ticked off.
  final int ticked;

  /// Lines left out because nobody said how many they hold.
  final int uncounted;

  /// The purchase was saved but not every medicine reached the pharmacy.
  final bool failed;
}

/// What the scan screen draws.
class ScanView {
  /// Creates a view.
  const new({
    this.stage = ScanStage.idle,
    this.receipt,
    this.isSaving = false,
    this.error,
    this.excludedItems = const <int>{},
    this.addToPantry = true,
    this.recordExpense = true,
    this.lastIntake,
    this.pharmacy = const <RestockProposal>[],
    this.pharmacyCounts = const <int, int>{},
    this.addToPharmacy = true,
    this.lastPharmacyIntake,
    this.bankCandidate,
    this.bankChoice,
    this.deductFromBalance = true,
    this.savedQueued = false,
    this.cashLeft,
  });

  /// Where things stand.
  final ScanStage stage;

  /// The reading, once there is one.
  final ScannedReceipt? receipt;

  /// Whether a save is in flight.
  final bool isSaving;

  /// The transport failure behind [ScanStage.failed].
  final Object? error;

  /// Receipt lines the customer unticked — by index into the reading's items.
  final Set<int> excludedItems;

  /// Whether a grocery receipt's ticked lines go into the pantry on save.
  final bool addToPantry;

  /// Whether the receipt's total is deducted. Off when the customer paid
  /// cash that was already taken off the balance (stock-only save).
  final bool recordExpense;

  /// What the last save did to the pantry, for the screen to say so.
  final PantryIntakeResult? lastIntake;

  /// What each line of a pharmacy receipt would do, by index into the
  /// reading's items — worked out when the reading arrives, from the
  /// medicines on the phone.
  final List<RestockProposal> pharmacy;

  /// Counts the customer gave, by line — for a box whose contents the name
  /// does not print, or a count they corrected.
  final Map<int, int> pharmacyCounts;

  /// Whether a pharmacy receipt's ticked lines go into the pharmacy on save.
  final bool addToPharmacy;

  /// What the last save did to the pharmacy.
  final PharmacyIntakeResult? lastPharmacyIntake;

  /// The bank's record for this same payment, when the server found one
  /// (`zad_receipt_bank_candidates`) — saving would otherwise count it twice.
  final BankCandidate? bankCandidate;

  /// What the customer picked for [bankCandidate]; null until they pick, then
  /// the server's suggestion stands.
  final BankAction? bankChoice;

  /// With no bank match: whether saving deducts the total from the balance.
  /// False records the lines only (server `lines_only`).
  final bool deductFromBalance;

  /// Whether the bank has a record for this receipt, recorded or pending.
  bool get hasBankMatch => bankCandidate != null;

  /// What saving does with [bankCandidate]: the customer's pick, else the
  /// server's suggestion. «Paid in cash» only exists for a recorded row; for a
  /// pending notification it is the receipt on its own.
  BankAction get bankAction {
    final candidate = bankCandidate;
    final action = bankChoice ?? candidate?.suggested ?? BankAction.separate;
    if (action == BankAction.treatAsWithdrawal &&
        !(candidate?.canTreatAsWithdrawal ?? false)) {
      return BankAction.separate;
    }
    return action;
  }

  /// Whether the «اخصم ولا بنود بس» question applies: no bank match, and
  /// there are lines to record without a deduction.
  bool get offersRecordOnly =>
      !hasBankMatch && (offersPantry || offersPharmacy);

  /// The last save is queued with lines the pantry or the pharmacy will get
  /// once it is sent — no network, or older writes still ahead of it.
  final bool savedQueued;

  /// The cash in hand after the receipt just saved was paid in cash; null
  /// otherwise, or when the ledger could not be read.
  final double? cashLeft;

  /// Whether this reading can go into the pharmacy.
  bool get offersPharmacy =>
      receipt?.type == ReceiptType.pharmacy && pharmacy.isNotEmpty;

  /// [pharmacy], with the customer's counts applied.
  List<RestockProposal> get pharmacyWithCounts => <RestockProposal>[
    for (final (i, p) in pharmacy.indexed)
      if (pharmacyCounts[i] case final count?) p.withCount(count) else p,
  ];

  /// Whether this reading can go into the pantry at all. Groceries only: a
  /// restaurant bill's lines are meals, and a pharmacy's are medicines.
  bool get offersPantry =>
      receipt?.type == ReceiptType.grocery &&
      (receipt?.items.isNotEmpty ?? false);

  /// Whether the screen is waiting on the camera or the model.
  bool get isWorking => stage == ScanStage.working;

  /// A copy with the given fields replaced.
  ScanView copyWith({
    ScanStage? stage,
    ScannedReceipt? receipt,
    bool? isSaving,
    Object? error,
    bool clearError = false,
    bool clearReceipt = false,
    Set<int>? excludedItems,
    bool? addToPantry,
    bool? recordExpense,
    List<RestockProposal>? pharmacy,
    Map<int, int>? pharmacyCounts,
    bool? addToPharmacy,
    BankCandidate? bankCandidate,
    bool clearBankCandidate = false,
    BankAction? bankChoice,
    bool clearBankChoice = false,
    bool? deductFromBalance,
  }) => ScanView(
    stage: stage ?? this.stage,
    receipt: clearReceipt ? null : (receipt ?? this.receipt),
    isSaving: isSaving ?? this.isSaving,
    error: clearError ? null : (error ?? this.error),
    excludedItems: excludedItems ?? this.excludedItems,
    addToPantry: addToPantry ?? this.addToPantry,
    recordExpense: recordExpense ?? this.recordExpense,
    pharmacy: pharmacy ?? this.pharmacy,
    pharmacyCounts: pharmacyCounts ?? this.pharmacyCounts,
    addToPharmacy: addToPharmacy ?? this.addToPharmacy,
    bankCandidate: clearBankCandidate
        ? null
        : (bankCandidate ?? this.bankCandidate),
    bankChoice: clearBankChoice ? null : (bankChoice ?? this.bankChoice),
    deductFromBalance: deductFromBalance ?? this.deductFromBalance,
  );
}

/// Drives one scan from shutter to saved row.
class ScanController extends Notifier<ScanView> {
  @override
  ScanView build() => const ScanView();

  /// Takes a photograph and has it read.
  Future<void> scan(ReceiptImageSource source) => _read(
    () => ref
        .read(receiptCameraProvider)
        .capture(source, purpose: PhotoPurpose.receipt),
  );

  /// The picture whose reading failed, kept so an ad can pay for it without
  /// a second shot.
  ({Uint8List image, String mimeType})? _failed;

  /// Whether the reading on screen was already sent again after an ad.
  bool get retriedAfterAd => _retried;
  bool _retried = false;

  // Kept per reading so retrying a save reuses the same idempotency id and
  // never records a second purchase after one already landed.
  String? _purchaseId;
  bool _saved = false;

  /// Reads the picture that failed again; nothing without one.
  Future<void> retryRefused() async {
    final failed = _failed;
    if (failed == null || state.stage != ScanStage.failed) return;
    await _read(
      () async => failed.image,
      mimeType: failed.mimeType,
      afterAd: true,
    );
  }

  /// Has a picture that is already here read — one shared to Zad from
  /// another app (ZAD_PLAN ٣.٣).
  Future<void> scanImage(Uint8List image, {String mimeType = 'image/jpeg'}) =>
      _read(() async => image, mimeType: mimeType);

  Future<void> _read(
    Future<Uint8List?> Function() take, {
    String mimeType = 'image/jpeg',
    bool afterAd = false,
  }) async {
    if (!ref.mounted || state.isWorking) return;
    _failed = null;
    _retried = afterAd;
    _purchaseId = null;
    _saved = false;

    final userId = ref.read(signedInUserIdProvider)();
    if (userId == null || userId.isEmpty) {
      state = state.copyWith(
        stage: ScanStage.failed,
        error: StateError('no signed-in user to scan a receipt for'),
      );
      return;
    }

    state = const ScanView(stage: ScanStage.working);

    Uint8List? image;
    try {
      image = await take();
      if (!ref.mounted) return;
      // Backed out of the picker. Not a failure and not worth a message —
      // the screen goes back to where it was.
      if (image == null) {
        state = const ScanView();
        return;
      }

      final receipt = await ref
          .read(receiptScannerProvider)
          .scan(userId: userId, image: image, mimeType: mimeType);
      if (!ref.mounted) return;

      final match = receipt.isUsable ? await _bankCandidateFor(receipt) : null;
      if (!ref.mounted) return;
      state = ScanView(
        stage: receipt.isUsable ? ScanStage.ready : ScanStage.unreadable,
        receipt: receipt.isUsable ? receipt : null,
        pharmacy: receipt.isUsable ? _proposalsFor(receipt) : const [],
        bankCandidate: match,
      );
    } on Object catch (error) {
      if (!ref.mounted) return;
      if (image != null) _failed = (image: image, mimeType: mimeType);
      state = ScanView(stage: ScanStage.failed, error: error);
    }
  }

  /// Applies a correction the customer made before saving.
  void correct({
    double? total,
    String? category,
    ReceiptType? type,
    Wallet? paidWith,
  }) {
    final current = state.receipt;
    if (!ref.mounted || current == null) return;
    final next = current.copyWith(
      total: total,
      category: category,
      type: type,
      paidWith: paidWith,
    );
    state = type == null || type == current.type
        ? state.copyWith(receipt: next)
        : state.copyWith(
            receipt: next,
            pharmacy: _proposalsFor(next),
            pharmacyCounts: const <int, int>{},
          );
    // The bank's record depends on the amount and on how it was paid.
    if (total != null || paidWith != null || type != null) {
      unawaited(_refreshBank(next));
    }
  }

  /// Asks the server again who the bank's record is, after a correction. An
  /// answer for a reading that has since changed again is dropped.
  Future<void> _refreshBank(ScannedReceipt asked) async {
    final found = await _bankCandidateFor(asked);
    if (!ref.mounted) return;
    final now = state.receipt;
    if (now == null || now.total != asked.total || now.type != asked.type) {
      return;
    }
    if (found == null) {
      state = state.copyWith(clearBankCandidate: true, clearBankChoice: true);
    } else if (found.id != state.bankCandidate?.id) {
      state = state.copyWith(bankCandidate: found, clearBankChoice: true);
    }
  }

  /// The one question before saving, when the bank has a record for this
  /// receipt: the same payment, paid in cash, or something else.
  void setBankChoice(BankAction choice) {
    if (!ref.mounted) return;
    state = state.copyWith(bankChoice: choice);
  }

  /// «اخصم وسجّل ولا سجّل البنود بس» — with no bank match.
  void setDeductFromBalance({required bool value}) {
    if (!ref.mounted) return;
    state = state.copyWith(deductFromBalance: value);
  }

  /// The server's first candidate for [receipt] — null for anything that is
  /// not a purchase, with no amount, or when the server cannot be asked
  /// (nothing to link then, save as usual).
  Future<BankCandidate?> _bankCandidateFor(ScannedReceipt receipt) async {
    if (!receipt.type.isPurchase || receipt.total <= 0) return null;
    try {
      final found = await ref
          .read(receiptBankDoorProvider)
          .candidates(
            total: receipt.total,
            spentAt: _spentAt(receipt),
            paidWith: receipt.paidWith,
          );
      return found.isEmpty ? null : found.first;
    } on Object {
      return null;
    }
  }

  /// Ticks or unticks one receipt line for the pantry.
  void toggleItem(int index) {
    if (!ref.mounted || state.receipt == null) return;
    final next = <int>{...state.excludedItems};
    if (!next.remove(index)) next.add(index);
    state = state.copyWith(excludedItems: next);
  }

  /// Whether the ticked lines go into the pantry on save.
  void setAddToPantry({required bool value}) {
    if (ref.mounted) state = state.copyWith(addToPantry: value);
  }

  /// Whether the receipt's total is deducted on save.
  void setRecordExpense({required bool value}) {
    if (ref.mounted) state = state.copyWith(recordExpense: value);
  }

  /// Whether a pharmacy receipt's ticked lines go into the pharmacy on save.
  void setAddToPharmacy({required bool value}) {
    if (ref.mounted) state = state.copyWith(addToPharmacy: value);
  }

  /// How many units receipt line [index] adds — the customer's count, which
  /// replaces whatever the name suggested.
  void setPharmacyCount(int index, int count) {
    if (!ref.mounted || index < 0 || index >= state.pharmacy.length) return;
    if (count < 1) return;
    state = state.copyWith(
      pharmacyCounts: <int, int>{...state.pharmacyCounts, index: count},
    );
  }

  /// Records the receipt as an expense.
  ///
  /// The instant to record [receipt]'s expense at: its printed day when it
  /// has one, the moment of the scan otherwise. The zone is looked up only
  /// when a date needs it.
  DateTime _spentAt(ScannedReceipt receipt) {
    final now = ref.read(nowProvider)();
    final printed = receipt.purchasedOn;
    if (printed == null) return now;
    tz.Location zone;
    try {
      zone = tz.getLocation(ref.read(accountTimeZoneProvider));
    } on Object {
      zone = tz.UTC;
    }
    return receiptSpentAt(printed, now, zone);
  }

  /// The lines into the pantry with no expense: the customer paid cash that
  /// was already deducted when it was withdrawn.
  Future<bool> _saveStockOnly(ScannedReceipt receipt) async {
    if (!state.offersPantry || !state.addToPantry) return false;
    final medicines = medicineLinesOf(receipt);
    final lines = <IntakeLine>[
      for (final (i, item) in receipt.items.indexed)
        if (!state.excludedItems.contains(i) &&
            !medicines.contains(i) &&
            item.name.trim().isNotEmpty)
          IntakeLine(
            name: item.name,
            quantity: wholeCount(item.quantity),
            unit: item.unit,
            category: item.category,
          ),
    ];
    if (lines.isEmpty) return false;
    state = state.copyWith(isSaving: true);
    try {
      final result = await intakeIntoPantry(ref, lines);
      _saved = true;
      await afterReceiptPurchase(ref, lines: const <PurchaseLine>[]);
      if (ref.mounted) state = ScanView(lastIntake: result);
      return true;
    } on Object catch (error) {
      if (!ref.mounted) return false;
      state = state.copyWith(isSaving: false, error: error);
      return false;
    }
  }

  /// Refuses a [ReceiptType.budgetCard]: its `total` is a balance the customer
  /// *has*, so recording it as money spent would be wrong in both the amount
  /// and the direction. [useAsMonthlyLimit] is what that reading is for.
  Future<bool> saveAsTransaction() async {
    final receipt = state.receipt;
    if (!ref.mounted || receipt == null || state.isSaving || _saved) {
      return false;
    }
    if (!receipt.type.isPurchase) return false;
    if (receipt.total <= 0) return false;

    final userId = ref.read(signedInUserIdProvider)();
    if (userId == null || userId.isEmpty) return false;

    if (!state.recordExpense) return await _saveStockOnly(receipt);

    state = state.copyWith(isSaving: true);

    try {
      // One purchase through one door (ZAD_PLAN ٣.٦): the money, the pantry,
      // the pharmacy and the crowd prices are written together on the server
      // or not at all — never an expense whose pantry failed after it.
      final purchases = ref.read(purchasesRepositoryProvider);
      final id = _purchaseId ??= purchases.newId();
      final bank = state.bankCandidate;
      final action = state.bankAction;
      // «Same payment» completes the bank's record instead of adding one;
      // «paid in cash» turns that record into a withdrawal and the receipt
      // comes out of the cash wallet; «something else» records both.
      final merge =
          bank != null && !bank.isProposal && action == BankAction.link;
      final mergeProposal =
          bank != null && bank.isProposal && action == BankAction.link;
      final cashPaid = bank != null && action == BankAction.treatAsWithdrawal;
      final wallet = cashPaid ? Wallet.cash : receipt.paidWith ?? Wallet.card;
      // No bank record and the customer chose «سجّل البنود بس».
      final linesOnly = !state.hasBankMatch && !state.deductFromBalance;
      final category = receipt.hasKnownCategory ? receipt.category : null;
      final store = receipt.storeName.isEmpty ? null : receipt.storeName;

      final pantry = state.offersPantry && state.addToPantry
          ? pantryLinesOf(receipt, excluded: state.excludedItems)
          : const <PurchaseLine>[];
      final shopMedicines = state.offersPantry && state.addToPantry
          ? groceryMedicineProposals(
              ref,
              receipt,
              excluded: state.excludedItems,
            )
          : const <RestockProposal>[];
      final pharmacy = state.offersPharmacy && state.addToPharmacy
          ? pharmacyLinesOf(ref, <RestockProposal>[
              for (final (i, p) in state.pharmacyWithCounts.indexed)
                if (!state.excludedItems.contains(i)) p,
            ])
          : shopMedicines.isNotEmpty
          ? pharmacyLinesOf(ref, shopMedicines)
          : null;
      final lines = <PurchaseLine>[...pantry, ...?pharmacy?.lines];
      if (linesOnly && lines.isEmpty) {
        throw StateError('no lines to record without a deduction');
      }

      // A pending bank notification is completed, not duplicated: it is
      // confirmed (the server posts the expense), then the receipt's lines
      // go onto that expense through `merge_with`.
      String? proposalTxnId;
      if (mergeProposal) {
        final outcome = await ref
            .read(proposalsControllerProvider.notifier)
            .decide(
              bank.id,
              bank.needsClassification
                  ? ProposalDecision.expense
                  : ProposalDecision.confirm,
            );
        proposalTxnId = outcome?.transactionId;
        if (proposalTxnId == null) {
          throw StateError('bank notification was not confirmed');
        }
      }

      // The bank's record is settled through the one door before the receipt
      // goes in: a transfer (an InstaPay payment) becomes the expense it was,
      // a card row «paid in cash» becomes a withdrawal. Both are idempotent.
      if (merge && bank.isRecordedTransfer) {
        await ref
            .read(receiptBankDoorProvider)
            .link(
              bank.id,
              receiptId: id,
              title: receipt.title,
              category: category,
              merchantName: store,
            );
      } else if (cashPaid) {
        await ref
            .read(receiptBankDoorProvider)
            .treatAsWithdrawal(bank.id, receiptId: id);
      }

      // Read before the purchase goes, so the spend is counted once. A
      // withdrawal this receipt reclassified is already on the ledger.
      final cashLeft =
          wallet == Wallet.cash && !linesOnly && !merge && !mergeProposal
          ? await ref.read(cashLeftProvider)(receipt.total)
          : null;

      final outcome = await purchases.record(
        Purchase(
          id: id,
          // On a merge the bank's row keeps its own amount and time; these
          // only have to be valid.
          amount: linesOnly
              ? null
              : merge || mergeProposal
              ? bank.amount
              : receipt.total,
          title: receipt.title,
          // The printed date's month, not the scan's.
          spentAt: merge || mergeProposal ? bank.at : _spentAt(receipt),
          // So the brain can tell a photographed receipt from a typed
          // figure (provenance, 2026-10-11).
          sourceType: 'receipt',
          category: category,
          // What the receipt says it was paid with (or what the customer
          // picked); card, the commoner, when it says nothing.
          wallet: wallet,
          merchantName: store,
          mergeWith: merge ? bank.id : proposalTxnId,
          // «something else» or «paid in cash»: the customer already
          // answered the question the server would ask.
          allowDuplicate: bank != null && !merge && !mergeProposal,
          lines: lines,
        ),
        // One payment, one expense: the bank's row takes the shop and the
        // category, and keeps its amount and time (they are the bank's).
        shownAs: linesOnly
            ? null
            : merge
            ? _bankRowShown(bank, title: receipt.title, category: category)
            : mergeProposal
            ? ZadTransaction.expense(
                id: proposalTxnId!,
                userId: userId,
                amount: bank.amount,
                title: receipt.title,
                createdAt: bank.at,
                wallet: wallet,
                category: category,
                merchantName: store,
                sourceType: kBankSourceType,
              )
            : ZadTransaction.expense(
                id: id,
                userId: userId,
                amount: receipt.total,
                title: receipt.title,
                createdAt: _spentAt(receipt),
                wallet: wallet,
                category: category,
                merchantName: store,
                sourceType: 'receipt',
              ),
      );
      _saved = true;
      _purchaseId = null;

      await afterReceiptPurchase(ref, lines: lines, pharmacy: pharmacy?.plan);

      if (ref.mounted) {
        final plan = pharmacy?.plan;
        state = ScanView(
          lastIntake: outcome != null && pantry.isNotEmpty
              ? pantryResultOf(outcome)
              : null,
          lastPharmacyIntake: outcome != null && plan != null
              ? PharmacyIntakeResult(
                  added: plan.additions.length,
                  toppedUp: plan.restocks.length,
                  ticked: plan.bought.length,
                  uncounted: plan.uncounted,
                  failed:
                      outcome.pharmacyRestocked <
                      plan.additions.length + plan.restocks.length,
                )
              : null,
          savedQueued: outcome == null && lines.isNotEmpty,
          cashLeft: cashLeft,
        );
      }
      return true;
    } on Object catch (error) {
      if (!ref.mounted) return false;
      state = state.copyWith(isSaving: false, error: error);
      return false;
    }
  }

  /// The bank's recorded row as the phone shows it once the receipt completes
  /// it: its own amount and time, the receipt's shop and category.
  ZadTransaction _bankRowShown(
    BankCandidate bank, {
    required String title,
    String? category,
  }) {
    ZadTransaction? cached;
    try {
      for (final t in ref.read(transactionsRepositoryProvider).allCached()) {
        if (t.id == bank.id) cached = t;
      }
    } on Object {
      cached = null;
    }
    if (cached != null) {
      return cached.edited(
        title: title,
        amount: bank.amount,
        category: category ?? cached.category,
      );
    }
    return ZadTransaction.expense(
      id: bank.id,
      userId: ref.read(signedInUserIdProvider)() ?? '',
      amount: bank.amount,
      title: title,
      createdAt: bank.at,
      wallet: Wallet.card,
      category: category,
      sourceType: kBankSourceType,
    );
  }

  List<RestockProposal> _proposalsFor(ScannedReceipt receipt) =>
      pharmacyProposalsFor(ref, receipt);

  /// Takes a balance card's figure as the cycle's ceiling.
  ///
  /// This is the whole reason `budget_card` is a case rather than a label. The
  /// customer photographed a salary notice or a balance screen; the useful
  /// thing to do with that number is set the budget, which is otherwise typed
  /// by hand.
  Future<bool> useAsMonthlyLimit() async {
    final receipt = state.receipt;
    if (!ref.mounted || receipt == null || state.isSaving) return false;
    if (receipt.total <= 0) return false;

    state = state.copyWith(isSaving: true);
    final saved = await ref
        .read(settingsControllerProvider.notifier)
        .setMonthlyLimit(receipt.total);

    if (!ref.mounted) return saved;
    state = saved ? const ScanView() : state.copyWith(isSaving: false);
    return saved;
  }

  /// Throws the reading away.
  void reset() {
    _purchaseId = null;
    _saved = false;
    if (ref.mounted) state = const ScanView();
  }
}

/// What each line of a pharmacy reading would do, against the medicines on
/// the phone. Empty for anything that is not a pharmacy receipt.
List<RestockProposal> pharmacyProposalsFor(Ref ref, ScannedReceipt receipt) {
  if (receipt.type != ReceiptType.pharmacy || receipt.items.isEmpty) {
    return const <RestockProposal>[];
  }
  return _restockProposals(ref, receipt.items);
}

/// What the medicines on a shop's receipt (a supermarket's Panadol) would do
/// to the pharmacy, leaving out the indices in [excluded]. They never go into
/// the pantry (`pantryLinesOf`).
List<RestockProposal> groceryMedicineProposals(
  Ref ref,
  ScannedReceipt receipt, {
  Set<int> excluded = const <int>{},
}) {
  final lines = medicineLinesOf(receipt).difference(excluded);
  if (lines.isEmpty) return const <RestockProposal>[];
  // A pharmacy that cannot be read makes them new medicines: they are
  // already out of the pantry, and must not vanish from both.
  return _restockProposals(ref, <ScannedReceiptItem>[
    for (final (i, item) in receipt.items.indexed)
      if (lines.contains(i)) item,
  ], unreadableIsEmpty: true);
}

List<RestockProposal> _restockProposals(
  Ref ref,
  List<ScannedReceiptItem> items, {
  bool unreadableIsEmpty = false,
}) {
  try {
    List<Medicine> medicines;
    try {
      medicines = ref.read(pharmacyRepositoryProvider).cached();
    } on Object {
      if (!unreadableIsEmpty) rethrow;
      medicines = const <Medicine>[];
    }
    return <RestockProposal>[
      for (final item in items)
        proposeRestock(
          PharmacyLine(
            name: item.name,
            packs: wholeCount(item.quantity),
            unit: item.unit,
            category: medicineCategory(item.category),
          ),
          medicines,
        ),
    ];
  } on Object {
    // No pharmacy to read is no offer, not a failed scan: the expense is
    // still the part that matters.
    return const <RestockProposal>[];
  }
}

/// Takes a balance card's figure as the cycle's ceiling.
///
/// This is the whole reason `budget_card` is a case rather than a label. The
/// customer photographed a salary notice or a balance screen; the useful
/// thing to do with that number is set the budget, which is otherwise typed
/// by hand.

/// One scan.
final scanControllerProvider = NotifierProvider<ScanController, ScanView>(
  ScanController.new,
);
