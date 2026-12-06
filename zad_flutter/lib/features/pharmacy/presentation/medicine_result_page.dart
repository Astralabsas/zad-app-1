/// The result of a box photo, a full page: what is printed, the price (own
/// last purchase, neighbours above the floor, search results with source and
/// date), the nearest pharmacies, where it was seen (dated, from consenting
/// customers) and what it is for only if the box or leaflet says so.
///
/// It never recommends a medicine, a dose or an alternative.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/medicine_disclaimer.dart';
import 'package:zad/features/pharmacy/presentation/medicine_prices_view.dart';
import 'package:zad/features/pharmacy/presentation/medicine_share_switch.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/pharmacy/data/medicine_scan_remote.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_radar_remote.dart';
import 'package:zad/shared/places/presentation/location_disclosure.dart';

/// Opens the page for a box that was read.
Future<void> showMedicineResult(
  BuildContext context,
  IdentifiedMedicine medicine,
) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => MedicineResultPage(medicine: medicine),
  ),
);

/// The page.
class MedicineResultPage extends ConsumerStatefulWidget {
  /// Creates it.
  const new({required this.medicine, super.key});

  /// What was read off the box.
  final IdentifiedMedicine medicine;

  @override
  ConsumerState<MedicineResultPage> createState() => _ResultState();
}

class _ResultState extends ConsumerState<MedicineResultPage> {
  MedicinePrices? _prices;
  RadarResult? _radar;
  bool _radarDone = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPrices());
    unawaited(_loadRadar());
  }

  Future<void> _loadPrices() async {
    final m = widget.medicine;
    final p = await ref
        .read(medicineScanRemoteProvider)
        .prices(name: m.name, strength: m.strength, form: m.form);
    if (mounted) setState(() => _prices = p);
  }

  Future<GeoPoint?> _here() async {
    final source = ref.read(locationSourceProvider);
    var access = await source.access();
    if (access == LocationAccess.denied &&
        mounted &&
        await discloseLocation(context, LocationUse.foreground)) {
      access = await source.request();
    }
    if (access != LocationAccess.granted) return null;
    final fix = await source.current() ?? await source.lastKnown();
    return fix?.at.coarse;
  }

  Future<void> _loadRadar() async {
    try {
      final at = await _here();
      if (at != null && mounted) {
        final r = await ref
            .read(pharmacyRadarRemoteProvider)
            .search(
              at: at,
              now: ref.read(nowProvider)().toLocal(),
              medicine: widget.medicine.name,
            );
        if (mounted) setState(() => _radar = r);
      }
    } on Object catch (e) {
      debugPrint('[medicine] radar failed: $e');
    }
    if (mounted) setState(() => _radarDone = true);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final m = widget.medicine;
    final muted = ZadType.labelSmall.copyWith(color: ZadColors.inkMuted);
    const gap = SizedBox(height: ZadSpacing.md);
    final prices = _prices;
    final radar = _radar;
    final week = DateFormat.MMMd(context.dateLocale);
    return Scaffold(
      appBar: AppBar(title: Text(l.msBoxTitle)),
      body: ListView(
        padding: const EdgeInsets.all(ZadSpacing.gutter),
        children: <Widget>[
          ZadCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l.msPrinted, style: muted),
                Text(m.name, style: ZadType.titleMedium),
                if (m.strength case final v?) Text(l.msStrength(v)),
                if (m.form case final v?) Text(l.msForm(v)),
                if (m.activeIngredient case final v?) Text(l.msActive(v)),
              ],
            ),
          ),
          gap,
          Text(l.msPriceTitle, style: ZadType.titleSmall),
          if (prices == null)
            const Padding(
              padding: EdgeInsets.all(ZadSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            MedicinePricesView(prices: prices),
          const MedicineShareSwitch(),
          gap,
          Text(l.msNearest, style: ZadType.titleSmall),
          if (!_radarDone)
            const Padding(
              padding: EdgeInsets.all(ZadSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (radar == null || radar.pharmacies.isEmpty)
            Text(l.msNoPharmacies, style: ZadType.bodySmall)
          else
            for (final p in radar.pharmacies.take(3))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.name),
                subtitle: Text(
                  '${formatDistance(p.metres)} · '
                  '${switch (p.open) {
                    true => l.rxOpenNow,
                    false => l.rxClosedNow,
                    null => l.rxUnknownHours,
                  }}',
                  style: muted,
                ),
              ),
          gap,
          Text(l.msAvailTitle, style: ZadType.titleSmall),
          if (radar == null || radar.sightings.isEmpty)
            Text(l.msAvailUnknown, style: ZadType.bodySmall)
          else ...<Widget>[
            for (final s in radar.sightings)
              if (s.pharmacy != null)
                Text(
                  l.msAvailLine(s.pharmacy!, week.format(s.week)),
                  style: ZadType.bodySmall,
                ),
            Text(l.rxCallFirst, style: muted),
          ],
          gap,
          Text(l.msForTitle, style: ZadType.titleSmall),
          Text(
            m.indication == null
                ? l.msForUnknown
                : l.msForPrinted(m.indication!),
            style: ZadType.bodyMedium,
          ),
          gap,
          const MedicineDisclaimer(),
        ],
      ),
    );
  }
}
