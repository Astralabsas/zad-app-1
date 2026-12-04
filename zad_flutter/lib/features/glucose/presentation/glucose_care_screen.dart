/// The other side: open alerts to confirm, the people who chose me by name,
/// and a guardian's children.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_call.dart';
import 'package:zad/features/glucose/presentation/glucose_dialogs.dart';
import 'package:zad/features/glucose/presentation/glucose_settings_screens.dart';
import 'package:zad/shared/glucose/data/glucose_repository.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';

/// The screen.
class GlucoseCareScreen extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<GlucoseCareScreen> createState() => _CareState();
}

class _CareState extends ConsumerState<GlucoseCareScreen> {
  Map<String, dynamic>? _people;
  List<Map<String, dynamic>> _alerts = const <Map<String, dynamic>>[];
  bool _failed = false;

  GlucoseRepository get _repo => ref.read(glucoseRepositoryProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final people = await _repo.people();
      final alerts = await _repo.openAlerts();
      if (!mounted) return;
      setState(() {
        _people = people;
        _alerts = alerts;
        _failed = false;
      });
    } on Object catch (e) {
      debugPrint('glucose care load failed: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  List<Map<String, dynamic>> _rows(String key) => <Map<String, dynamic>>[
    for (final r in _people?[key] as List? ?? const [])
      Map<String, dynamic>.from(r as Map),
  ];

  Future<void> _open(String id, String name, {required bool child}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _PersonScreen(userId: id, name: name, guardian: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final shared = _rows('shared_with_me');
    final children = _rows('children');
    return Scaffold(
      appBar: AppBar(title: Text(l.glCareTitle)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(ZadSpacing.gutter),
          children: <Widget>[
            if (_failed) Text(l.glLoadFailed),
            if (_people == null && !_failed)
              const Center(child: CircularProgressIndicator()),
            for (final a in _alerts) ...<Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(ZadSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        l.glNeedsCheck(a['name'] as String? ?? l.glUnnamed),
                        style: ZadType.titleSmall,
                      ),
                      const SizedBox(height: ZadSpacing.sm),
                      CallButton(label: l.glCall, phone: a['phone'] as String?),
                      OutlinedButton(
                        onPressed: () async {
                          await tryGlucoseWrite(
                            context,
                            () => _repo.ackAlert(a['alert_id'] as String),
                          );
                          await _load();
                        },
                        child: Text(l.glCheckedOnThem),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_people != null && shared.isEmpty && children.isEmpty)
              Text(l.glNoOneSharedWithMe),
            for (final c in children)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(c['name'] as String? ?? l.glUnnamed),
                subtitle: Text(l.glChildTracking),
                value: c['enabled'] == true,
                onChanged: (on) async {
                  await tryGlucoseWrite(
                    context,
                    () => _repo.commit(
                      'health.glucose_enabled',
                      <String, dynamic>{'for_user': c['user_id'], 'on': on},
                    ),
                  );
                  await _load();
                },
              ),
            for (final p in shared)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p['name'] as String? ?? l.glUnnamed),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(
                  p['user_id'] as String,
                  p['name'] as String? ?? l.glUnnamed,
                  child: p['child'] == true,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One person's records, read only (a guardian may set a child's limits).
class _PersonScreen extends ConsumerStatefulWidget {
  const new({required this.userId, required this.name, required this.guardian});

  final String userId;
  final String name;
  final bool guardian;

  @override
  ConsumerState<_PersonScreen> createState() => _PersonState();
}

class _PersonState extends ConsumerState<_PersonScreen> {
  GlucoseData? _data;
  bool _refused = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final raw = await ref
          .read(glucoseRepositoryProvider)
          .loadOther(widget.userId);
      if (!mounted) return;
      setState(() {
        _refused = raw['allowed'] != true;
        _data = _refused ? null : GlucoseData.fromJson(raw);
      });
    } on Object catch (e) {
      debugPrint('glucose person load failed: $e');
      if (mounted) setState(() => _refused = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final data = _data;
    final when = DateFormat('d/M  HH:mm', context.dateLocale);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
        actions: <Widget>[
          if (widget.guardian && data != null)
            IconButton(
              tooltip: l.glSettings,
              icon: const Icon(Icons.tune),
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => GlucoseSettingsScreen(
                      settings: data.settings,
                      childId: widget.userId,
                    ),
                  ),
                );
                await _load();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(ZadSpacing.gutter),
        children: <Widget>[
          if (_refused) Text(l.glLoadFailed),
          if (data == null && !_refused)
            const Center(child: CircularProgressIndicator()),
          if (data != null) ...<Widget>[
            CallButton(label: l.glCall, phone: data.settings.contactPhone),
            Text(l.glReadings, style: ZadType.titleSmall),
            if (data.readings.isEmpty) Text(l.glNoReadings),
            for (final r in data.readings.take(20))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(r.shown, textDirection: TextDirection.ltr),
                subtitle: Text(when.format(r.at.toLocal())),
              ),
            Text(l.glDoses, style: ZadType.titleSmall),
            if (data.doses.isEmpty) Text(l.glNoDoses),
            for (final d in data.doses.take(10))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${l.glUnitsCount(formatHealthNumber(d.units))} · '
                  '${insulinKindName(l, d.kind)}',
                ),
                subtitle: Text(when.format(d.at.toLocal())),
              ),
          ],
        ],
      ),
    );
  }
}
