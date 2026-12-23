/// The monthly report as an A4 PDF — Kotlin's `ZadReportPdfBuilder` grown
/// into a full strategic report: a red header with the cycle, an overview
/// strip (spend, income, budget usage, count), then
///   1. the household groups (house, children, pharmacy, family outings) as
///      coloured cards with their share and top items,
///   2. habit alerts (repeat purchases inside a week, costly transport,
///      small purchases that add up) next to the AI's observations,
///   3. savings: next month's projected saving, a month-on-month table with
///      a cap per category, practical steps and the AI's advice,
/// and the round «معتمد من عقل زاد» stamp after the last line. Every number
/// comes from [MonthlyAnalysis], computed from the transactions on the
/// phone; the model only writes the words.
///
/// Pure Dart (`package:pdf`) — the caller hands in the font bytes, so the
/// builder runs the same in a unit test as on the phone. `package:pdf` shapes
/// the Arabic and lays the lines right-to-left itself, and two defects in that
/// shaper are worked around here, not patched in the library:
///
/// - The font is `cairo_pdf.ttf`, a static Cairo built from the app's own
///   variable font by `tool/make_pdf_font.py`: it gives every isolated letter
///   form Cairo lacks a cmap entry (the library aliases «ي» to the wrong one,
///   so a lone «ي» drew nothing) and adds an empty U+200C glyph.
/// - Every word is bracketed with that U+200C ([pdfWords]). A right-to-left
///   line is mirrored word by word using each word's ink box instead of its
///   advance, so a side bearing on a word's end glyph (Cairo's «ر» reaches
///   left of its origin) shifted the word — the space after «تقرير» vanished.
///   An inkless, zero-width glyph at both ends makes ink box and advance agree.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/features/intelligence/domain/category_shown.dart';
import 'package:zad/features/intelligence/domain/monthly_analysis.dart';
import 'package:zad/features/intelligence/domain/monthly_report.dart';
import 'package:zad/shared/pdf/pdf_text.dart';

export 'package:zad/shared/pdf/pdf_text.dart';

const PdfColor _zadRed = PdfColor.fromInt(0xFFC62828);
const PdfColor _body = PdfColor.fromInt(0xFF1E1E1E);
const PdfColor _muted = PdfColor.fromInt(0xFF5A5A5A);
const PdfColor _hairline = PdfColor.fromInt(0xFFE3E3E0);
const PdfColor _surface = PdfColor.fromInt(0xFFF7F7F5);
const PdfColor _track = PdfColor.fromInt(0xFFE9E9E6);
const PdfColor _white = PdfColor.fromInt(0xFFFFFFFF);
const PdfColor _tableHead = PdfColor.fromInt(0xFF263238);
const PdfColor _good = PdfColor.fromInt(0xFF2E7D32);
const PdfColor _goodTint = PdfColor.fromInt(0xFFE8F5E9);
const PdfColor _warn = PdfColor.fromInt(0xFFE65100);
const PdfColor _warnTint = PdfColor.fromInt(0xFFFFF3E0);

/// Each household group's accent and card tint.
const Map<FamilyGroup, (PdfColor, PdfColor)> _groupColors =
    <FamilyGroup, (PdfColor, PdfColor)>{
      FamilyGroup.house: (
        PdfColor.fromInt(0xFF2E7D32),
        PdfColor.fromInt(0xFFEDF7EE),
      ),
      FamilyGroup.kids: (
        PdfColor.fromInt(0xFF1565C0),
        PdfColor.fromInt(0xFFE8F1FB),
      ),
      FamilyGroup.pharmacy: (
        PdfColor.fromInt(0xFFAD1457),
        PdfColor.fromInt(0xFFFCEAF1),
      ),
      FamilyGroup.activities: (
        PdfColor.fromInt(0xFF6A1B9A),
        PdfColor.fromInt(0xFFF4EAF8),
      ),
    };

/// Builds the PDF. [cycle] is the budget cycle's month label (`سبتمبر 2026`),
/// shown under the title when given. [analysis] adds the overview strip and
/// sections 1–3 (family breakdown, habit alerts, the comparison table and
/// caps); without it the PDF is the AI report alone. [currency] follows every
/// amount. [l] is the customer's language: its direction lays the page out.
Future<Uint8List> buildMonthlyReportPdf(
  MonthlyReport report, {
  required ByteData font,
  required DateTime issuedOn,
  String cycle = '',
  MonthlyAnalysis? analysis,
  String currency = '',
  ZadL10n? l,
}) {
  final s10n = l ?? zadL10nArabic;
  final base = pw.Font.ttf(font);
  final doc = pw.Document(
    title: s10n.irReportTitle,
    author: s10n.appTitle,
  );
  String money(double v) => formatReportMoney(v, currency);
  final a = analysis;
  final recs = report.recommendations;
  final lastRecs = recs.skip(math.max(0, recs.length - 3)).toList();

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 30),
      textDirection: pdfPageDirection(s10n),
      maxPages: 40,
      theme: pw.ThemeData.withFont(base: base).copyWith(
        paragraphStyle: const pw.TextStyle(
          fontSize: 11.5,
          color: _body,
          lineSpacing: 3,
        ),
        defaultTextStyle: const pw.TextStyle(fontSize: 11.5, color: _body),
      ),
      header: (context) =>
          context.pageNumber != 1
          ? pw.SizedBox()
          : _header(issuedOn, cycle, s10n),
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 8),
        padding: const pw.EdgeInsets.only(top: 4),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: _hairline)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            _text(s10n.irReportTitle, size: 8.5, color: _muted),
            _text(
              s10n.irPageOf(context.pageNumber, '${context.pagesCount}'),
              size: 8.5,
              color: _muted,
            ),
          ],
        ),
      ),
      build: (context) => <pw.Widget>[
        if (a != null) ..._overview(a, report.health, money, s10n),
        if (a == null && report.health.isNotEmpty) _chip(report.health, s10n),
        if (report.summary.isNotEmpty) ...<pw.Widget>[
          _subheading(s10n.irSummaryHeading),
          pw.Directionality(
            textDirection:
                pdfDirectionOf(report.summary) ?? pw.TextDirection.ltr,
            child: pw.Paragraph(
              text: pdfWords(pdfSafeText(report.summary)),
            ),
          ),
        ],
        if (a != null) ..._familySection(a, money, s10n),
        if (a != null) ..._habitsSection(a, money, s10n),
        if (report.insights.isNotEmpty) ...<pw.Widget>[
          _subheading(s10n.irNotesHeading),
          for (final i in report.insights) _bullet('•', i, _zadRed),
        ],
        if (a != null) ..._savingsSection(a, money, s10n),
        if (recs.isNotEmpty) _subheading(s10n.irAdviceHeading),
        for (final r in recs.take(recs.length - lastRecs.length))
          _bullet('-', r, _good),
        // The last few pieces of advice share a row with the stamp, so the
        // stamp never lands alone on a page. Only a few: a Row cannot break
        // across pages, and a long list in it would never fit one.
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  for (final r in lastRecs) _bullet('-', r, _good),
                ],
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 12),
              child: zadPdfStamp(s10n),
            ),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}

/// `1,250 ج.م` — Latin digits with grouping, cents only when there are any.
String formatReportMoney(double v, String currency) =>
    '${formatMoney(v, currency)} $currency'.trim();

/// `37%`, `%37` in Turkish.
String formatReportPercent(double v, [ZadL10n? l]) =>
    (l ?? zadL10nArabic).irPercent('${(v * 100).round()}');

/// The way the page reads in [l].
pw.TextDirection pdfPageDirection(ZadL10n l) => l.localeName.startsWith('ar')
    ? pw.TextDirection.rtl
    : pw.TextDirection.ltr;

final RegExp _arabicLetter = RegExp('[\u0600-\u06FF]'); // l10n: data

/// Right to left for a string with Arabic in it — a stored name or the model's
/// words on a left-to-right page are only shaped that way — else the page's.
pw.TextDirection? pdfDirectionOf(String s) =>
    _arabicLetter.hasMatch(s) ? pw.TextDirection.rtl : null;

// ── Building blocks ─────────────────────────────────────────────────────────

pw.Widget _text(
  String s, {
  double size = 11.5,
  PdfColor color = _body,
  pw.TextAlign? align,
}) => pw.Text(
  pdfWords(pdfSafeText(s)),
  textAlign: align,
  textDirection: pdfDirectionOf(s),
  style: pw.TextStyle(fontSize: size, color: color),
);

pw.Widget _header(DateTime issuedOn, String cycle, ZadL10n l) => pw.Container(
  margin: const pw.EdgeInsets.only(bottom: 14),
  padding: const pw.EdgeInsets.only(bottom: 8),
  decoration: const pw.BoxDecoration(
    border: pw.Border(bottom: pw.BorderSide(color: _zadRed, width: 2)),
  ),
  child: pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.end,
    children: <pw.Widget>[
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            _text(l.irReportTitle, size: 26, color: _zadRed),
            _text(
              monthlyReportIssuedLine(issuedOn, l),
              size: 10,
              color: _muted,
            ),
          ],
        ),
      ),
      if (cycle.isNotEmpty)
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: pw.BoxDecoration(
            color: _zadRed,
            borderRadius: pw.BorderRadius.circular(12),
          ),
          child: _text(cycle, size: 11, color: _white),
        ),
    ],
  ),
);

/// A numbered section title: red badge, title, hairline.
pw.Widget _sectionTitle(int n, String title) => pw.Container(
  margin: const pw.EdgeInsets.only(top: 20, bottom: 10),
  padding: const pw.EdgeInsets.only(bottom: 6),
  decoration: const pw.BoxDecoration(
    border: pw.Border(bottom: pw.BorderSide(color: _hairline)),
  ),
  child: pw.Row(
    children: <pw.Widget>[
      pw.Container(
        width: 22,
        height: 22,
        alignment: pw.Alignment.center,
        decoration: const pw.BoxDecoration(
          color: _zadRed,
          shape: pw.BoxShape.circle,
        ),
        child: _text('$n', size: 11, color: _white),
      ),
      pw.SizedBox(width: 8),
      pw.Expanded(child: _text(title, size: 15)),
    ],
  ),
);

pw.Widget _subheading(String text) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
  child: _text(text, size: 13, color: _zadRed),
);

pw.Widget _chip(String text, ZadL10n l) => pw.Align(
  // The side the line starts on.
  alignment: pdfPageDirection(l) == pw.TextDirection.rtl
      ? pw.Alignment.centerRight
      : pw.Alignment.centerLeft,
  child: pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _zadRed),
      borderRadius: pw.BorderRadius.circular(8),
    ),
    child: _text(text, size: 11, color: _zadRed),
  ),
);

pw.Widget _bullet(String mark, String text, PdfColor color) => pw.Padding(
  padding: const pw.EdgeInsets.only(bottom: 4),
  child: pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: <pw.Widget>[
      pw.Text(mark, style: pw.TextStyle(color: color)),
      pw.SizedBox(width: 6),
      pw.Expanded(child: _text(text)),
    ],
  ),
);

/// A horizontal consumption bar, filled from the right. [value] is clamped
/// to 0..1; over 1 it is drawn full, in [over] when given.
pw.Widget _bar(
  double value,
  PdfColor color, {
  PdfColor? over,
  double height = 6,
}) => pw.Container(
  height: height,
  decoration: pw.BoxDecoration(
    color: _track,
    borderRadius: pw.BorderRadius.circular(height / 2),
  ),
  // A Row, not a fractional box (package:pdf has none): in this RTL page
  // the first child sits on the right, so the bar fills from the right.
  child: pw.Row(
    children: <pw.Widget>[
      if (_fill(value) > 0)
        pw.Expanded(
          flex: _fill(value),
          child: pw.Container(
            height: height,
            decoration: pw.BoxDecoration(
              color: value > 1 && over != null ? over : color,
              borderRadius: pw.BorderRadius.circular(height / 2),
            ),
          ),
        ),
      if (_fill(value) < 1000)
        pw.Expanded(flex: 1000 - _fill(value), child: pw.SizedBox()),
    ],
  ),
);

/// [v] clamped to 0..1, in thousandths.
int _fill(double v) => v.isNaN ? 0 : (v.clamp(0, 1) * 1000).round();

/// [_card] stretched to the page's width — a card in the page's column
/// otherwise shrinks to its text.
pw.Widget _fullWidth({
  required pw.Widget child,
  PdfColor background = _surface,
  PdfColor? accent,
}) => pw.Row(
  children: <pw.Widget>[
    pw.Expanded(
      child: _card(background: background, accent: accent, child: child),
    ),
  ],
);

pw.Widget _card({
  required pw.Widget child,
  PdfColor background = _surface,
  PdfColor? accent,
  pw.EdgeInsets padding = const pw.EdgeInsets.all(10),
}) => pw.Container(
  padding: padding,
  decoration: pw.BoxDecoration(
    color: background,
    borderRadius: pw.BorderRadius.circular(10),
    border: pw.Border.all(color: accent ?? _hairline, width: 0.8),
  ),
  child: child,
);

/// Lays [cards] out two per row.
List<pw.Widget> _grid(List<pw.Widget> cards) => <pw.Widget>[
  for (var i = 0; i < cards.length; i += 2)
    pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Expanded(child: cards[i]),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: i + 1 < cards.length ? cards[i + 1] : pw.SizedBox(),
          ),
        ],
      ),
    ),
];

// ── Overview ────────────────────────────────────────────────────────────────

List<pw.Widget> _overview(
  MonthlyAnalysis a,
  String health,
  String Function(double) money,
  ZadL10n l,
) {
  pw.Widget kpi(String label, String value, {pw.Widget? extra, PdfColor? c}) =>
      pw.Expanded(
        child: _card(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              _text(label, size: 9, color: _muted),
              pw.SizedBox(height: 2),
              _text(value, size: 15, color: c ?? _body),
              if (extra != null) ...<pw.Widget>[pw.SizedBox(height: 5), extra],
            ],
          ),
        ),
      );
  final usage = a.usage;
  final usageColor = usage == null
      ? _muted
      : usage > 1
      ? _zadRed
      : usage > 0.85
      ? _warn
      : _good;
  final net = a.income - a.spent;
  return <pw.Widget>[
    pw.Row(
      children: <pw.Widget>[
        pw.Expanded(child: _text(l.irOverviewHeading, size: 13)),
        if (health.isNotEmpty) _chip(health, l),
      ],
    ),
    pw.SizedBox(height: 8),
    pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        kpi(l.irKpiSpent, money(a.spent)),
        pw.SizedBox(width: 8),
        kpi(
          l.irKpiIncome,
          money(a.income),
          extra: a.income <= 0
              ? null
              : _text(
                  net >= 0 ? l.irLeft(money(net)) : l.irDeficit(money(-net)),
                  size: 9,
                  color: net >= 0 ? _good : _zadRed,
                ),
        ),
        pw.SizedBox(width: 8),
        kpi(
          l.irKpiUsage,
          usage == null ? l.irNoBudget : formatReportPercent(usage, l),
          c: usageColor,
          extra: usage == null ? null : _bar(usage, usageColor, over: _zadRed),
        ),
        pw.SizedBox(width: 8),
        kpi(l.irKpiCount, '${a.count}'),
      ],
    ),
  ];
}

// ── 1. Family ───────────────────────────────────────────────────────────────

List<pw.Widget> _familySection(
  MonthlyAnalysis a,
  String Function(double) money,
  ZadL10n l,
) {
  pw.Widget card(GroupSpend g) {
    final (accent, tint) = _groupColors[g.group]!;
    return _card(
      background: tint,
      accent: accent,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Row(
            children: <pw.Widget>[
              pw.Container(
                width: 8,
                height: 8,
                decoration: pw.BoxDecoration(
                  color: accent,
                  shape: pw.BoxShape.circle,
                ),
              ),
              pw.SizedBox(width: 6),
              pw.Expanded(
                child: _text(g.group.label(l), size: 11, color: accent),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          _text(money(g.total), size: 17),
          _text(
            l.irShareOfSpend(formatReportPercent(g.share, l), g.count),
            size: 9,
            color: _muted,
          ),
          pw.SizedBox(height: 6),
          _bar(g.share, accent),
          if (g.topItems.isEmpty) ...<pw.Widget>[
            pw.SizedBox(height: 6),
            _text(l.irGroupEmpty, size: 9, color: _muted),
          ] else ...<pw.Widget>[
            pw.SizedBox(height: 6),
            for (final (title, amount) in g.topItems)
              pw.Row(
                children: <pw.Widget>[
                  pw.Expanded(child: _text(title, size: 9.5)),
                  _text(money(amount), size: 9.5, color: _muted),
                ],
              ),
          ],
        ],
      ),
    );
  }

  return <pw.Widget>[
    _sectionTitle(1, l.irFamilyHeading),
    ..._grid(<pw.Widget>[for (final g in a.family) card(g)]),
    if (a.otherSpend > 0)
      _text(
        l.irOtherSpend(
          money(a.otherSpend),
          formatReportPercent(a.spent <= 0 ? 0 : a.otherSpend / a.spent, l),
        ),
        size: 9.5,
        color: _muted,
      ),
  ];
}

// ── 2. Habits ───────────────────────────────────────────────────────────────

List<pw.Widget> _habitsSection(
  MonthlyAnalysis a,
  String Function(double) money,
  ZadL10n l,
) {
  pw.Widget alert(String title, List<String> lines, {bool ok = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 8),
        child: _fullWidth(
          background: ok ? _goodTint : _warnTint,
          accent: ok ? _good : _warn,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              _text(title, size: 12, color: ok ? _good : _warn),
              pw.SizedBox(height: 3),
              for (final line in lines) _text(line, size: 10),
            ],
          ),
        ),
      );

  final t = a.transport;
  final s = a.small;
  final transportLine = t == null
      ? ''
      : l.irTransportLine(
          money(t.total),
          t.trips,
          formatReportPercent(t.share, l),
          money(t.median),
        );
  final smallLine = s == null
      ? ''
      : l.irSmallLine(
          s.count,
          money(s.threshold),
          money(s.total),
          formatReportPercent(s.share, l),
        );
  return <pw.Widget>[
    _sectionTitle(2, l.irHabitsHeading),
    if (a.duplicates.isNotEmpty)
      alert(l.irDuplicatesTitle, <String>[
        for (final d in a.duplicates)
          l.irDuplicateLine(d.title, timesLabel(d.count, l), money(d.total)),
      ]),
    if (t != null && t.isCostly)
      alert(l.irTransportTitle, <String>[
        transportLine,
        for (final (title, amount) in t.costlyTrips)
          l.irTripLine(title, money(amount)),
      ]),
    if (s != null) alert(l.irSmallTitle, <String>[smallLine]),
    if (!a.hasHabitAlerts)
      alert(l.irNoAlerts, <String>[l.irAllClear], ok: true),
    if (t != null && !t.isCostly)
      _text(
        l.irTransportOk(
          money(t.total),
          t.trips,
          formatReportPercent(t.share, l),
        ),
        size: 9.5,
        color: _muted,
      ),
  ];
}

// ── 3. Savings ──────────────────────────────────────────────────────────────

List<pw.Widget> _savingsSection(
  MonthlyAnalysis a,
  String Function(double) money,
  ZadL10n l,
) {
  const flex = <int>[30, 17, 17, 12, 17, 14];
  pw.Widget row(
    List<pw.Widget> cells, {
    PdfColor? background,
    bool divider = true,
  }) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: pw.BoxDecoration(
      color: background,
      border: divider
          ? const pw.Border(bottom: pw.BorderSide(color: _hairline, width: 0.6))
          : null,
    ),
    child: pw.Row(
      children: <pw.Widget>[
        for (var i = 0; i < cells.length; i++)
          pw.Expanded(flex: flex[i], child: cells[i]),
      ],
    ),
  );
  pw.Widget head(String s) => _text(s, size: 9, color: _white);

  final steps = savingSteps(a, money, l);
  return <pw.Widget>[
    _sectionTitle(3, l.irSavingsHeading),
    _fullWidth(
      background: _goodTint,
      accent: _good,
      child: pw.Row(
        children: <pw.Widget>[
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: <pw.Widget>[
                _text(l.irProjected, size: 10, color: _good),
                _text(money(a.savings), size: 20, color: _good),
              ],
            ),
          ),
          pw.SizedBox(
            width: 190,
            child: _text(l.irProjectedNote, size: 9, color: _muted),
          ),
        ],
      ),
    ),
    _subheading(l.irTableHeading),
    if (a.lines.isEmpty)
      _text(l.irNoLines, size: 10, color: _muted)
    else ...<pw.Widget>[
      pw.Container(
        decoration: const pw.BoxDecoration(
          color: _tableHead,
          borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(8)),
        ),
        child: row(<pw.Widget>[
          head(l.irColItem),
          head(l.irColThis),
          head(l.irColLast),
          head(l.irColChange),
          head(l.irColCap),
          head(l.irColSaving),
        ], divider: false),
      ),
      for (var i = 0; i < a.lines.length; i++)
        () {
          final line = a.lines[i];
          final change = line.change;
          return row(<pw.Widget>[
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: <pw.Widget>[
                _text(categoryShown(line.category, l), size: 10),
                if (line.essential)
                  _text(l.irEssential, size: 8, color: _good),
                pw.SizedBox(height: 3),
                _bar(
                  a.spent <= 0 ? 0 : line.current / a.spent,
                  _zadRed,
                  height: 3,
                ),
              ],
            ),
            _text(money(line.current), size: 10),
            _text(
              line.previous > 0 ? money(line.previous) : '—',
              size: 10,
              color: _muted,
            ),
            _text(
              change == null
                  ? l.irNew
                  : change.abs() < 0.005
                  ? l.irStable
                  : '${change >= 0 ? '+' : '-'}'
                        '${formatReportPercent(change.abs(), l)}',
              size: 10,
              color: change == null
                  ? _muted
                  : change > 0.05
                  ? _zadRed
                  : change < -0.05
                  ? _good
                  : _muted,
            ),
            _text(money(line.cap), size: 10, color: _good),
            _text(line.saving > 0 ? money(line.saving) : '—', size: 10),
          ], background: i.isOdd ? _surface : null);
        }(),
    ],
    if (steps.isNotEmpty) ...<pw.Widget>[
      _subheading(l.irStepsHeading),
      for (final s in steps) _bullet('-', s, _good),
    ],
  ];
}

/// Kotlin's stamp: two red rings, «زاد» over «معتمد من عقل زاد», tilted.
/// The round «معتمد من عقل زاد» stamp every Zad report carries.
pw.Widget zadPdfStamp([ZadL10n? l]) {
  final s10n = l ?? zadL10nArabic;
  const size = 104.0;
  const ring = PdfColor(0.776, 0.157, 0.157, 0.8);
  return pw.Transform.rotate(
    angle: 14 * math.pi / 180,
    child: pw.SizedBox.square(
      dimension: size,
      child: pw.Stack(
        alignment: pw.Alignment.center,
        children: <pw.Widget>[
          pw.Container(
            decoration: pw.BoxDecoration(
              shape: pw.BoxShape.circle,
              border: pw.Border.all(color: ring, width: 3),
            ),
          ),
          pw.Container(
            margin: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              shape: pw.BoxShape.circle,
              border: pw.Border.all(color: ring, width: 3),
            ),
          ),
          pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: <pw.Widget>[
              pw.Text(
                pdfWords(s10n.appTitle),
                textDirection: pdfDirectionOf(s10n.appTitle),
                style: const pw.TextStyle(fontSize: 20, color: ring),
              ),
              pw.Text(
                pdfWords(s10n.irStampCaption),
                textDirection: pdfDirectionOf(s10n.irStampCaption),
                style: const pw.TextStyle(fontSize: 8, color: ring),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
