import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/home/domain/approval_headroom.dart';

void main() {
  test('room left', () {
    final h = approvalHeadroom(amount: 40, available: 500, daysLeft: 10)!;
    expect(h.after, 460);
    expect(h.tight, isFalse);
    expect(h.daysLeft, 10);
  });
  test('short of the budget', () {
    final h = approvalHeadroom(amount: 40, available: 30)!;
    expect(h.after, -10);
    expect(h.tight, isTrue);
  });
  test('over the daily allowance', () {
    final h = approvalHeadroom(amount: 100, available: 500, dailyLeft: 50)!;
    expect(h.tight, isTrue);
  });
  test('nothing to show', () {
    expect(approvalHeadroom(amount: 0, available: 500), isNull);
    expect(approvalHeadroom(amount: 40, available: null), isNull);
  });
}
