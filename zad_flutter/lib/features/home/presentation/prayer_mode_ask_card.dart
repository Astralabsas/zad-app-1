/// The one-time, gentle offer of prayer mode (plan 4.20): asked once, and
/// "not now" is an answer too, so it never comes back on its own.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';

/// The card, or nothing: only for a loaded account that was never asked.
class PrayerModeAskCard extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(
      settingsControllerProvider.select((v) => v.settings),
    );
    if (settings == null || settings.prayerMode != null) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    void answer({required bool on}) => unawaited(
      ref.read(settingsControllerProvider.notifier).setPrayerMode(on: on),
    );
    return Container(
      padding: const EdgeInsets.all(ZadSpacing.lg),
      decoration: BoxDecoration(
        color: ZadColors.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l.prayerModeAskBody, style: ZadType.titleMedium),
          const SizedBox(height: ZadSpacing.md),
          Row(
            children: <Widget>[
              // Theme buttons have infinite min width: Row needs Expanded.
              Expanded(
                child: FilledButton(
                  key: const ValueKey<String>('prayer-mode-yes'),
                  onPressed: () => answer(on: true),
                  child: Text(l.prayerModeAskYes),
                ),
              ),
              const SizedBox(width: ZadSpacing.md),
              Expanded(
                child: TextButton(
                  key: const ValueKey<String>('prayer-mode-no'),
                  onPressed: () => answer(on: false),
                  child: Text(l.prayerModeAskNo),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
