/// «Urgent alerts while I sleep»: an opt-in, off by default, under the sleep
/// settings.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/profile/presentation/profile_sub_screens.dart';
import 'package:zad/shared/sleep/data/urgent_relay_remote.dart';

/// The switch. Draws nothing until the server offers it to this account.
class UrgentRelaySwitch extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setting = ref.watch(urgentRelayProvider).value;
    if (setting == null || !setting.eligible) return const SizedBox.shrink();
    final l = context.l10n;
    return AlertSwitchItem(
      title: l.urgentRelayTitle,
      desc: l.urgentRelayNote,
      checked: setting.on,
      onChanged: (on) async {
        final messenger = ScaffoldMessenger.of(context);
        final failed = l.urgentRelayFailed;
        try {
          await ref.read(urgentRelayRemoteProvider).set(on: on);
        } on Object {
          messenger.showSnackBar(SnackBar(content: Text(failed)));
        }
        if (context.mounted) ref.invalidate(urgentRelayProvider);
      },
    );
  }
}
