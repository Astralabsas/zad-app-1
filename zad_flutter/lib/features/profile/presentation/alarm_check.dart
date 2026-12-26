/// «جرّب المنبّه»: what stops the alarm on this phone, and a real ring.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';

/// The exact-alarm permission while it is missing, and the test button.
class AlarmCheck extends ConsumerStatefulWidget {
  /// Creates the block.
  const new({super.key});

  @override
  ConsumerState<AlarmCheck> createState() => _AlarmCheckState();
}

class _AlarmCheckState extends ConsumerState<AlarmCheck>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the system page: the permission may have changed.
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(exactAlarmGrantedProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final exact = ref.watch(exactAlarmGrantedProvider).value ?? true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (!exact)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.alarm_on_outlined),
            title: Text(l.permExactAlarmsTitle),
            subtitle: Text(l.permExactAlarmsWhy),
            trailing: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: () =>
                  unawaited(ref.read(localRemindersProvider).requestExact()),
              child: Text(l.permEnable),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => unawaited(_test()),
          icon: const Icon(Icons.alarm),
          label: Text(l.alarmTestCta),
        ),
      ],
    );
  }

  Future<void> _test() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    var rings = false;
    try {
      rings = await ref.read(localRemindersProvider).ringTest();
    } on Object catch (e) {
      debugPrint('alarm test failed: $e');
    }
    // At zero the ring is real and nobody hears it.
    final muted = rings && await alarmVolume() == 0;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          muted
              ? l.alarmTestMuted
              : rings
              ? l.alarmTestSoon
              : l.alarmTestBlocked,
        ),
      ),
    );
  }
}
