/// «السكر والأنسولين» (بند ٥٠). Monitoring and records for the doctor: no
/// diagnosis, no dose suggestion, no forbidden food.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_care_screen.dart';
import 'package:zad/features/glucose/presentation/glucose_danger_screen.dart';
import 'package:zad/features/glucose/presentation/glucose_dialogs.dart';
import 'package:zad/features/glucose/presentation/glucose_month_section.dart';
import 'package:zad/features/glucose/presentation/glucose_scene.dart';
import 'package:zad/features/glucose/presentation/glucose_settings_screens.dart';
import 'package:zad/shared/glucose/application/glucose_controller.dart';
import 'package:zad/shared/glucose/data/meter_scanner.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/domain/server_refusal.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_sheet.dart';
import 'package:zad/shared/quota/presentation/photo_fallback.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';
import 'package:zad/shared/session/product_events.dart';
import 'package:zad/shared/worlds/presentation/page_actions.dart';

/// Opens the screen; [photo] goes on to the meter's camera.
Future<void> showGlucoseScreen(
  BuildContext context, {
  bool photo = false,
  Uint8List? image,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => GlucoseScreen(photo: photo, image: image),
  ),
);

Future<void> _push(BuildContext context, Widget screen) =>
    Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => screen));

/// The screen.
class GlucoseScreen extends ConsumerStatefulWidget {
  /// Creates it; [photo] opens the meter's camera once the page has loaded.
  const new({this.photo = false, this.image, super.key});

  /// A meter photo already taken, read instead of opening the camera.
  final Uint8List? image;

  /// Whether the customer came to photograph the meter.
  final bool photo;

  @override
  ConsumerState<GlucoseScreen> createState() => _GlucoseScreenState();
}

class _GlucoseScreenState extends ConsumerState<GlucoseScreen> {
  late bool _photoDue = widget.photo;

  /// The meter's unit, asked on the spot when it was never chosen: a button
  /// that waits for a setting behind an icon looked broken (owner,
  /// 2026-12-23). Null when it was not chosen or not saved.
  Future<GlucoseUnit?> _unit(BuildContext context, WidgetRef ref) async {
    final data = ref.read(glucoseControllerProvider).data;
    if (data.settings.unit case final unit?) return unit;
    final l = context.l10n;
    if (data.minor) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.glGuardianOnly)));
      return null;
    }
    final picked = await showDialog<GlucoseUnit>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.glPickUnitTitle),
        content: Text(l.glPickUnitBody),
        actions: <Widget>[
          for (final u in GlucoseUnit.values)
            FilledButton(
              key: ValueKey<String>('pick-${u.wire}'),
              onPressed: () => Navigator.pop(c, u),
              child: Text(u.label),
            ),
        ],
      ),
    );
    if (picked == null || !context.mounted) return null;
    return await _setUnit(context, ref, picked) ? picked : null;
  }

  Future<bool> _setUnit(BuildContext context, WidgetRef ref, GlucoseUnit u) =>
      tryGlucoseWrite(
        context,
        () => ref.read(glucoseControllerProvider.notifier).commit(
          'health.glucose_settings_set',
          <String, dynamic>{'unit': u.wire},
        ),
      );

  Future<void> _addReading(BuildContext context, WidgetRef ref) async {
    final unit = await _unit(context, ref);
    if (unit == null || !context.mounted) return;
    final entry = await showReadingDialog(context, unit: unit);
    if (entry == null || !context.mounted) return;
    await _save(context, ref, entry);
  }

  /// «أكلت» says it was saved, or that it was not.
  Future<void> _logMeal(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    var said = l.glAteSaved;
    try {
      await ref.read(glucoseControllerProvider.notifier).logMeal();
    } on Object catch (e) {
      debugPrint('meal not saved: $e');
      said = l.glSaveFailed;
    }
    // An older «saved» must not hold back a «not saved».
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(said)));
  }

  /// A photo only fills the confirm dialog. Nothing is saved or alerted
  /// unless the patient confirms the value, unit and time.
  Future<void> _fromPhoto(
    BuildContext context,
    WidgetRef ref, [
    Uint8List? taken,
  ]) async {
    final l = context.l10n;
    var unit = await _unit(context, ref);
    if (unit == null || !context.mounted) return;
    // How it ended, for the support side: never the number.
    void ended(String how) =>
        unawaited(ref.read(productEventsProvider).log('meter_photo.$how'));
    MeterRead? read;
    ServerRefusal? refusal;
    String? cameraFailed;
    var serverDown = false;
    try {
      final image =
          taken ??
          await ref
              .read(meterCameraProvider)
              .capture(ReceiptImageSource.camera, purpose: PhotoPurpose.meter);
      if (image == null) return;
      // Out of attempts: the rewarded ad can bring one, and the same picture
      // is read once more (never in a loop).
      for (var tries = 0; tries < 2; tries++) {
        try {
          read = await ref.read(meterScanProvider)(image);
          refusal = null;
          serverDown = false;
          break;
        } on Object catch (e) {
          debugPrint('meter read failed: $e');
          refusal = serverRefusal(e);
          serverDown = isServerUnavailable(e);
          if (tries > 0 || !(refusal?.outOfAttempts ?? false)) break;
          if (!context.mounted ||
              !await offerAdForRefusal(context, AdKind.scan)) {
            break;
          }
        }
      }
    } on Object catch (e) {
      debugPrint('meter capture failed: $e');
      cameraFailed = l.camOpenFailed;
    }
    if (!context.mounted) return;
    final shown = read?.unit;
    // A number the meter's own unit cannot hold was misread.
    if (read != null && !isStorableGlucose(read.value, shown ?? unit)) {
      read = null;
    }
    // The other unit is never converted: the patient moves to the meter's
    // unit and keeps the number, or types it.
    if (read != null && shown != null && shown != unit) {
      ended('other_unit');
      if (!ref.read(glucoseControllerProvider).data.minor &&
          await _askSwitch(context, shown) &&
          context.mounted &&
          await _setUnit(context, ref, shown)) {
        unit = shown;
      } else {
        read = null;
      }
      if (!context.mounted) return;
    } else {
      ended(
        read != null
            ? 'read'
            : cameraFailed != null
            ? 'no_camera'
            : refusal != null
            ? 'refused'
            : 'unclear',
      );
    }
    if (read == null) {
      // A capped or unavailable photo says so; typing opens either way.
      ScaffoldMessenger.of(context).showSnackBar(
        refusal != null
            ? photoFallbackSnack(context, refusal)
            : SnackBar(
                content: Text(
                  cameraFailed ??
                      (serverDown
                          ? l.edgeServerUnavailable
                          : shown != null && shown != unit
                          ? l.glOtherUnit
                          : l.glUnclear),
                ),
              ),
      );
      await _addReading(context, ref);
      return;
    }
    final now = DateTime.now();
    final parts = read.time?.split(':');
    var at = parts == null
        ? now
        : DateTime(
            now.year,
            now.month,
            now.day,
            int.parse(parts[0]),
            int.parse(parts[1]),
          );
    if (at.isAfter(now)) at = now;
    final entry = await showReadingDialog(
      context,
      unit: unit,
      initialValue: read.value,
      initialAt: at,
    );
    if (entry == null || !context.mounted) return;
    await _save(context, ref, entry, fromPhoto: true);
  }

  Future<bool> _askSwitch(BuildContext context, GlucoseUnit shown) async {
    final l = context.l10n;
    return await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            content: Text(l.glUnitDiffers(shown.label)),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(l.glUnitKeep),
              ),
              FilledButton(
                key: const ValueKey<String>('glucose-switch-unit'),
                onPressed: () => Navigator.pop(c, true),
                child: Text(l.glUnitSwitch),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    ReadingEntry entry, {
    bool fromPhoto = false,
  }) async {
    final saved = await ref
        .read(glucoseControllerProvider.notifier)
        .addReading(
          value: entry.value,
          at: entry.at,
          context: entry.context,
          fromPhoto: fromPhoto,
        );
    final danger = saved.danger;
    if (danger == null || !context.mounted) return;
    final again = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => GlucoseDangerScreen(
          reading: saved.reading,
          danger: danger,
          settings: ref.read(glucoseControllerProvider).data.settings,
        ),
      ),
    );
    if ((again ?? false) && context.mounted) await _addReading(context, ref);
  }

  Future<void> _openAlert(
    BuildContext context,
    WidgetRef ref,
    GlucoseReading reading,
    GlucoseDanger danger,
  ) async {
    final again = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => GlucoseDangerScreen(
          reading: reading,
          danger: danger,
          settings: ref.read(glucoseControllerProvider).data.settings,
        ),
      ),
    );
    if ((again ?? false) && context.mounted) await _addReading(context, ref);
  }

  Future<void> _addDose(BuildContext context, WidgetRef ref) async {
    final entry = await showDoseDialog(
      context,
      data: ref.read(glucoseControllerProvider).data,
    );
    if (entry == null) return;
    await ref
        .read(glucoseControllerProvider.notifier)
        .addDose(
          kind: entry.kind,
          units: entry.units,
          at: entry.at,
          regimenId: entry.regimenId,
          site: entry.site,
          confirmedDuplicate: entry.confirmedDuplicate,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final view = ref.watch(glucoseControllerProvider);
    final data = view.data;
    final settings = data.settings;
    final controller = ref.read(glucoseControllerProvider.notifier);
    if (_photoDue && !view.loading) {
      _photoDue = false;
      if (settings.enabled) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            unawaited(_fromPhoto(this.context, ref, widget.image));
          }
        });
      }
    }
    final page = RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView(
        padding: const EdgeInsets.all(ZadSpacing.gutter),
        children: _content(context, view),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l.glTitle),
        actions: <Widget>[
          IconButton(
            tooltip: l.glCareTitle,
            onPressed: () => _push(context, const GlucoseCareScreen()),
            icon: const Icon(Icons.volunteer_activism_outlined),
          ),
          if (settings.enabled && !data.minor)
            IconButton(
              tooltip: l.glSharing,
              onPressed: () => _push(context, const GlucoseSharingScreen()),
              icon: const Icon(Icons.people_outline),
            ),
          if (settings.enabled && !data.minor)
            IconButton(
              tooltip: l.glSettings,
              onPressed: () =>
                  _push(context, GlucoseSettingsScreen(settings: settings)),
              icon: const Icon(Icons.tune),
            ),
        ],
      ),
      body: settings.enabled && !view.loading
          ? ZadDocked(
              actions: ZadPageActions(
                photo: (
                  label: l.glPhoto,
                  hint: null,
                  onTap: () => unawaited(_fromPhoto(context, ref)),
                ),
                add: (
                  label: l.glAddReading,
                  hint: null,
                  onTap: () => unawaited(_addReading(context, ref)),
                ),
              ),
              child: page,
            )
          : page,
    );
  }

  List<Widget> _content(BuildContext context, GlucoseView view) {
    final l = context.l10n;
    final data = view.data;
    final settings = data.settings;
    final controller = ref.read(glucoseControllerProvider.notifier);
    final when = DateFormat('d/M  HH:mm', context.dateLocale);
    final muted = ZadType.labelSmall.copyWith(color: ZadColors.inkMuted);
    return <Widget>[
      Text(l.glNotMedical, style: muted),
      const SizedBox(height: ZadSpacing.md),
      if (view.loading)
        const Center(child: CircularProgressIndicator())
      else if (!settings.enabled) ...<Widget>[
        Text(l.glIntro),
        if (view.failed) Text(l.glLoadFailed, style: muted),
        const SizedBox(height: ZadSpacing.md),
        if (data.minor)
          Text(l.glGuardianOnly)
        else
          FilledButton(
            onPressed: () => tryGlucoseWrite(
              context,
              () => controller.commit(
                'health.glucose_enabled',
                <String, dynamic>{'on': true},
              ),
            ),
            child: Text(l.glTurnOn),
          ),
      ] else ...<Widget>[
        GlucoseScene(
          latest: data.readings.firstOrNull,
          settings: settings,
          onAdd: () => unawaited(_addReading(context, ref)),
          onOpenAlert: () {
            final r = data.readings.firstOrNull;
            final d = r == null ? null : dangerOf(r.value, r.unit, settings);
            if (r != null && d != null) {
              unawaited(_openAlert(context, ref, r, d));
            }
          },
        ),
        if (view.failed) Text(l.glOfflineCopy, style: muted),
        if (settings.unit == null && !data.minor)
          _UnitCard(onPick: (u) => unawaited(_setUnit(context, ref, u)))
        else if (!settings.alertsReady)
          _Notice(
            text: l.glAlertOff,
            onTap: data.minor
                ? null
                : () => _push(
                    context,
                    GlucoseSettingsScreen(settings: settings),
                  ),
          ),
        if (mealQuestionDue(data, DateTime.now()))
          _Notice(text: '${l.glAteQuestion} ${l.glAteQuestionBody}'),
        for (final r in data.regimens)
          if (r.penExpiresOn != null && DateTime.now().isAfter(r.penExpiresOn!))
            _Notice(text: l.glPenExpired(r.name)),
        Wrap(
          spacing: ZadSpacing.sm,
          runSpacing: ZadSpacing.sm,
          children: <Widget>[
            OutlinedButton(
              onPressed: () => _addDose(context, ref),
              child: Text(l.glAddDose),
            ),
            OutlinedButton(
              onPressed: () => unawaited(_logMeal(context, ref)),
              child: Text(l.glAte),
            ),
          ],
        ),
        Text(l.glPhotoPrivacy, style: muted),
        _Heading(l.glReadings),
        if (data.readings.isEmpty) Text(l.glNoReadings),
        _Capped(20, <Widget>[
          for (final r in data.readings)
            ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(r.shown, textDirection: TextDirection.ltr),
            subtitle: Text(
              '${when.format(r.at.toLocal())} · '
              '${readingContextName(l, r.context)}',
            ),
            trailing: IconButton(
              tooltip: l.glRemove,
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await askGlucose(context, l.glRemoveAsk)) {
                  await controller.deleteReading(r.id);
                }
              },
            ),
          ),
        ]),
        _Heading(l.glDoses),
        if (data.doses.isEmpty) Text(l.glNoDoses),
        _Capped(10, <Widget>[
          for (final d in data.doses)
            ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${l.glUnitsCount(formatHealthNumber(d.units))} · '
              '${insulinKindName(l, d.kind)}',
            ),
            subtitle: Text(
              '${when.format(d.at.toLocal())}'
              '${d.site == null ? '' : ' · ${siteName(l, d.site!)}'}',
            ),
            trailing: IconButton(
              tooltip: l.glRemove,
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await askGlucose(context, l.glRemoveAsk)) {
                  await controller.deleteDose(d.id);
                }
              },
            ),
          ),
        ]),
        _Heading(l.glRegimen),
        for (final r in data.regimens)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${r.name} · ${insulinKindName(l, r.kind)}'),
            subtitle: Text(
              <String>[
                if (r.units != null)
                  l.glUnitsCount(formatHealthNumber(r.units!)),
                ...r.times,
                if (r.penExpiresOn != null)
                  l.glPenUntil(
                    DateFormat(
                      'd/M',
                      context.dateLocale,
                    ).format(r.penExpiresOn!),
                  ),
              ].join(' · '),
            ),
            onTap: () => _push(context, RegimenScreen(regimen: r)),
          ),
        TextButton.icon(
          onPressed: () => _push(context, const RegimenScreen()),
          icon: const Icon(Icons.add),
          label: Text(l.glAddRegimen),
        ),
        GlucoseMonthSection(data: data),
        if (!data.minor)
          TextButton(
            onPressed: () async {
              if (await askGlucose(context, l.glTurnOffAsk) &&
                  context.mounted) {
                await tryGlucoseWrite(
                  context,
                  () => controller.commit(
                    'health.glucose_enabled',
                    <String, dynamic>{'on': false},
                  ),
                );
              }
            },
            child: Text(l.glTurnOff),
          ),
      ],
    ];
  }
}

class _Heading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: ZadSpacing.lg, bottom: ZadSpacing.sm),
    child: Text(text, style: ZadType.titleSmall),
  );
}

/// The meter's unit, chosen here and not behind the settings icon.
class _UnitCard extends StatelessWidget {
  const new({required this.onPick});

  final ValueChanged<GlucoseUnit> onPick;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: ZadSpacing.md),
    child: Padding(
      padding: const EdgeInsets.all(ZadSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(context.l10n.glPickUnitTitle, style: ZadType.titleSmall),
          Text(context.l10n.glPickUnitBody),
          const SizedBox(height: ZadSpacing.sm),
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              for (final u in GlucoseUnit.values)
                ChoiceChip(
                  label: Text(u.label),
                  selected: false,
                  onSelected: (_) => onPick(u),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// The first [cap] rows, and «شوف الأقدم» for the rest.
class _Capped extends StatefulWidget {
  const new(this.cap, this.rows);

  final int cap;
  final List<Widget> rows;

  @override
  State<_Capped> createState() => _CappedState();
}

class _CappedState extends State<_Capped> {
  bool _all = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      ..._all ? widget.rows : widget.rows.take(widget.cap),
      if (!_all && widget.rows.length > widget.cap)
        TextButton(
          onPressed: () => setState(() => _all = true),
          child: Text(context.l10n.glShowOlder),
        ),
    ],
  );
}

class _Notice extends StatelessWidget {
  const new({required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: ZadSpacing.md),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(ZadSpacing.md),
        child: Text(text),
      ),
    ),
  );
}
