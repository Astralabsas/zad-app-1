/// The result of a prescription photo: every line as written, an illegible one
/// flagged instead of guessed, per-line price info as on the box page, and a
/// total only when every line has a price. The photo is never kept; the
/// extracted text is stored only if the customer taps «احفظ».
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/medicine_disclaimer.dart';
import 'package:zad/features/pharmacy/presentation/medicine_prices_view.dart';
import 'package:zad/shared/pharmacy/data/medicine_scan_remote.dart';

/// Opens the page for a prescription that was read.
Future<void> showPrescriptionResult(
  BuildContext context,
  List<PrescriptionLine> lines,
) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(builder: (_) => PrescriptionResultPage(lines: lines)),
);

/// The page.
class PrescriptionResultPage extends ConsumerStatefulWidget {
  /// Creates it.
  const new({required this.lines, super.key});

  /// What was read.
  final List<PrescriptionLine> lines;

  @override
  ConsumerState<PrescriptionResultPage> createState() => _RxState();
}

class _RxState extends ConsumerState<PrescriptionResultPage> {
  late final List<MedicinePrices?> _prices = List<MedicinePrices?>.filled(
    widget.lines.length,
    null,
  );
  bool _saved = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < widget.lines.length; i++) {
      final line = widget.lines[i];
      if (line.legible && line.drug != null) unawaited(_load(i, line));
    }
  }

  /// One line at a time: the search gets that drug alone, never the whole
  /// prescription.
  Future<void> _load(int i, PrescriptionLine line) async {
    MedicinePrices resolved;
    try {
      resolved = await ref
          .read(medicineScanRemoteProvider)
          .prices(name: line.drug!, strength: line.strength);
    } on Object catch (e) {
      debugPrint('[medicine] prescription price failed: $e');
      resolved = const MedicinePrices();
    }
    if (mounted) setState(() => _prices[i] = resolved);
  }

  Future<void> _save() async {
    if (_saving || _saved) return;
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    var ok = false;
    try {
      ok = await ref
          .read(medicineScanRemoteProvider)
          .savePrescription(widget.lines);
    } on Object catch (e) {
      debugPrint('[medicine] prescription not saved: $e');
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = ok;
    });
    messenger.showSnackBar(
      SnackBar(content: Text(ok ? l.msRxSaved : l.msSaveFailed)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final lines = widget.lines;
    final muted = ZadType.labelSmall.copyWith(color: ZadColors.inkMuted);
    final loaded = _prices.indexed.every(
      (e) => !lines[e.$1].legible || e.$2 != null,
    );
    final total = loaded ? prescriptionTotal(lines, _prices) : null;
    return Scaffold(
      appBar: AppBar(title: Text(l.msRxTitle)),
      body: ListView(
        padding: const EdgeInsets.all(ZadSpacing.gutter),
        children: <Widget>[
          for (var i = 0; i < lines.length; i++) ...<Widget>[
            ZadCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (!lines[i].legible)
                    Text(
                      l.msIllegible,
                      style: ZadType.bodyMedium.copyWith(
                        color: ZadColors.terracottaRust,
                      ),
                    )
                  else ...<Widget>[
                    Text(lines[i].drug!, style: ZadType.titleSmall),
                    if (lines[i].strength case final v?)
                      Text(l.msStrength(v), style: muted),
                    if (lines[i].quantity case final v?)
                      Text(l.msRxQty(v), style: muted),
                    const SizedBox(height: ZadSpacing.sm),
                    if (_prices[i] case final p?) ...<Widget>[
                      MedicinePricesView(prices: p),
                      if (p.reference case final r?)
                        Text(l.msRxLinePrice(moneyText(r)), style: muted),
                    ] else
                      const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),
            const SizedBox(height: ZadSpacing.sm),
          ],
          if (loaded)
            Text(
              total == null ? l.msRxNoTotal : l.msRxTotal(moneyText(total)),
              key: const ValueKey<String>('prescriptionTotal'),
              style: ZadType.titleSmall,
            ),
          if (lines.any((e) => e.legible))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: (_saved || _saving)
                    ? null
                    : () => unawaited(_save()),
                child: Text(l.msRxSave),
              ),
            ),
          const SizedBox(height: ZadSpacing.md),
          const MedicineDisclaimer(),
        ],
      ),
    );
  }
}
