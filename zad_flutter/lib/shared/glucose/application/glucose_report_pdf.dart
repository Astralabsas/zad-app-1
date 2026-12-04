/// بند ٥٠: the last month as an A4 PDF for the doctor — readings, what is
/// logged of the doses, and the observations. Built on the phone from the
/// patient's own copy; no model and no server. Only the patient shares it.
///
/// Pure Dart (`package:pdf`): the caller hands in the font bytes. See
/// `monthly_report_pdf.dart` for why this font and the word bracketing.
library;

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/glucose/application/glucose_notes.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';
import 'package:zad/shared/glucose/domain/glucose_patterns.dart';
import 'package:zad/shared/pdf/pdf_text.dart';

const PdfColor _muted = PdfColor.fromInt(0xFF5A5A5A);
const PdfColor _hairline = PdfColor.fromInt(0xFFE3E3E0);

String _two(int v) => v.toString().padLeft(2, '0');
String _day(DateTime d) => '${d.day}/${d.month}/${d.year}';
String _when(DateTime d) {
  final t = d.toLocal();
  return '${t.day}/${t.month}  ${_two(t.hour)}:${_two(t.minute)}';
}

/// `zad-glucose-2026-12-04.pdf`.
String glucoseReportFileName(DateTime now) => 'zad-glucose-${dayOnly(now)}.pdf';

/// Builds it. [context] and [kind] name a reading's context and an insulin's
/// kind in the app's language.
Future<Uint8List> buildGlucoseReportPdf(
  GlucoseData data, {
  required ByteData font,
  required DateTime now,
  required ZadL10n l,
  required bool rtl,
  required String Function(String) context,
  required String Function(InsulinKind) kind,
}) {
  final readings = monthReadings(data, now);
  final doses = monthDoses(data, now);
  final settings = data.settings;
  final unit = settings.unit;

  pw.Widget text(String s, {double size = 11, PdfColor? color}) => pw.Text(
    pdfWords(pdfSafeText(s)),
    style: pw.TextStyle(fontSize: size, color: color),
  );
  pw.Widget heading(String s) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
    child: text(s, size: 14),
  );
  pw.Widget row(List<String> cells) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _hairline, width: 0.6)),
    ),
    child: pw.Row(
      children: <pw.Widget>[
        for (final c in cells) pw.Expanded(child: text(c, size: 10)),
      ],
    ),
  );
  String limit(double? v) => v == null || unit == null
      ? l.glNotSet
      : '${formatHealthNumber(v)} ${unit.label}';

  final doc = pw.Document(title: l.glReportTitle)
    ..addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        maxPages: 40,
        theme: pw.ThemeData.withFont(base: pw.Font.ttf(font)),
        build: (_) => <pw.Widget>[
          text(l.glReportTitle, size: 22),
          text(
            l.glReportPeriod(
              _day(now.subtract(const Duration(days: kPatternDays))),
              _day(now),
            ),
            color: _muted,
          ),
          text(l.glNotMedical, size: 9, color: _muted),
          text('${l.glLowLimit}: ${limit(settings.low)}', size: 10),
          text('${l.glHighLimit}: ${limit(settings.high)}', size: 10),
          heading(l.glPatterns),
          for (final line in patternLines(data, now, l)) text(line),
          heading(l.glRegularityTitle),
          if (data.regimens.isEmpty) text(l.glNoDoses),
          for (final line in regularityLines(data, now, l)) text(line),
          heading(l.glReadings),
          if (readings.isEmpty) text(l.glNoReadings),
          for (final r in readings)
            row(<String>[
              _when(r.at),
              formatHealthNumber(r.value),
              r.unit.label,
              context(r.context),
            ]),
          heading(l.glDoses),
          if (doses.isEmpty) text(l.glNoDoses),
          for (final d in doses)
            row(<String>[
              _when(d.at),
              l.glUnitsCount(formatHealthNumber(d.units)),
              kind(d.kind),
            ]),
        ],
      ),
    );
  return doc.save();
}
