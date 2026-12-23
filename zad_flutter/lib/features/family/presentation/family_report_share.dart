/// «تقرير العائلة»: builds the administrator's PDF from the family's chores
/// and trees and hands it to the share sheet.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/data/family_report_pdf.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/application/parent_digest_provider.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/member_score.dart';
import 'package:zad/shared/family/domain/parent_digest.dart';
import 'package:zad/shared/pdf/pdf_text.dart' show monthlyReportFontAsset;

// l10n: data-begin
/// The report's lines, one per member.
List<FamilyReportRow> familyReportRows(
  Family family,
  FamilyMemberScores scores, {
  required int thisYear,
  List<ParentDigest> digests = const <ParentDigest>[],
}) => <FamilyReportRow>[
  for (final m in family.members)
    FamilyReportRow(
      name: m.alias,
      role: switch (m.role) {
        FamilyRole.admin => 'مدير العائلة',
        FamilyRole.child => 'ابن/ابنة',
        FamilyRole.member => 'عضو',
      },
      score: scores.of(m.id),
      trees: scores.of(m.id).trees,
      detail: _detail(m, thisYear),
      weekly: _weekly(m, digests),
    ),
];

String? _detail(FamilyMember m, int thisYear) {
  final kind = switch (m.memberKind) {
    'parent' => 'أب أو أم',
    'spouse' => 'زوج أو زوجة',
    'child' => 'ابن أو بنت',
    'elder' => 'جد أو جدة',
    'relative' => 'قريب',
    'other' => 'آخر',
    _ => null,
  };
  final b = m.birthYear;
  final age = b != null && thisYear - b >= 0 && thisYear - b < 120
      ? '${thisYear - b} سنة'
      : null;
  final parts = <String>[?kind, ?age];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// The child's newest digest line (the list is newest first), no amounts.
String? _weekly(FamilyMember m, List<ParentDigest> digests) {
  for (final d in digests) {
    if (d.childUserId != m.userId) continue;
    final line = d.summaryText?.trim();
    final over = d.dailyLimitExceeded > 0
        ? 'تعدّى الحد اليومي ${d.dailyLimitExceeded} يوم'
        : null;
    final parts = <String>[if (line != null && line.isNotEmpty) line, ?over];
    return parts.isEmpty ? null : parts.join(' · ');
  }
  return null;
}

// l10n: data-end

/// Builds and shares the PDF. A failure is logged and swallowed: it is an
/// extra, not the family page.
Future<void> shareFamilyReport(WidgetRef ref, Family family) async {
  final messenger = ScaffoldMessenger.maybeOf(ref.context);
  final failed = ref.context.l10n.profileExportFailed;
  try {
    final now = DateTime.now();
    // The scores are the server's; the report never recomputes them.
    final scores = FamilyMemberScores.tryParse(
      await ref.read(familyLifeRemoteProvider).memberScores(family.id),
    );
    var digests = const <ParentDigest>[];
    try {
      digests = await ref.read(parentDigestRemoteProvider).fetchRecent();
    } on Object {
      // The weekly lines are an extra; the report stands without them.
    }
    final bytes = await buildFamilyReportPdf(
      familyReportRows(family, scores, digests: digests, thisYear: now.year),
      font: await rootBundle.load(monthlyReportFontAsset),
      issuedOn: now,
    );
    final name = familyReportFileName(now);
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/$name';
    await File(path).writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(path, mimeType: 'application/pdf', name: name)],
        subject: familyReportTitle,
      ),
    );
  } on Object catch (e) {
    debugPrint('family report PDF failed: $e');
    messenger?.showSnackBar(SnackBar(content: Text(failed)));
  }
}
