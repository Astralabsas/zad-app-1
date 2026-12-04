/// The administrator's family report as an A4 PDF: one row per member with the
/// 0–100% score, chores done of assigned and trees. Money is not in it — the
/// report is about effort, and a child is never set against another by what
/// they hold. Pure Dart, the caller hands in the font bytes (see
/// `monthly_report_pdf.dart` for why the font and the word bracketing).
library;

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:zad/shared/family/domain/member_score.dart';
import 'package:zad/shared/pdf/pdf_text.dart' show pdfSafeText, pdfWords;

/// One line of the report.
class FamilyReportRow {
  /// Creates a row.
  const new({
    required this.name,
    required this.role,
    required this.score,
    required this.trees,
    this.detail,
    this.weekly,
  });

  /// The member's name.
  final String name;

  /// «مدير العائلة» / «عضو» / «ابن/ابنة».
  final String role;

  /// Their score.
  final MemberScore score;

  /// Trees they hold.
  final int trees;

  /// «ابن أو بنت · ١٠ سنة» — what the family said about them; null when
  /// nothing was said.
  final String? detail;

  /// The newest weekly line the parent digest wrote about a child (no
  /// amounts); null for an adult or a week with no digest.
  final String? weekly;
}

// l10n: data-begin
/// The title, also the share subject.
const String familyReportTitle = 'تقرير العائلة';

/// The file name for a report issued on [d].
String familyReportFileName(DateTime d) =>
    'zad_family_${d.year}${d.month.toString().padLeft(2, '0')}'
    '${d.day.toString().padLeft(2, '0')}.pdf';

// l10n: data-end

const PdfColor _green = PdfColor.fromInt(0xFF2E7D32);
const PdfColor _ink = PdfColor.fromInt(0xFF1E1E1E);
const PdfColor _muted = PdfColor.fromInt(0xFF5A5A5A);
const PdfColor _hairline = PdfColor.fromInt(0xFFE3E3E0);
const PdfColor _track = PdfColor.fromInt(0xFFE9E9E6);

pw.Widget _t(String s, {double size = 11.5, PdfColor color = _ink}) => pw.Text(
  pdfWords(pdfSafeText(s)),
  textDirection: pw.TextDirection.rtl,
  style: pw.TextStyle(fontSize: size, color: color),
);

/// Builds the report for [issuedOn].
Future<Uint8List> buildFamilyReportPdf(
  List<FamilyReportRow> rows, {
  required ByteData font,
  required DateTime issuedOn,
}) {
  final doc = pw.Document(
    title: familyReportTitle,
    author: 'زاد', // l10n: data
  ); // l10n: data
  final date =
      '${issuedOn.year}-${issuedOn.month.toString().padLeft(2, '0')}-'
      '${issuedOn.day.toString().padLeft(2, '0')}';
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      textDirection: pw.TextDirection.rtl,
      theme: pw.ThemeData.withFont(base: pw.Font.ttf(font)),
      build: (_) => <pw.Widget>[
        _t(familyReportTitle, size: 22, color: _green),
        pw.SizedBox(height: 4),
        _t(date, size: 10, color: _muted),
        pw.SizedBox(height: 18),
        for (final r in rows) _row(r),
        pw.SizedBox(height: 14),
        _t(
          // l10n: data-begin
          'النسبة = ما أُنجز من المهام والالتزامات، مع هدف الادخار للكبار '
          'وأشجار التسبيح. لا تقارن بين الأطفال بالمال.',
          // l10n: data-end
          size: 9,
          color: _muted,
        ),
      ],
    ),
  );
  return doc.save();
}

/// « · هدف الادخار ٥٠٪»: a part of the score, only when it exists.
String _part(String label, double? v) =>
    v == null ? '' : ' · $label ${(v.clamp(0, 1) * 100).round()}%';

pw.Widget _row(FamilyReportRow r) {
  final p = r.score.percent;
  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 8),
    padding: const pw.EdgeInsets.all(10),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _hairline),
      borderRadius: pw.BorderRadius.circular(8),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            _t('${r.name} · ${r.role}', size: 13),
            _t(p == null ? '—' : '$p%', size: 15, color: _green),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Stack(
          children: <pw.Widget>[
            pw.Container(height: 6, color: _track),
            pw.Container(height: 6, width: 480 * (p ?? 0) / 100, color: _green),
          ],
        ),
        if (r.detail != null) ...<pw.Widget>[
          pw.SizedBox(height: 4),
          _t(r.detail!, size: 10, color: _muted),
        ],
        pw.SizedBox(height: 6),
        _t(
          // l10n: data-begin
          'المهام ${r.score.done} من ${r.score.total} · الأشجار ${r.trees}'
          '${_part('هدف الادخار', r.score.goal)}'
          '${_part('التسبيح', r.score.tasbiha)}',
          // l10n: data-end
          size: 10,
          color: _muted,
        ),
        if (r.weekly != null) ...<pw.Widget>[
          pw.SizedBox(height: 4),
          // l10n: data-begin
          _t('الأسبوع: ${r.weekly}', size: 10),
          // l10n: data-end
        ],
      ],
    ),
  );
}
