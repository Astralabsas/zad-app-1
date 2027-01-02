/// The one-time offer of «البسيط» (plan 5.13) for a member of 60 or more.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/home_mode/home_mode.dart';

/// The card, or nothing.
class HomeModeSuggestCard extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(homeModeSuggestProvider)) return const SizedBox.shrink();
    final l = context.l10n;
    final done = ref.read(homeModeSuggestedProvider.notifier).done;
    return Container(
      padding: const EdgeInsets.all(ZadSpacing.lg),
      decoration: BoxDecoration(
        color: ZadColors.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l.homeModeSuggestBody, style: ZadType.titleMedium),
          const SizedBox(height: ZadSpacing.md),
          Row(
            children: <Widget>[
              FilledButton(
                key: const ValueKey<String>('home-mode-try'),
                // The theme's minimum is full width, which a Row cannot
                // give: the button failed layout.
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, kZadMinTapTarget + 8),
                ),
                onPressed: () {
                  ref.read(homeModeProvider.notifier).set(HomeMode.simple);
                  done();
                },
                child: Text(l.homeModeSuggestTry),
              ),
              const SizedBox(width: ZadSpacing.md),
              TextButton(
                key: const ValueKey<String>('home-mode-no'),
                onPressed: done,
                child: Text(l.homeModeSuggestNo),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
