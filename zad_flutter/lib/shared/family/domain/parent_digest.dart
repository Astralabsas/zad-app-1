/// A weekly report about one child, as the parent-digest cron wrote it.
library;

import 'package:flutter/foundation.dart';

/// One row of `zad_parent_digests`: a child's week, in numbers and one line.
///
/// Nullability follows the table (`20260823230000_parent_neural_digests`):
/// `child_alias`, `top_category`, `delta_vs_prev_pct` and `summary_text` may
/// be null; the rest are `NOT NULL` with defaults.
@immutable
class ParentDigest {
  /// Creates a digest.
  const new({
    required this.childUserId,
    required this.weekStart,
    required this.totalSpent,
    required this.txCount,
    required this.dailyLimitExceeded,
    this.childAlias,
    this.topCategory,
    this.deltaVsPrevPct,
    this.summaryText,
  });

  /// Reads a table row.
  factory fromRow(Map<String, dynamic> row) => ParentDigest(
    childUserId: row['child_user_id'] as String,
    childAlias: row['child_alias'] as String?,
    weekStart: row['week_start'] as String,
    totalSpent: (row['total_spent'] as num?)?.toDouble() ?? 0,
    txCount: (row['tx_count'] as num?)?.toInt() ?? 0,
    topCategory: row['top_category'] as String?,
    deltaVsPrevPct: (row['delta_vs_prev_pct'] as num?)?.toDouble(),
    dailyLimitExceeded: (row['daily_limit_exceeded'] as num?)?.toInt() ?? 0,
    summaryText: row['summary_text'] as String?,
  );

  /// The child's account id.
  final String childUserId;

  /// The name the cron saw, or null.
  final String? childAlias;

  /// The first day of the week, `yyyy-MM-dd`.
  final String weekStart;

  /// Spent that week.
  final double totalSpent;

  /// How many spendings.
  final int txCount;

  /// The category spent most on, or null.
  final String? topCategory;

  /// Change against the week before, in percent; null when there was no
  /// week before to compare with.
  final double? deltaVsPrevPct;

  /// Days that went over the daily limit.
  final int dailyLimitExceeded;

  /// The one line the AI wrote, or null.
  final String? summaryText;
}
