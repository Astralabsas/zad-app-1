/// The first screen, and the one that has to be instant.
///
/// It draws whatever is already on the device in its first frame and asks the
/// server afterwards: «النهارده» (`TodayPage`), or `SimpleHome` for a child,
/// an elder, and whoever picked «البسيط».
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/domain/day_phase.dart';
import 'package:zad/features/home/presentation/home_glance_card.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/features/home/presentation/simple_home.dart';
import 'package:zad/features/home/presentation/today_page.dart';
import 'package:zad/shared/brain/data/home_signals_controller.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/companion/application/go_bubble.dart';
import 'package:zad/shared/family/domain/home_style.dart';
import 'package:zad/shared/home_mode/home_mode.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/profile/application/call_name.dart';

/// Picks the home for whoever is signed in, and greets them by the hour.
class HomeScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({this.onOpenVoice, this.onOpenCamera, super.key});

  /// Talk to زاد (the shell opens the mic).
  final VoidCallback? onOpenVoice;

  /// The camera's list of choices.
  final VoidCallback? onOpenCamera;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final phase = homeDayPhaseNow(ref);
    final name = ref.watch(customerCallNameProvider)?.trim() ?? '';
    final named = name.isNotEmpty;

    // A child or an elder: one card and the voice, nothing to type.
    if (ref.watch(homeStyleProvider) == HomeStyle.simple) {
      return SimpleHome(onOpenVoice: onOpenVoice, name: name);
    }

    final mode = ref.watch(homeModeProvider);
    void selectMode(HomeMode next) {
      ref.read(homeModeProvider.notifier).set(next);
      ref.read(homeModeSuggestedProvider.notifier).done();
    }

    // «شكل زاد» (5.13): big icons, the top four sections, voice first.
    if (mode == HomeMode.simple) {
      final topSections = topSectionsByOpens(
        zadHomeSections,
        (s) => s.id,
        ref.watch(screenOpensProvider),
      );
      return SimpleHome(
        onOpenVoice: onOpenVoice,
        name: name,
        mode: mode,
        onModeChanged: selectMode,
        glance: const HomeGlanceCard(),
        actions: <SimpleAction>[
          for (final s in topSections)
            SimpleAction(icon: s.icon, label: s.label(l10n), onTap: s.open),
        ],
      );
    }

    final greeting = switch (phase) {
      HomeDayPhase.dawn =>
        named ? l10n.homeGreetDawn(name) : l10n.homeGreetDawnAnon,
      HomeDayPhase.morning =>
        named ? l10n.homeGreetMorning(name) : l10n.homeGreetMorningAnon,
      HomeDayPhase.noon =>
        named ? l10n.homeGreetNoon(name) : l10n.homeGreetNoonAnon,
      HomeDayPhase.evening =>
        named ? l10n.homeGreetEvening(name) : l10n.homeGreetEveningAnon,
      HomeDayPhase.night =>
        named ? l10n.homeGreetNight(name) : l10n.homeGreetNightAnon,
    };
    // force: the cooldown exists to stop *automatic* refetching on every
    // re-entry. A user who pulled the screen down asked for it, and being
    // told "not yet" would just make them pull again.
    Future<void> refresh() async {
      // «حالة البيت» too (ZAD_PLAN ٦.٤): the brief's server lines.
      unawaited(
        ref.read(homeSignalsControllerProvider.notifier).refresh(force: true),
      );
      await ref.read(budgetControllerProvider.notifier).refresh(force: true);
    }

    return TodayPage(
      greeting: greeting,
      pose: phase.pose,
      onZadoTap: () => onOpenVoice?.call(),
      onCamera: onOpenCamera,
      onRefresh: refresh,
    );
  }
}

/// The part of the day it is in the **account's** market zone, never the
/// device's (a customer in Cairo travelling through Dubai still wakes to
/// Cairo's morning).
HomeDayPhase homeDayPhaseNow(WidgetRef ref) {
  final now = ref.read(nowProvider)().toUtc();
  try {
    final zone = tz.getLocation(ref.watch(accountTimeZoneProvider));
    return homeDayPhaseOf(tz.TZDateTime.from(now, zone).hour);
  } on Object {
    // The SQL's own fallback zone (Africa/Cairo), as a fixed offset.
    return homeDayPhaseOf(now.add(const Duration(hours: 2)).hour);
  }
}
