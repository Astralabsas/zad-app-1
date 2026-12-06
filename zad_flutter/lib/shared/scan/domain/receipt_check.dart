/// Whether a receipt's lines add up to what it says was paid.
library;

import 'package:zad/core/money/money.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';

/// The lines' sum when it does not match the total, else null.
///
/// A line's price may have been read as the line's total or as the price of
/// one: either adding up counts as a match. Rounding on the paper is let
/// through (up to 1% and never more than half a unit of currency). Nothing to
/// compare (no lines, no total, not a purchase) is also null.
double? receiptLinesMismatch(ScannedReceipt r) {
  if (r.items.isEmpty || r.total <= 0 || !r.type.isPurchase) return null;
  final asLines = r.items.fold<double>(0, (s, i) => s + i.price);
  final asUnits = r.items.fold<double>(0, (s, i) => s + i.price * i.quantity);
  final slack = (r.total * 0.01).clamp(0.05, 0.5);
  bool matches(double sum) => (sum - r.total).abs() <= slack;
  if (matches(asLines) || matches(asUnits)) return null;
  return asLines.asMoney;
}
