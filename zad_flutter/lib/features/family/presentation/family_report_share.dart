/// «تقرير العائلة»: builds the administrator's PDF from the family's chores
/// and trees and hands it to the share sheet.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zad/features/family/data/family_report_pdf.dart';
import 'package:zad/features/intelligence/data/monthly_report_pdf.dart'
    show monthlyReportFontAsset;
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/member_score.dart';

// l10n: data-begin
/// The report's lines, one per member.
List<FamilyReportRow> familyReportRows(Family family, FamilyLifeView life) =>
    <FamilyReportRow>[
      for (final m in family.members)
        FamilyReportRow(
          name: m.alias,
          role: switch (m.role) {
            FamilyRole.admin => 'مدير العائلة',
            FamilyRole.child => 'ابن/ابنة',
            FamilyRole.member => 'عضو',
          },
          score: MemberScore.of(m, chores: life.chores, trees: life.trees),
          trees: life.treesOf(m.userId).length,
        ),
    ];

// l10n: data-end

/// Builds and shares the PDF. A failure is logged and swallowed: it is an
/// extra, not the family page.
Future<void> shareFamilyReport(WidgetRef ref, Family family) async {
  try {
    final now = DateTime.now();
    final bytes = await buildFamilyReportPdf(
      familyReportRows(family, ref.read(familyLifeControllerProvider)),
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
  }
}
