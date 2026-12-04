/// The month on the patient's own screen: care dates, the observations, and
/// the PDF only they can share.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_dialogs.dart';
import 'package:zad/shared/glucose/application/glucose_notes.dart';
import 'package:zad/shared/glucose/application/glucose_report_pdf.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';
import 'package:zad/shared/glucose/domain/glucose_patterns.dart';
import 'package:zad/shared/pdf/pdf_text.dart';

/// The section.
class GlucoseMonthSection extends ConsumerStatefulWidget {
  /// Creates it for the signed-in patient's own [data].
  const new({required this.data, super.key});

  /// The patient's own data.
  final GlucoseData data;

  @override
  ConsumerState<GlucoseMonthSection> createState() => _MonthState();
}

class _MonthState extends ConsumerState<GlucoseMonthSection> {
  bool _busy = false;

  Future<void> _share() async {
    final l = context.l10n;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final now = DateTime.now();
      final bytes = await buildGlucoseReportPdf(
        widget.data,
        font: await rootBundle.load(monthlyReportFontAsset),
        now: now,
        l: l,
        rtl: rtl,
        context: (c) => readingContextName(l, c),
        kind: (k) => insulinKindName(l, k),
      );
      final name = glucoseReportFileName(now);
      final path = '${(await getTemporaryDirectory()).path}/$name';
      await File(path).writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(path, mimeType: 'application/pdf', name: name)],
          subject: l.glReportTitle,
        ),
      );
    } on Object catch (e) {
      debugPrint('glucose report failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(l.glReportFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final data = widget.data;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String day(DateTime d) => '${d.day}/${d.month}/${d.year}';
    final hba1c = hba1cDueOn(data.settings);
    final checkup = data.settings.nextCheckup;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: ZadSpacing.lg),
        if (hba1c != null)
          Text(
            hba1c.isBefore(today)
                ? l.glHba1cOverdue(day(hba1c))
                : l.glHba1cNext(day(hba1c)),
          ),
        if (checkup != null && !checkup.isBefore(today))
          Text(l.glCheckupOn(day(checkup))),
        const SizedBox(height: ZadSpacing.sm),
        Text(l.glPatterns, style: ZadType.titleSmall),
        const SizedBox(height: ZadSpacing.sm),
        for (final line in patternLines(data, now, l)) Text(line),
        // A child's records are the guardian's to handle.
        if (!data.minor) ...<Widget>[
          const SizedBox(height: ZadSpacing.sm),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => unawaited(_share()),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: Text(l.glReportShare),
          ),
          Text(
            l.glReportPrivacy,
            style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
          ),
        ],
      ],
    );
  }
}
