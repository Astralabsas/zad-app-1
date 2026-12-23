/// «تقرير عن مدة» as a PDF (item 54): the figures the screen shows, as bars,
/// with the Zad stamp. The caller hands in the localized lines.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/data/monthly_report_pdf.dart';

const PdfColor _accent = PdfColor.fromInt(0xFFC62828);
const PdfColor _track = PdfColor.fromInt(0xFFE9E9E6);

/// A labelled bar: its text and how full it is, 0..1.
typedef ReportBar = (String label, double fill);

/// Builds the PDF: [title], the [lines] under it, then one bar list per
/// entry of [sections].
Future<Uint8List> buildPeriodReportPdf({
  required ByteData font,
  required String title,
  required List<String> lines,
  required List<(String, List<ReportBar>)> sections,
  ZadL10n? l,
}) {
  final s10n = l ?? zadL10nArabic;
  final doc = pw.Document(title: title, author: s10n.appTitle);
  pw.Widget text(String s, {double size = 12, PdfColor? color}) => pw.Text(
    pdfWords(pdfSafeText(s)),
    textDirection: pdfDirectionOf(s),
    style: pw.TextStyle(fontSize: size, color: color),
  );
  pw.Widget bar(ReportBar b) {
    final fill = (math.max(0, math.min(1, b.$2)) * 1000).round();
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          text(b.$1, size: 10),
          pw.SizedBox(height: 2),
          pw.Container(
            height: 6,
            color: _track,
            child: pw.Row(
              children: <pw.Widget>[
                if (fill > 0)
                  pw.Expanded(
                    flex: fill,
                    child: pw.Container(height: 6, color: _accent),
                  ),
                if (fill < 1000)
                  pw.Expanded(flex: 1000 - fill, child: pw.SizedBox()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  doc.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        textDirection: pdfPageDirection(s10n),
        theme: pw.ThemeData.withFont(
          base: pw.Font.ttf(font),
          bold: pw.Font.ttf(font),
        ),
      ),
      // Ninety days of bars run over a page.
      maxPages: 10,
      build: (context) => <pw.Widget>[
        text(title, size: 22, color: _accent),
        pw.SizedBox(height: 6),
        for (final line in lines) text(line),
        for (final (heading, bars) in sections) ...<pw.Widget>[
          pw.SizedBox(height: 14),
          text(heading, size: 14, color: _accent),
          pw.SizedBox(height: 6),
          for (final b in bars) bar(b),
        ],
        pw.SizedBox(height: 18),
        zadPdfStamp(s10n),
      ],
    ),
  );
  return doc.save();
}
