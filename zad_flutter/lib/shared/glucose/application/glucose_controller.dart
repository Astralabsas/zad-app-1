/// The state of «السكر والأنسولين»: the cached copy at once, the server's
/// when it answers, and the patient's writes.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/shared/glucose/application/glucose_notifier.dart';
import 'package:zad/shared/glucose/data/glucose_repository.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';
import 'package:zad/shared/glucose/domain/glucose_patterns.dart';

/// What the screen draws.
class GlucoseView {
  /// Creates a view.
  const new({
    this.data = const GlucoseData(),
    this.loading = false,
    this.failed = false,
  });

  /// The patient's own data.
  final GlucoseData data;

  /// The first read is still out.
  final bool loading;

  /// The last read failed; [data] is the phone's copy.
  final bool failed;
}

/// Loads and writes.
class GlucoseController extends Notifier<GlucoseView> {
  @override
  GlucoseView build() {
    final raw = _repo.cached();
    unawaited(Future<void>.microtask(refresh));
    return raw == null
        ? const GlucoseView(loading: true)
        : GlucoseView(data: GlucoseData.fromJson(raw));
  }

  GlucoseRepository get _repo => ref.read(glucoseRepositoryProvider);

  DateTime get _now => ref.read(nowProvider)();

  void _fromCache() {
    final raw = _repo.cached();
    if (raw != null) state = GlucoseView(data: GlucoseData.fromJson(raw));
  }

  Future<void> _syncMealCheck() => ref
      .read(glucoseNotifierProvider)
      .mealCheck(pendingMealCheck(state.data), _now, ref.read(zadL10nProvider));

  Future<void> _syncCare() => ref
      .read(glucoseNotifierProvider)
      .care(
        careReminders(state.data.settings, _now),
        ref.read(zadL10nProvider),
      );

  /// Reads the server again.
  Future<void> refresh() async {
    try {
      final raw = await _repo.load();
      if (!ref.mounted) return;
      state = GlucoseView(data: GlucoseData.fromJson(raw));
      await _syncCare();
    } on Object catch (e) {
      debugPrint('glucose refresh failed: $e');
      if (!ref.mounted) return;
      state = GlucoseView(data: state.data, failed: true);
    }
  }

  /// A settings, sharing or regimen write; refusals and no-network throw.
  Future<void> commit(String kind, Map<String, dynamic> payload) async {
    await _repo.commit(kind, payload);
    await refresh();
  }

  /// Saves a reading the patient typed or confirmed, and says whether it is
  /// past their own limits. The answer does not wait for the network.
  Future<({GlucoseReading reading, GlucoseDanger? danger})> addReading({
    required double value,
    required DateTime at,
    String context = 'other',
    bool fromPhoto = false,
  }) async {
    final unit = state.data.settings.unit;
    if (unit == null) throw StateError('unit not chosen');
    final reading = GlucoseReading(
      id: _repo.newId(),
      value: value,
      unit: unit,
      at: at,
      context: context,
      source: fromPhoto ? 'photo' : 'manual',
    );
    final danger = dangerOf(value, unit, state.data.settings);
    await _repo.queue('health.reading_added', <String, dynamic>{
      ...reading.toJson()..remove('id'),
      'item_id': reading.id,
      // The screens reach here only after the patient confirmed.
      if (fromPhoto) 'confirmed': true,
      if (isUnusualGlucose(value, unit)) 'confirm_unusual': true,
    });
    _fromCache();
    // On the phone, before and without any network.
    if (danger != null) {
      await ref
          .read(glucoseNotifierProvider)
          .danger(reading, state.data.settings, ref.read(zadL10nProvider));
    }
    return (reading: reading, danger: danger);
  }

  /// Saves an injection with the units the patient actually took.
  /// [confirmedDuplicate] after the patient answered «متأكد؟».
  Future<void> addDose({
    required InsulinKind kind,
    required double units,
    required DateTime at,
    String? regimenId,
    String? site,
    bool confirmedDuplicate = false,
  }) async {
    final dose = InsulinDose(
      id: _repo.newId(),
      kind: kind,
      units: units,
      at: at,
      regimenId: regimenId,
      site: site,
    );
    await _repo.queue('health.dose_added', <String, dynamic>{
      ...dose.toJson()..remove('id'),
      'item_id': dose.id,
      if (confirmedDuplicate) 'confirm_duplicate': true,
    });
    _fromCache();
    await _syncMealCheck();
  }

  /// «أكلت».
  Future<void> logMeal() async {
    await _repo.queue('health.meal_logged', <String, dynamic>{
      'item_id': _repo.newId(),
      'eaten_at': _now.toUtc().toIso8601String(),
    });
    _fromCache();
    await _syncMealCheck();
  }

  /// Removes a reading entered by mistake.
  Future<void> deleteReading(String id) async {
    await _repo.queue('health.reading_deleted', <String, dynamic>{
      'item_id': id,
    });
    _fromCache();
  }

  /// Removes a dose entered by mistake.
  Future<void> deleteDose(String id) async {
    await _repo.queue('health.dose_deleted', <String, dynamic>{'item_id': id});
    _fromCache();
    await _syncMealCheck();
  }
}

/// Sets the care reminders again from the phone's copy, with no network.
/// Run at startup: a sign-out cancels every notification.
final glucoseCareSyncProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    try {
      final raw = ref.read(glucoseRepositoryProvider).cached();
      if (raw == null) return;
      await ref
          .read(glucoseNotifierProvider)
          .care(
            careReminders(
              GlucoseData.fromJson(raw).settings,
              ref.read(nowProvider)(),
            ),
            ref.read(zadL10nProvider),
          );
    } on Object catch (e) {
      debugPrint('glucose care sync failed: $e');
    }
  },
);

/// The controller.
final glucoseControllerProvider =
    NotifierProvider<GlucoseController, GlucoseView>(GlucoseController.new);
