/// Zad's own alarm ring switch, tone picker row, and alarm test — shared
/// between `AssistantAlertsScreen` and `PermissionsSheet`.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_kotlin_surfaces.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/alerts/presentation/alarm_check.dart';

/// Controls whether Zad rings its own closed-app alarms and timers, lets the
/// customer pick the alarm tone (shared with doses and suhoor), and tests the
/// alarm ring.
class AlarmRingSettings extends ConsumerStatefulWidget {
  /// Creates the settings block. Pass `showExactPermission: false` when the
  /// host already lists the exact-alarm permission row.
  const new({this.showExactPermission = true, super.key});

  /// Forwarded to [AlarmCheck].
  final bool showExactPermission;

  @override
  ConsumerState<AlarmRingSettings> createState() => _AlarmRingSettingsState();
}

class _AlarmRingSettingsState extends ConsumerState<AlarmRingSettings> {
  String? _soundTitle;

  AlertPrefs? _prefsOrNull() {
    try {
      return ref.read(alertPrefsProvider);
    } on Object {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(_readSoundTitle());
  }

  Future<void> _readSoundTitle() async {
    final uri = _prefsOrNull()?.notificationSoundUri;
    final title = await notificationSoundTitle(uri);
    if (mounted) setState(() => _soundTitle = title);
  }

  void _toggleZadRing(bool enabled) {
    final prefs = _prefsOrNull();
    if (prefs == null) return;
    setState(() => prefs.setEnabled(AlertPrefs.zadRing, enabled: enabled));
    if (!enabled) {
      unawaited(ref.read(localRemindersProvider).cancelZadRings());
    }
  }

  Future<void> _pickSound() async {
    final prefs = _prefsOrNull();
    if (prefs == null) return;
    final picked = await pickNotificationSound(
      title: context.l10n.psSoundTitle,
      existing: prefs.notificationSoundUri,
    );
    if (picked.cancelled || !mounted) return;
    prefs.setNotificationSoundUri(picked.uri);
    // Reminders already set carry the old sound's channel.
    unawaited(ref.read(localRemindersProvider).resyncAll());
    await _readSoundTitle();
  }

  Future<void> _useZadTone() async {
    final prefs = _prefsOrNull();
    if (prefs == null) return;
    prefs.setNotificationSoundUri(null);
    unawaited(ref.read(localRemindersProvider).resyncAll());
    await _readSoundTitle();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefsOrNull();
    if (prefs == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final zadRingOn = prefs.isEnabledUnlessOff(AlertPrefs.zadRing);
    final customUri = prefs.notificationSoundUri;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MergeSemantics(
          child: InkWell(
            onTap: () => _toggleZadRing(!zadRingOn),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            l.psZadRingTitle,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l.psZadRingDesc,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: ZadSpacing.sm),
                    ZadSwitch(value: zadRingOn, onChanged: _toggleZadRing),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: ZadSpacing.sm),
        Text(
          l.psSoundTitle,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l.psSoundDesc,
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: ZadSpacing.sm),
        Text(
          customUri == null ? l.psSoundZad : _soundTitle ?? l.psSoundDefault,
          style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: ZadSpacing.sm,
          runSpacing: 4,
          children: <Widget>[
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => unawaited(_pickSound()),
              child: Text(l.commonChange),
            ),
            if (customUri != null)
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => unawaited(_useZadTone()),
                child: Text(l.psSoundUseZad),
              ),
          ],
        ),
        const SizedBox(height: 12),
        AlarmCheck(showExactPermission: widget.showExactPermission),
      ],
    );
  }
}
