/// What the budget looks like once a house-money errand is paid (mirrors
/// `supabase/functions/_shared/approvalHeadroom.ts`).
library;

/// The budget after the purchase.
class ApprovalHeadroom {
  /// Creates a headroom.
  const new({required this.after, required this.tight, this.daysLeft});

  /// Spendable left after paying, rounded to 2 places; negative when short.
  final double after;

  /// Whether the purchase overshoots the budget or today's allowance.
  final bool tight;

  /// Days the rest has to last, when known and positive.
  final int? daysLeft;
}

/// Null when there is nothing to say (no amount, or no known budget).
ApprovalHeadroom? approvalHeadroom({
  required num amount,
  required double? available,
  double? dailyLeft,
  int? daysLeft,
}) {
  if (!amount.isFinite || amount <= 0 || available == null) return null;
  final after = ((available - amount) * 100).round() / 100;
  return ApprovalHeadroom(
    after: after,
    tight: after < 0 || (dailyLeft != null && amount > dailyLeft),
    daysLeft: daysLeft != null && daysLeft > 0 ? daysLeft : null,
  );
}
