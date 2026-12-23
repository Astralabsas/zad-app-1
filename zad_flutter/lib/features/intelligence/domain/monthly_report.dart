/// The AI monthly report `zad-core-intelligence`'s `monthly_expense_report`
/// returns, and its plain-text form. The headings the card, the shared text
/// and the PDF share are the `ir…Heading` strings in the ARB files.
library;

import 'package:zad/core/l10n/l10n.dart';

/// The line under the title: `صادر بتاريخ d/m/yyyy — …`, Kotlin's wording.
String monthlyReportIssuedLine(DateTime issuedOn, [ZadL10n? l]) =>
    (l ?? zadL10nArabic).irIssuedLine(
      '${issuedOn.day}/${issuedOn.month}/${issuedOn.year}',
    );

/// `zad_report_yyyyMMdd.pdf`, Kotlin's file name.
String monthlyReportFileName(DateTime issuedOn) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'zad_report_${issuedOn.year}${two(issuedOn.month)}'
      '${two(issuedOn.day)}.pdf';
}

/// One generated report.
class MonthlyReport {
  /// A report from its parts.
  const new({
    required this.summary,
    required this.insights,
    required this.recommendations,
    required this.health,
  });

  /// Reads the function's JSON. Missing or mistyped fields read as empty;
  /// anything other than a map is not a report and throws.
  factory fromResponse(Object? data) {
    if (data is! Map) {
      throw StateError('monthly_expense_report: ${data.runtimeType}');
    }
    List<String> strings(Object? v) => <String>[
      if (v is List)
        for (final s in v)
          if (s is String && s.trim().isNotEmpty) s.trim(),
    ];
    String text(Object? v) => v is String ? v.trim() : '';
    return MonthlyReport(
      summary: text(data['summary']),
      insights: strings(data['insights']),
      recommendations: strings(data['recommendations']),
      health: text(data['health_label']),
    );
  }

  /// The model's paragraph on the month.
  final String summary;

  /// What it noticed, one line each.
  final List<String> insights;

  /// What it advises, one line each.
  final List<String> recommendations;

  /// The short health label (`health_label`), shown as a chip.
  final String health;

  /// The report as plain text, for the share sheet's body.
  String toShareText([ZadL10n? l]) {
    final t = l ?? zadL10nArabic;
    final b = StringBuffer(t.irReportTitle);
    if (health.isNotEmpty) b.write(' — $health');
    if (summary.isNotEmpty) b.write('\n\n$summary');
    if (insights.isNotEmpty) {
      b.write('\n\n${t.irNotesHeading}');
      for (final i in insights) {
        b.write('\n• $i');
      }
    }
    if (recommendations.isNotEmpty) {
      b.write('\n\n${t.irAdviceHeading}');
      for (final r in recommendations) {
        b.write('\n✓ $r');
      }
    }
    return b.toString();
  }
}
