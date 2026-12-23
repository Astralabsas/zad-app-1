/// «رادار الصيدليات» (item 51): the nearest open pharmacies where the phone
/// is, with dated sightings of a medicine.
///
/// It never says a medicine is available and never suggests another one. Hours
/// nobody published are said to be unknown.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_radar_remote.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';
import 'package:zad/shared/places/presentation/location_disclosure.dart';

/// Opens the screen.
Future<void> showPharmacyRadar(BuildContext context) => Navigator.of(context)
    .push<void>(
      MaterialPageRoute<void>(builder: (_) => const PharmacyRadarScreen()),
    );

/// The screen.
class PharmacyRadarScreen extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<PharmacyRadarScreen> createState() => _RadarState();
}

class _RadarState extends ConsumerState<PharmacyRadarScreen> {
  final TextEditingController _medicine = TextEditingController();
  RadarResult? _result;

  /// The medicine the shown result was searched with.
  String _searched = '';
  RadarSharing? _sharing;
  bool _web = false;
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSharing());
  }

  @override
  void dispose() {
    _medicine.dispose();
    super.dispose();
  }

  Future<void> _loadSharing() async {
    try {
      final s = await ref.read(pharmacyRadarRemoteProvider).sharing();
      if (mounted) setState(() => _sharing = s);
    } on Object catch (e) {
      debugPrint('[radar] sharing not read: $e');
    }
  }

  Future<void> _setSharing(bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.rxShareFailed;
    try {
      final kept = await ref
          .read(pharmacyRadarRemoteProvider)
          .setSharing(on: on);
      if (mounted) setState(() => _sharing = (allowed: true, sharing: kept));
    } on Object catch (e) {
      debugPrint('[radar] sharing not stored: $e');
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  /// One fix on the tap, behind the location disclosure.
  Future<GeoPoint?> _here() async {
    final source = ref.read(locationSourceProvider);
    var access = await source.access();
    if (access == LocationAccess.denied &&
        mounted &&
        await discloseLocation(context, LocationUse.foreground)) {
      access = await source.request();
    }
    if (access != LocationAccess.granted) return null;
    var fix = await source.current();
    if (fix == null) {
      final last = await source.lastKnown();
      if (last != null &&
          ref.read(nowProvider)().toUtc().difference(last.takenAt) <=
              kLastKnownFor) {
        fix = last;
      }
    }
    return fix?.at.coarse;
  }

  Future<void> _search() async {
    if (_busy) return;
    final l = context.l10n;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final medicine = _medicine.text.trim();
    try {
      final at = await _here();
      if (!mounted) return;
      if (at == null) {
        setState(() => _problem = l.rxNoLocation);
      } else {
        // The phone's own clock, not the account's market zone: opening
        // hours are local to where the customer stands.
        final result = await ref
            .read(pharmacyRadarRemoteProvider)
            .search(
              at: at,
              now: ref.read(nowProvider)().toLocal(),
              medicine: medicine,
              web: _web && medicine.length >= 3,
            );
        if (!mounted) return;
        setState(() {
          _result = result;
          _searched = medicine;
        });
      }
    } on Object catch (e) {
      debugPrint('[radar] search failed: $e');
      if (mounted) setState(() => _problem = l.rxFailed);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _signal(String kind, RadarPharmacy p) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));
    if (_sharing?.sharing != true) return say(l.rxShareFirst);
    try {
      final answer = await ref
          .read(pharmacyRadarRemoteProvider)
          .signal(
            kind: kind,
            pharmacy: p,
            medicine: kind == 'found' ? _searched : null,
          );
      say(switch (answer) {
        'ok' => l.rxThanks,
        'sensitive' || 'private' || 'personal' => l.rxSensitive,
        'not_sharing' => l.rxShareFirst,
        _ => l.rxNotSaved,
      });
    } on Object catch (e) {
      debugPrint('[radar] signal failed: $e');
      say(l.rxNotSaved);
    }
  }

  Future<void> _open(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object catch (e) {
      debugPrint('[radar] could not open: $e');
    }
  }

  String _signalText(BuildContext context, RadarSignal s) {
    final l = context.l10n;
    final week = DateFormat.MMMd(context.dateLocale).format(s.week);
    final text = switch (s.kind) {
      'sold' => l.rxSold(week),
      'found' => l.rxFound(week),
      'open' => l.rxSeenOpen(week),
      _ => l.rxVisited(week),
    };
    return s.pharmacy == null ? text : '${s.pharmacy}: $text';
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final result = _result;
    final sharing = _sharing;
    final muted = ZadType.labelSmall.copyWith(color: ZadColors.inkMuted);
    final mine = <String>{
      for (final m in ref.watch(pharmacyRepositoryProvider).cached())
        if (!m.isFinishedCourse) m.name,
    };
    const gap = SizedBox(height: ZadSpacing.md);

    return Scaffold(
      appBar: AppBar(title: Text(l.rxTitle)),
      body: ListView(
        padding: const EdgeInsets.all(ZadSpacing.gutter),
        children: <Widget>[
          Text(l.rxIntro, style: ZadType.bodySmall),
          gap,
          ZadCard(child: Text(l.rxTravel, style: ZadType.bodySmall)),
          gap,
          TextField(
            controller: _medicine,
            decoration: InputDecoration(labelText: l.rxMedicine),
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => unawaited(_search()),
          ),
          if (mine.isNotEmpty)
            Wrap(
              spacing: ZadSpacing.sm,
              children: <Widget>[
                for (final name in mine.take(6))
                  ActionChip(
                    label: Text(name),
                    onPressed: () => setState(() => _medicine.text = name),
                  ),
              ],
            ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(l.rxWebToo, style: ZadType.bodySmall),
            value: _web,
            onChanged: (v) => setState(() => _web = v ?? false),
          ),
          FilledButton.icon(
            onPressed: _busy ? null : () => unawaited(_search()),
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: Text(l.rxFind),
          ),
          if (_problem case final problem?) ...<Widget>[
            gap,
            Text(
              problem,
              style: ZadType.bodySmall.copyWith(
                color: ZadColors.terracottaRust,
              ),
            ),
          ],
          // A child account never sees the switch.
          if (sharing != null && sharing.allowed) ...<Widget>[
            gap,
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.rxShareTitle),
              subtitle: Text(l.rxShareBody, style: muted),
              value: sharing.sharing,
              onChanged: (v) => unawaited(_setSharing(v)),
            ),
          ],
          if (result != null) ...<Widget>[
            if (result.sightings.isNotEmpty) ...<Widget>[
              gap,
              Text(l.rxSightings, style: ZadType.titleSmall),
              for (final s in result.sightings)
                Text(_signalText(context, s), style: ZadType.bodySmall),
              Text(l.rxCallFirst, style: muted),
            ],
            if (result.web.isNotEmpty) ...<Widget>[
              gap,
              Text(l.rxWeb, style: ZadType.titleSmall),
              for (final w in result.web)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(w.title, style: ZadType.bodySmall),
                  subtitle: Text(Uri.parse(w.url).host, style: muted),
                  onTap: () => unawaited(_open(Uri.parse(w.url))),
                ),
              Text(l.rxCallFirst, style: muted),
            ],
            gap,
            if (result.pharmacies.isEmpty)
              Text(l.rxNone, style: ZadType.bodyMedium),
            for (final p in result.pharmacies) ...<Widget>[
              _pharmacyCard(context, p, sharing, muted),
              const SizedBox(height: ZadSpacing.sm),
            ],
            if (result.pharmacies.isNotEmpty) ...<Widget>[
              Text(l.rxAttribution, style: muted),
            ],
          ],
          gap,
          Text(l.rxNeverAvailable, style: muted),
        ],
      ),
    );
  }

  Widget _pharmacyCard(
    BuildContext context,
    RadarPharmacy p,
    RadarSharing? sharing,
    TextStyle muted,
  ) {
    final l = context.l10n;
    final status = switch (p.open) {
      true when p.open24 => l.rxOpen24,
      true => l.rxOpenNow,
      false => l.rxClosedNow,
      null => l.rxUnknownHours,
    };
    final source = p.open == null
        ? null
        : switch (p.hoursSource) {
            'official' => l.rxSourceOfficial,
            'google' => l.rxSourceGoogle,
            _ => l.rxSourceOsm,
          };
    return ZadCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(p.name, style: ZadType.titleSmall),
          Text(formatDistance(p.metres, context.l10n), style: muted),
          Text(
            status,
            style: ZadType.bodySmall.copyWith(
              color: p.open == true
                  ? ZadColors.green700
                  : ZadColors.terracottaRust,
            ),
          ),
          if (p.today.isNotEmpty && !p.open24)
            Text(l.rxToday(p.today), style: muted),
          if (source != null) Text(source, style: muted),
          if (p.phone case final phone?)
            Text(phone, textDirection: TextDirection.ltr, style: muted),
          for (final s in p.signals)
            Text(_signalText(context, s), style: ZadType.bodySmall),
          if (p.signals.isNotEmpty) Text(l.rxCallFirst, style: muted),
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              if (p.phone case final phone?)
                TextButton.icon(
                  onPressed: () =>
                      unawaited(_open(Uri(scheme: 'tel', path: phone))),
                  icon: const Icon(Icons.call),
                  label: Text(l.rxCall),
                ),
              TextButton.icon(
                onPressed: () => unawaited(
                  _open(
                    Uri.https(
                      'www.google.com',
                      '/maps/search/',
                      <String, String>{
                        'api': '1',
                        'query': '${p.at.lat},${p.at.lon}',
                        'query_place_id': ?p.placeId,
                      },
                    ),
                  ),
                ),
                icon: const Icon(Icons.map_outlined),
                label: Text(l.rxMap),
              ),
              if (sharing?.allowed ?? false) ...<Widget>[
                TextButton(
                  onPressed: () => unawaited(_signal('open', p)),
                  child: Text(l.rxFoundOpen),
                ),
                if (_searched.length >= 3)
                  TextButton(
                    onPressed: () => unawaited(_signal('found', p)),
                    child: Text(l.rxFoundIt),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
