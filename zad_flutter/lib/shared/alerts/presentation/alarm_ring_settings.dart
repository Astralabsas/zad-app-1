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
import 'package:zad/shared/alerts/application/notification_access.dart';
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

class _AlarmRingSettingsState extends ConsumerState<AlarmRingSettings>
    with WidgetsBindingObserver {
  String? _soundTitle;
  String? _notice;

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
    WidgetsBinding.instance.addObserver(this);
    unawaited(_consumePendingPick());
    unawaited(_readSoundTitle());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_consumePendingPick());
      unawaited(ref.read(refreshNotificationStandProvider)());
    }
  }

  Future<void> _consumePendingPick() async {
    final pending = await takePendingNotificationSound();
    if (!pending.hasResult || !mounted) return;
    await _applyPickedUri(pending.uri);
  }

  Future<void> _applyPickedUri(String? uri) async {
    final prefs = _prefsOrNull();
    if (prefs == null) return;
    final wanted = uri?.trim();
    if (wanted == null || wanted.isEmpty) {
      if (mounted) {
        setState(() => _notice = context.l10n.psSoundSilentNotAllowed);
      }
      return;
    }
    await prefs.saveNotificationSoundUri(wanted);
    // Reminders already set carry the old sound's channel.
    await ref.read(localRemindersProvider).resyncAll();
    await _readSoundTitle();
    if (mounted) {
      setState(
        () => _notice = prefs.notificationSoundUri == wanted
            ? null
            : context.l10n.psSoundRefused,
      );
    }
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
    if (_notice != null) setState(() => _notice = null);
    final picked = await pickNotificationSound(
      title: context.l10n.psSoundTitle,
      existing: prefs.notificationSoundUri,
    );
    if (!mounted) return;
    if (picked.unavailable) {
      setState(() => _notice = context.l10n.psSoundPickerUnavailable);
      return;
    }
    if (picked.cancelled) return;
    await _applyPickedUri(picked.uri);
  }

  Future<void> _useZadTone() async {
    final prefs = _prefsOrNull();
    if (prefs == null) return;
    await prefs.saveNotificationSoundUri(null);
    await ref.read(localRemindersProvider).resyncAll();
    await _readSoundTitle();
    if (mounted) setState(() => _notice = null);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefsOrNull();
    if (prefs == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
        child: Text(
          context.l10n.psSoundUnavailable,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final zadRingOn = prefs.isEnabledUnlessOff(AlertPrefs.zadRing);
    final customUri = prefs.notificationSoundUri;
    final stand = ref.watch(notificationStandProvider);
    final notifsOff =
        widget.showExactPermission &&
        (stand == NotificationStand.denied ||
            stand == NotificationStand.blocked);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (notifsOff)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.notifications_off_outlined),
            title: Text(l.psSoundNotifsOff),
            trailing: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: () =>
                  unawaited(ref.read(enableNotificationsProvider)()),
              child: Text(l.permEnable),
            ),
          ),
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
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.only(top: ZadSpacing.xs),
            child: Text(
              _notice!,
              style: TextStyle(fontSize: 13, color: scheme.error),
            ),
          ),
        const SizedBox(height: 12),
        AlarmCheck(showExactPermission: widget.showExactPermission),
      ],
    );
  }
}
