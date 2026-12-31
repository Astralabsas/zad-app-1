/// «اظبط منبّه»: the phone's own alarm, set from here with no server.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/alerts/data/native_alarm.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

/// Picks a time and a name, and hands them to the clock app. Shows nothing in
/// kids mode, or off Android where [setNativeAlarm] cannot do anything.
class SetAlarmButton extends ConsumerWidget {
  /// Creates the button.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        ref.watch(kidsModeActiveProvider)) {
      return const SizedBox.shrink();
    }
    return OutlinedButton.icon(
      onPressed: () => unawaited(_set(context, ref)),
      icon: const Icon(Icons.alarm_add),
      label: Text(context.l10n.alarmSetCta),
    );
  }

  Future<void> _set(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 7, minute: 0),
      helpText: l.alarmSetCta,
    );
    if (time == null || !context.mounted) return;
    final shown = MaterialLocalizations.of(context).formatTimeOfDay(time);
    var typed = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l.alarmLabelTitle),
        content: TextField(
          maxLength: 80,
          decoration: InputDecoration(hintText: l.alarmLabelHint),
          onChanged: (v) => typed = v,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l.alarmSetCta),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final label = typed.trim();
    String? ringtoneUri;
    try {
      ringtoneUri = ref.read(alertPrefsProvider).notificationSoundUri;
    } on Object {
      ringtoneUri = null;
    }
    final set = await setNativeAlarm(
      AlarmRequest(
        hour: time.hour,
        minute: time.minute,
        label: label.isEmpty ? l.alarmNoticeTitle : label,
      ),
      ringtoneUri: ringtoneUri,
    );
    messenger.showSnackBar(
      SnackBar(content: Text(set ? l.alarmSetDone(shown) : l.alarmSetFailed)),
    );
  }
}
