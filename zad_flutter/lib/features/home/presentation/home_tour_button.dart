/// A small «جولة» button at the foot of Home that replays the guided tour
/// (plan 5.6), and, in Arabic, the explainer video next to it (5.7). Nothing
/// in kids mode or when the tour is switched off.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/tour_flag.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/onboarding/presentation/explainer_video.dart';

/// The button, or nothing.
class HomeTourButton extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!kTourEnabled || ref.watch(kidsModeActiveProvider)) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Wrap(
        children: <Widget>[
          TextButton.icon(
            key: const ValueKey<String>('home-tour'),
            onPressed: () => unawaited(ZadScreens.showGuidedTour(context)),
            icon: const Icon(Icons.explore_outlined),
            label: Text(context.l10n.homeTourButton),
          ),
          if (explainerSpeaks(Localizations.localeOf(context)))
            TextButton.icon(
              key: const ValueKey<String>('home-video'),
              onPressed: () => unawaited(showExplainerVideo(context)),
              icon: const Icon(Icons.play_circle_outline),
              label: Text(context.l10n.tourVideo),
            ),
        ],
      ),
    );
  }
}
