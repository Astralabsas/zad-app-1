// A receipt scanner that never reads anything. The tour only opens the scan
// sheet and photographs it; nothing is tapped to scan, so a call here is a
// bug in the walk and says so.

import 'dart:typed_data';

import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';

/// The fake.
class FakeReceiptScanner implements ReceiptScanner {
  /// What was asked, in order.
  final List<String> calls = <String>[];

  @override
  Future<ScannedReceipt> scan({
    required String userId,
    required Uint8List image,
    String mimeType = 'image/jpeg',
  }) async {
    calls.add('scan:$userId');
    throw StateError('the tour does not scan receipts');
  }
}
