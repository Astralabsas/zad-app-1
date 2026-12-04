// E27b: the administrator's family report as a PDF. The rows come from the
// server's scores; a child's line says what they did, never what they hold.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/family/data/family_report_pdf.dart';
import 'package:zad/features/family/presentation/family_report_share.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/member_score.dart';
import 'package:zad/shared/family/domain/parent_digest.dart';
import 'package:zad/shared/pdf/pdf_text.dart' show monthlyReportFontAsset;

const Family _family = Family(
  id: 'f1',
  inviteCode: 'ZAD-1',
  members: <FamilyMember>[
    FamilyMember(id: 'm1', userId: 'me', role: FamilyRole.admin, alias: 'بابا'),
    FamilyMember(
      id: 'm2',
      userId: 'hamza',
      role: FamilyRole.child,
      alias: 'حمزة',
      balance: 777000,
      savingsGoal: 5000000,
      memberKind: 'child',
      birthYear: 2015,
    ),
  ],
);

const FamilyMemberScores _scores = FamilyMemberScores(<String, MemberScore>{
  'm1': MemberScore(
    percent: 54,
    goal: 0.5,
    tasbiha: 1,
    done: 1,
    total: 3,
    trees: 2,
  ),
  'm2': MemberScore(percent: 67, chores: 0.75, done: 3, total: 4),
});

const List<ParentDigest> _digests = <ParentDigest>[
  ParentDigest(
    childUserId: 'hamza',
    weekStart: '2026-11-30',
    totalSpent: 987654,
    txCount: 4,
    dailyLimitExceeded: 2,
    summaryText: 'أسبوع هادي ومنظم.',
  ),
];

void main() {
  test('rows carry the server score, who they are and the weekly line', () {
    final rows = familyReportRows(
      _family,
      _scores,
      thisYear: 2026,
      digests: _digests,
    );
    expect(rows, hasLength(2));
    expect(rows[0].score.percent, 54);
    expect(rows[0].trees, 2);
    expect(rows[0].detail, isNull);
    expect(rows[1].detail, 'ابن أو بنت · 11 سنة');
    expect(rows[1].weekly, 'أسبوع هادي ومنظم. · تعدّى الحد اليومي 2 يوم');
    // No amount of any kind reaches the report.
    final all = rows.map((r) => '${r.detail}${r.weekly}').join();
    expect(all, isNot(contains('987654')));
    expect(all, isNot(contains('777')));
  });

  test('a member the server did not score is still in the report', () {
    final rows = familyReportRows(
      _family,
      const FamilyMemberScores(<String, MemberScore>{}),
      thisYear: 2026,
    );
    expect(rows.map((r) => r.score.percent), <int?>[null, null]);
  });

  test('builds a valid PDF with the Cairo font', () async {
    final font = ByteData.sublistView(
      File(monthlyReportFontAsset).readAsBytesSync(),
    );
    final bytes = await buildFamilyReportPdf(
      familyReportRows(_family, _scores, thisYear: 2026, digests: _digests),
      font: font,
      issuedOn: DateTime(2026, 12, 2),
    );
    expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');
    expect(bytes.length, greaterThan(2000));
    expect(
      familyReportFileName(DateTime(2026, 12, 2)),
      'zad_family_20261202.pdf',
    );
  });
}
