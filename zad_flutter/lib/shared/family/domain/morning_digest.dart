/// The morning digest the cron wrote for the signed-in member.
library;

import 'package:flutter/foundation.dart';

/// One row of `zad_family_digest_log` that carries its text.
@immutable
class MorningDigest {
  /// Creates a digest.
  const new({required this.date, required this.body});

  /// Reads a table row; `body` is not null (the read asks for rows with one).
  factory fromRow(Map<String, dynamic> row) => MorningDigest(
    date: row['digest_date'] as String,
    body: row['body'] as String,
  );

  /// The server's day (UTC), `yyyy-MM-dd`.
  final String date;

  /// The lines, already filtered by the server for this member.
  final String body;

  /// Days between [date] and the UTC day of [now]; null if [date] is not a
  /// date.
  int? ageInDays(DateTime now) {
    final day = DateTime.tryParse('${date}T00:00:00Z');
    if (day == null) return null;
    final utc = now.toUtc();
    return DateTime.utc(utc.year, utc.month, utc.day).difference(day).inDays;
  }
}
