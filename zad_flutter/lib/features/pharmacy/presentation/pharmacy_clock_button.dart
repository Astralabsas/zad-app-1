/// «حطّه في ساعة الموبايل»: a medicine's dose times as daily alarms in the
/// phone's own clock app, for a phone that holds back Zad's reminders.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/alerts/data/native_alarm.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';

/// Sets one daily alarm per dose time, after saying what will be set. Shows
/// nothing off Android, where [setNativeAlarm] cannot do anything.
class PharmacyClockButton extends StatelessWidget {
  /// Creates the button.
  const new({required this.medicine, super.key});

  /// The medicine whose times are set.
  final Medicine medicine;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      onPressed: () => unawaited(_set(context)),
      style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
      icon: const Icon(Icons.alarm_add, size: 18),
      label: Text(context.l10n.phClockCta),
    );
  }

  Future<void> _set(BuildContext context) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final times = medicine.doseTimes.map((t) => t.wireName).join(' · ');
    String? ringtoneUri;
    try {
      ringtoneUri = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(alertPrefsProvider).notificationSoundUri;
    } on Object {
      ringtoneUri = null;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(medicine.name),
        content: Text(l.phClockBody(times)),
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
    var all = true;
    for (final t in medicine.doseTimes) {
      final set = await setNativeAlarm(
        AlarmRequest(
          hour: t.hour,
          minute: t.minute,
          label: medicine.name,
          days: const <int>[1, 2, 3, 4, 5, 6, 7],
        ),
        ringtoneUri: ringtoneUri,
      );
      all = all && set;
    }
    messenger.showSnackBar(
      SnackBar(content: Text(all ? l.phClockDone : l.alarmSetFailed)),
    );
  }
}
