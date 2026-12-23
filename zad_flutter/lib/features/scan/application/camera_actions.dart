/// What Kotlin's `CameraScreen` does with a confirmed reading — the view
/// model's `injectScannedItems`, `addPharmacyItem`, `injectPharmacyReceipt`
/// and the receipt's `addTransaction` — over this client's existing intake:
/// merged counts, the shopping list ticked off, the learners told.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/scan/application/receipt_purchase.dart';
import 'package:zad/features/scan/application/scan_controller.dart';
import 'package:zad/shared/inventory/application/pantry_intake.dart';
import 'package:zad/shared/inventory/domain/receipt_intake.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';
import 'package:zad/shared/pharmacy/domain/pharmacy_intake.dart';
import 'package:zad/shared/purchases/data/purchases_repository.dart';
import 'package:zad/shared/purchases/domain/purchase.dart';
import 'package:zad/shared/scan/data/receipt_bank_door.dart';
import 'package:zad/shared/scan/data/vision_scanner.dart';
import 'package:zad/shared/scan/domain/bank_twin.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

/// Kotlin's `InjectionResult.summary`.
String intakeSummary(ZadL10n l, PantryIntakeResult r) {
  final parts = <String>[
    if (r.added > 0) l.camSumAdded(r.added),
    if (r.toppedUp > 0) l.camSumTopped(r.toppedUp),
    if (r.ticked > 0) l.camSumTicked(r.ticked),
  ];
  return parts.isEmpty ? l.camSumNone : parts.join(' + ');
}

/// Kotlin's household receipt test: every line cleaning, household or
/// maintenance.
bool isHouseholdReceipt(ScannedReceipt r) =>
    r.items.isNotEmpty &&
    r.items.every(
      (i) => const <String>{
        'تنظيف', // l10n: data
        'أدوات منزلية', // l10n: data
        'صيانة', // l10n: data
      }.contains(i.category),
    );

/// The camera screen's writes.
class CameraActions extends Notifier<void> {
  @override
  void build() {}

  /// Kotlin's `injectScannedItems`.
  Future<String> injectPantry(List<IntakeLine> lines) async => intakeSummary(
    ref.read(zadL10nProvider),
    await intakeIntoPantry(ref, lines),
  );

  /// Kotlin's `addPharmacyItem` from a scanned box.
  Future<void> addMedicine(ScannedMedicine m) => ref
      .read(pharmacyControllerProvider.notifier)
      .add(
        name: m.name,
        quantity: m.quantity,
        unit: m.unit,
        dailyDoseCount: m.dailyDoseCount,
        doseTimes: m.doseTimes,
        expiryDate: m.expiryDate,
        activeIngredient: m.activeIngredient,
        dosage: m.dosage,
        category: m.category,
      );

  /// The bank's recorded expense the server says to link a receipt of
  /// [amount] to, if any. Only a plain bank expense is completed.
  Future<BankCandidate?> _bankTwin(double amount, DateTime now) async {
    try {
      final found = await ref
          .read(receiptBankDoorProvider)
          .candidates(total: amount, spentAt: now);
      for (final c in found) {
        if (!c.isProposal &&
            c.txnKind == 'expense' &&
            c.suggested == BankAction.link) {
          return c;
        }
      }
    } on Object {
      return null;
    }
    return null;
  }

  /// The bank charge of an earlier day that a receipt of [amount] may be: the
  /// camera asks about that one before saving. Today's is one payment.
  Future<BankCandidate?> olderBankCharge(double amount) async {
    if (amount <= 0) return null;
    final now = ref.read(nowProvider)();
    final twin = await _bankTwin(amount, now);
    if (twin == null) return null;
    final at = twin.at.toLocal();
    final today = now.toLocal();
    return at.year == today.year &&
            at.month == today.month &&
            at.day == today.day
        ? null
        : twin;
  }

  /// The receipt as one purchase through `zad_record_purchase` (ZAD_PLAN
  /// ٣.٦): the expense and its lines together, or neither. The bank's row
  /// for the same payment takes the shop instead of a second expense, as on
  /// the receipt sheet. Returns what the server did, or null while queued.
  Future<PurchaseOutcome?> _purchase({
    required String title,
    required double amount,
    required String sourceType,
    required List<PurchaseLine> lines,
    String? category,
    String? merchantName,
    bool separate = false,
  }) async {
    final userId = ref.read(signedInUserIdProvider)();
    if (userId == null || userId.isEmpty) return null;
    final purchases = ref.read(purchasesRepositoryProvider);
    final id = purchases.newId();
    final now = ref.read(nowProvider)();
    final store = (merchantName?.trim().isEmpty ?? true)
        ? null
        : merchantName!.trim();
    final name = title.trim().isEmpty
        ? ref.read(zadL10nProvider).camReceiptName
        : title.trim();
    // The server says who the bank's record is. [separate]: the customer was
    // asked and said it is another payment.
    final twin = separate ? null : await _bankTwin(amount, now);
    ZadTransaction? bankRow;
    if (twin != null) {
      for (final t in ref.read(transactionsRepositoryProvider).allCached()) {
        if (t.id == twin.id) bankRow = t;
      }
    }
    return await purchases.record(
      Purchase(
        id: id,
        amount: twin?.amount ?? amount,
        title: name,
        spentAt: twin?.at ?? now,
        sourceType: sourceType,
        category: category,
        merchantName: store,
        mergeWith: twin?.id,
        allowDuplicate: separate,
        lines: lines,
      ),
      shownAs: twin == null
          ? ZadTransaction.expense(
              id: id,
              userId: userId,
              amount: amount,
              title: name,
              createdAt: now,
              wallet: Wallet.card,
              category: category,
              sourceType: sourceType,
              merchantName: store,
            )
          : (bankRow?.edited(
                  title: name,
                  amount: twin.amount,
                  category: category ?? bankRow.category,
                ) ??
                ZadTransaction.expense(
                  id: twin.id,
                  userId: userId,
                  amount: twin.amount,
                  title: name,
                  createdAt: twin.at,
                  wallet: Wallet.card,
                  category: category,
                  sourceType: kBankSourceType,
                  merchantName: store,
                )),
    );
  }

  /// A receipt's lines into the pantry, through the purchase when it has a
  /// total. Returns the pantry summary.
  Future<String> _pantryReceipt(
    ScannedReceipt r, {
    String? category,
    bool separate = false,
    ReceiptSaveMode mode = ReceiptSaveMode.deductAndStock,
  }) async {
    if (mode == ReceiptSaveMode.stockOnly) {
      // The money was already deducted: the pantry alone, no expense.
      return await injectPantry(_lines(r));
    }
    final stock = mode == ReceiptSaveMode.deductAndStock;
    final pantry = stock ? pantryLinesOf(r) : const <PurchaseLine>[];
    // A supermarket's Panadol goes to the pharmacy, not the pantry.
    final medicines = stock
        ? groceryMedicineProposals(ref, r)
        : const <RestockProposal>[];
    final pharmacy = medicines.isEmpty ? null : pharmacyLinesOf(ref, medicines);
    if (r.total <= 0) {
      // No figure to record: the lines alone, as before.
      if (pharmacy != null) await _restockOnly(pharmacy.plan);
      return await injectPantry(_lines(r));
    }
    final lines = <PurchaseLine>[...pantry, ...?pharmacy?.lines];
    final outcome = await _purchase(
      title: r.storeName,
      amount: r.total,
      category: category,
      sourceType: 'receipt',
      merchantName: r.storeName,
      lines: lines,
      separate: separate,
    );
    await afterReceiptPurchase(ref, lines: lines, pharmacy: pharmacy?.plan);
    // Deduct only: the screen words «recorded, pantry unchanged».
    if (!stock) return '';
    if (outcome == null) return ref.read(zadL10nProvider).camSumOffline;
    return intakeSummary(ref.read(zadL10nProvider), pantryResultOf(outcome));
  }

  List<IntakeLine> _lines(ScannedReceipt r) => <IntakeLine>[
    for (final (i, item) in r.items.indexed)
      if (!medicineLinesOf(r).contains(i))
        IntakeLine(
          name: item.name,
          quantity: wholeCount(item.quantity),
          unit: item.unit,
          category: item.category,
        ),
  ];

  /// Kotlin's `injectPharmacyReceipt`: the medicines restocked, and the
  /// whole receipt as one الرعاية الصحية expense — one purchase.
  Future<void> savePharmacyReceipt(
    ScannedReceipt r, {
    bool separate = false,
  }) async {
    final pharmacy = pharmacyLinesOf(ref, pharmacyProposalsFor(ref, r));
    final total = r.total > 0
        ? r.total
        : r.items.fold<double>(0, (s, i) => s + i.price);
    if (total <= 0) {
      // No figure to record: the medicines alone, as before.
      await _restockOnly(pharmacy.plan);
    } else {
      await _purchase(
        title: r.storeName.trim().isEmpty
            ? ref.read(zadL10nProvider).camPharmacyName
            : r.storeName,
        amount: total,
        category: 'الرعاية الصحية', // l10n: data
        sourceType: 'pharmacy',
        lines: pharmacy.lines,
        separate: separate,
      );
    }
    await afterReceiptPurchase(
      ref,
      lines: pharmacy.lines,
      pharmacy: pharmacy.plan,
    );
  }

  /// A priceless pharmacy receipt: no money, so no purchase — the restocks
  /// through the pharmacy's own queue.
  Future<void> _restockOnly(PharmacyIntakePlan plan) async {
    try {
      final pharmacy = ref.read(pharmacyRepositoryProvider);
      for (final (:medicine, :add) in plan.restocks) {
        await pharmacy.restock(medicine.id, add);
      }
      for (final m in plan.additions) {
        await pharmacy.restockNew(
          name: m.name,
          count: m.count,
          unit: m.unit,
          category: m.category,
        );
      }
    } on Object {
      // Nothing was paid for; the customer adds them from the pharmacy.
    }
  }

  /// A household receipt: one أدوات منزلية expense, and the lines into the
  /// pantry. Returns the pantry summary.
  Future<String> saveHouseholdReceipt(
    ScannedReceipt r, {
    bool separate = false,
    ReceiptSaveMode mode = ReceiptSaveMode.deductAndStock,
  }) => _pantryReceipt(
    r,
    category: 'أدوات منزلية', // l10n: data
    separate: separate,
    mode: mode,
  );

  /// Any other receipt: the expense in its category, and the lines into the
  /// pantry. Returns the pantry summary.
  Future<String> saveReceipt(
    ScannedReceipt r, {
    bool separate = false,
    ReceiptSaveMode mode = ReceiptSaveMode.deductAndStock,
  }) => _pantryReceipt(
    r,
    category: r.category.isEmpty ? null : r.category,
    separate: separate,
    mode: mode,
  );
}

/// The camera screen's writes.
final cameraActionsProvider = NotifierProvider<CameraActions, void>(
  CameraActions.new,
);
