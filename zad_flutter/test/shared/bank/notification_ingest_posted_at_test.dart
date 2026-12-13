import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/bank/data/notification_ingest.dart';
import 'package:zad/shared/bank/domain/bank_notification.dart';

Map<String, dynamic> _build({DateTime? postedAt}) =>
    buildNotificationIngestPayload(
      userId: 'u',
      packageName: 'com.bank',
      title: 't',
      text: 'x',
      verdict: const BankNotificationVerdict(
        classification: BankNotificationClass.completedTransaction,
      ),
      postedAt: postedAt,
    );

void main() {
  test('posted_at is sent as UTC epoch milliseconds when known', () {
    final at = DateTime.utc(2026, 12, 13, 10);
    expect(_build(postedAt: at)['posted_at'], at.millisecondsSinceEpoch);
  });

  test('posted_at is absent when the time is unknown', () {
    expect(_build().containsKey('posted_at'), isFalse);
  });
}
