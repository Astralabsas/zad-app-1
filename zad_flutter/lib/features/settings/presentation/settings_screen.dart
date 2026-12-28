/// The account's settings, as the same world as حسابي: five groups —
/// money, the companion, sounds and language, ads and privacy, the account.
///
/// Four things, which is the whole list on purpose: the two numbers the
/// budget is derived from, the state of the bank channel, whether زاد may
/// alert the phone, and the way out.
/// Anything the brain infers or another screen owns is not here — a settings
/// screen that writes back everything it happens to be holding is how fields
/// get overwritten with stale values.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/l10n/language_picker.dart';
import 'package:zad/features/settings/presentation/monthly_limit_sheet.dart';
import 'package:zad/shared/ads/data/ads_sdk.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/companion/application/fourth_wall.dart';
import 'package:zad/shared/crowd/application/crowd_sharing_controller.dart';
import 'package:zad/shared/home_mode/home_mode.dart';
import 'package:zad/shared/market/application/account_locale_writer.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/seasons/season_accent_controller.dart';
import 'package:zad/shared/seasons/season_controller.dart';
import 'package:zad/shared/seasons/season_theme.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/sound/ui_sounds.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/profile_world_scene.dart';
import 'package:zad/shared/worlds/world_group.dart';
import 'package:zad/shared/worlds/world_row.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the settings screen.
Future<void> showSettingsScreen(BuildContext context) => Navigator.of(
  context,
).push<void>(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));

/// The settings screen.
class SettingsScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final view = ref.watch(settingsControllerProvider);
    final settings = view.settings;
    final color = ZadWorld.profile.color;
    final market = marketFor(settings?.country);
    final tier = ref.watch(
      attemptsBalanceProvider.select((v) => v.asData?.value?.tier),
    );
    final paid = tier == 'starter' || tier == 'plus' || tier == 'pro';
    final plan = switch (tier) {
      'starter' => l.profilePlanBasic,
      'plus' => l.profilePlanPlus,
      'pro' => l.profilePlanUltra,
      _ => null,
    };
    final cur = currencyLabel(
      settings?.currency ?? '',
      arabic: l.localeName.startsWith('ar'),
    );
    // What is left, as the sheet behind the row opens on — not the figure the
    // cycle started with.
    final remaining = ref.watch(
      budgetControllerProvider.select((v) => v.snapshot?.remaining),
    );
    final limit = switch (remaining ?? settings?.monthlyLimit) {
      final double v when remaining != null || v > 0 =>
        '${_money(v)} $cur'.trim(),
      // Not "0". A zero would be a figure, and nobody gave us one — the same
      // distinction the balance card makes when `remaining` comes back null.
      _ => context.l10n.settingsLimitUnset,
    };

    return Scaffold(
      backgroundColor: ZadColors.canvasMid,
      body: SafeArea(
        bottom: false,
        child: ZadWorldScaffold(
          world: ZadWorld.profile,
          title: l.settingsWorldTitle,
          stateLine: <String>[
            ?market == null ? null : l.marketName(market.country),
            limit,
          ].join(' · '),
          scene: (loop) => ProfileWorldScene(loop, plan: paid ? plan : null),
          zado: ZadWorldZado(
            left: 140,
            state: paid ? CompanionState.celebrating : CompanionState.happy,
          ),
          onRefresh: () => ref
              .read(settingsControllerProvider.notifier)
              .refresh(force: true),
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZadSpacing.gutter,
              ),
              sliver: SliverList.list(
                children: <Widget>[
                  if (view.hasUnsentChanges) ...<Widget>[
                    const _UnsentBanner(),
                    const SizedBox(height: ZadSpacing.lg),
                  ],

                  ZadWorldGroup(
                    title: l.settingsGroupMoney,
                    children: <Widget>[
                      ZadWorldMenuRow(
                        art: ZadIconArt.coin,
                        color: color,
                        title: context.l10n.financesEditBalance,
                        subtitle: limit,
                        onTap: () => showMonthlyLimitSheet(context),
                      ),
                      ZadWorldMenuRow(
                        art: ZadIconArt.calendar,
                        color: color,
                        title: context.l10n.settingsSalaryDayTitle,
                        subtitle: _cycleDescription(
                          context.l10n,
                          settings?.cycleStartDay,
                        ),
                        onTap: () => _pickCycleDay(context, ref),
                      ),
                      const _BankChannelRows(),
                    ],
                  ),

                  ZadWorldGroup(
                    title: l.settingsGroupAccount,
                    children: <Widget>[
                      const _LanguageRows(),
                      ZadWorldMenuRow(
                        key: const ValueKey<String>('time-zone-row'),
                        art: ZadIconArt.alarm,
                        color: color,
                        title: l.settingsTimeZoneTitle,
                        subtitle:
                            ref.watch(
                              settingsControllerProvider.select(
                                (v) => v.settings?.timezone,
                              ),
                            ) ??
                            l.settingsTimeZoneDefault,
                        onTap: () => _pickTimeZone(context, ref),
                      ),
                      _SwitchRow(
                        key: const ValueKey<String>('home-mode-simple'),
                        art: ZadIconArt.house,
                        color: color,
                        title: l.homeModeSimple,
                        body: l.homeModeBody,
                        value: ref.watch(homeModeProvider) == HomeMode.simple,
                        onChanged: (on) {
                          ref
                              .read(homeModeProvider.notifier)
                              .set(on ? HomeMode.simple : HomeMode.current);
                          ref.read(homeModeSuggestedProvider.notifier).done();
                        },
                      ),
                      ListTile(
                        key: const ValueKey<String>('zad-look'),
                        leading: _tile(ZadIconArt.palette, color),
                        title: Text(l.zadLookTitle),
                      ),
                      for (final (look, name) in <(ZadLook, String)>[
                        (ZadLook.calm, l.zadLookCalm),
                        (ZadLook.luxe, l.zadLookLuxe),
                        (ZadLook.living, l.zadLookLiving),
                      ])
                        ListTile(
                          key: ValueKey<String>('zad-look-${look.name}'),
                          title: Text(name),
                          trailing: ref.watch(zadLookProvider) == look
                              ? const Icon(Icons.check)
                              : null,
                          onTap: () =>
                              ref.read(zadLookProvider.notifier).set(look),
                        ),
                      _SwitchRow(
                        key: const ValueKey<String>('auto-accent'),
                        art: ZadIconArt.palette,
                        color: color,
                        title: l.settingsAutoAccentTitle,
                        body: l.settingsAutoAccentBody,
                        value: ref.watch(autoAccentProvider),
                        onChanged: (on) => ref
                            .read(autoAccentProvider.notifier)
                            .set(enabled: on),
                      ),
                      _SwitchRow(
                        key: const ValueKey<String>('season-look'),
                        art: ZadIconArt.sun,
                        color: color,
                        title: l.settingsSeasonTitle,
                        body: l.settingsSeasonBody,
                        value: ref.watch(
                          seasonPrefsProvider.select((p) => p.enabled),
                        ),
                        onChanged: (on) => ref
                            .read(seasonPrefsProvider.notifier)
                            .setEnabled(enabled: on),
                      ),
                      if (ref.watch(
                        seasonPrefsProvider.select((p) => p.enabled),
                      ))
                        for (final s in ZadSeason.yearEnd)
                          CheckboxListTile(
                            key: ValueKey<String>('season-${s.name}'),
                            title: Text(
                              s == ZadSeason.christmas
                                  ? l.settingsSeasonChristmas
                                  : l.settingsSeasonNewYear,
                            ),
                            value: ref.watch(
                              seasonPrefsProvider.select(
                                (p) => p.chosen.contains(s),
                              ),
                            ),
                            onChanged: (on) => ref
                                .read(seasonPrefsProvider.notifier)
                                .setChosen(s, on: on ?? false),
                          ),
                      if (ref.watch(
                        seasonPrefsProvider.select((p) => p.enabled),
                      ))
                        CheckboxListTile(
                          key: const ValueKey<String>('season-country'),
                          title: Text(l.settingsSeasonCountry),
                          value: ref.watch(
                            seasonPrefsProvider.select(
                              (p) => p.countryOccasions,
                            ),
                          ),
                          onChanged: (on) => ref
                              .read(seasonPrefsProvider.notifier)
                              .setCountryOccasions(on: on ?? false),
                        ),
                    ],
                  ),

                  ZadWorldGroup(
                    title: l.settingsGroupCompanion,
                    children: <Widget>[
                      _SwitchRow(
                        key: const ValueKey<String>('pet-calls'),
                        art: ZadIconArt.sprout,
                        color: color,
                        title: l.settingsPetCallsTitle,
                        body: l.settingsPetCallsBody,
                        value: ref.watch(
                          settingsControllerProvider.select(
                            (v) => v.settings?.petCallsEnabled ?? true,
                          ),
                        ),
                        onChanged: (on) => unawaited(
                          ref
                              .read(settingsControllerProvider.notifier)
                              .setPetCallsEnabled(on: on),
                        ),
                      ),
                      _SwitchRow(
                        key: const ValueKey<String>('fourth-wall'),
                        art: ZadIconArt.sprout,
                        color: color,
                        title: l.settingsFourthWallTitle,
                        body: l.settingsFourthWallBody,
                        value: ref.watch(fourthWallEnabledProvider),
                        onChanged: (on) => ref
                            .read(fourthWallEnabledProvider.notifier)
                            .set(enabled: on),
                      ),
                      _SwitchRow(
                        key: const ValueKey<String>('ui-sounds'),
                        art: ZadIconArt.mic,
                        color: color,
                        title: context.l10n.settingsUiSoundsTitle,
                        body: context.l10n.settingsUiSoundsSubtitle,
                        value: ref.watch(uiSoundsProvider),
                        onChanged: (on) => ref
                            .read(uiSoundsProvider.notifier)
                            .setEnabled(on: on),
                      ),
                      _SwitchRow(
                        key: const ValueKey<String>('prayer-mode'),
                        art: ZadIconArt.mosque,
                        color: color,
                        title: l.settingsPrayerModeTitle,
                        body: l.settingsPrayerModeBody,
                        value: ref.watch(
                          settingsControllerProvider.select(
                            (v) => v.settings?.prayerMode ?? false,
                          ),
                        ),
                        onChanged: (on) => unawaited(
                          ref
                              .read(settingsControllerProvider.notifier)
                              .setPrayerMode(on: on),
                        ),
                      ),
                    ],
                  ),
                  // Alerts from زاد: their own sections, owned by the alerts
                  // and places features.
                  ZadSlots.alertsSettingsSection(),
                  const SizedBox(height: ZadSpacing.lg),
                  ZadSlots.streetAlertsSection(),
                  const SizedBox(height: ZadSpacing.md),
                  ZadSlots.keepAliveGuide(),
                  const SizedBox(height: ZadSpacing.lg),

                  ZadWorldGroup(
                    title: l.settingsGroupSounds,
                    children: <Widget>[
                      ZadWorldMenuRow(
                        art: ZadIconArt.bell,
                        color: color,
                        title: l.notifReadsSwitchesTitle,
                        subtitle: l.notifReadsPrivacy,
                        onTap: () => unawaited(
                          ZadScreens.showNotificationReadsSwitches(context),
                        ),
                      ),
                      ZadWorldMenuRow(
                        art: ZadIconArt.bell,
                        color: color,
                        title: l.notifReadsTodayTitle,
                        subtitle: l.notifReadsExplain,
                        onTap: () => unawaited(
                          ZadScreens.showNotificationReadsToday(context),
                        ),
                      ),
                      _SwitchRow(
                        key: const ValueKey<String>('food-pattern'),
                        art: ZadIconArt.pot,
                        color: color,
                        title: l.settingsFoodPatternTitle,
                        body: l.settingsFoodPatternBody,
                        value: ref.watch(
                          settingsControllerProvider.select(
                            (v) => v.settings?.foodPatternEnabled ?? false,
                          ),
                        ),
                        onChanged: (on) => unawaited(
                          ref
                              .read(settingsControllerProvider.notifier)
                              .setFoodPatternEnabled(on: on),
                        ),
                      ),
                      ZadWorldMenuRow(
                        art: ZadIconArt.brain,
                        color: color,
                        title: l.learnedTitle,
                        subtitle: l.learnedSettingsBody,
                        onTap: () =>
                            unawaited(ZadScreens.showWhatILearned(context)),
                      ),
                      ZadWorldMenuRow(
                        key: const ValueKey<String>('brain-health'),
                        art: ZadIconArt.brain,
                        color: color,
                        title: l.bhTitle,
                        subtitle: l.settingsBrainHealthSubtitle,
                        onTap: () =>
                            unawaited(ZadScreens.showBrainHealth(context)),
                      ),
                      ZadWorldMenuRow(
                        art: ZadIconArt.shield,
                        color: color,
                        title: l.guardEventsTitle,
                        subtitle: l.settingsGuardEventsSubtitle,
                        onTap: () =>
                            unawaited(ZadScreens.showGuardEvents(context)),
                      ),
                    ],
                  ),

                  ZadWorldGroup(
                    title: l.settingsGroupPrivacy,
                    children: <Widget>[
                      _SwitchRow(
                        key: const ValueKey<String>('crowd-sharing'),
                        art: ZadIconArt.shield,
                        color: color,
                        title: l.crowdSharingTitle,
                        body: l.crowdSharingBody,
                        // The server's value, and nothing until it has
                        // answered: a switch that shows "off" before the
                        // truth is known would be a lie in the other direction.
                        value: ref.watch(
                          crowdSharingControllerProvider.select(
                            (s) => s.sharing ?? false,
                          ),
                        ),
                        onChanged:
                            ref.watch(
                              crowdSharingControllerProvider.select(
                                (s) => s.sharing == null || s.saving,
                              ),
                            )
                            ? null
                            : (on) =>
                                  unawaited(_setCrowdSharing(context, ref, on)),
                      ),
                      ZadWorldMenuRow(
                        art: ZadIconArt.noads,
                        color: color,
                        title: l.settingsAdsTitle,
                        subtitle: l.settingsAdsBody,
                        onTap: () => unawaited(_adsChoices(context)),
                      ),
                      ZadWorldMenuRow(
                        art: ZadIconArt.shield,
                        color: color,
                        title: l.settingsTermsTitle,
                        subtitle: l.settingsTermsBody,
                        onTap: () =>
                            unawaited(ZadScreens.showTermsScreen(context)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _tile(ZadIconArt art, Color color) =>
      ZadWorldTile(color: color, child: ZadArt.icon(art, size: 26));

  /// Google's privacy-choices form, where the region owes one.
  static Future<void> _adsChoices(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final none = context.l10n.settingsAdsUnavailable;
    if (!await AdsSdk.showPrivacyOptions()) {
      messenger?.showSnackBar(SnackBar(content: Text(none)));
    }
  }

  /// Stores the crowd-sharing choice. When the server did not keep it, the
  /// switch stays where the server left it and the customer is told why.
  static Future<void> _setCrowdSharing(
    BuildContext context,
    WidgetRef ref,
    bool on,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = context.l10n.crowdSharingSaveFailed;
    final kept = await ref
        .read(crowdSharingControllerProvider.notifier)
        .setSharing(on: on);
    if (!kept) messenger?.showSnackBar(SnackBar(content: Text(failed)));
  }

  /// What the cycle currently does, in words rather than a bare number.
  ///
  /// Null is a working state, not a blank: both clients fall back to the
  /// calendar month when `cycle_start_day` is unset, so the row says that
  /// instead of looking like a field somebody forgot to fill in.
  static String _cycleDescription(ZadL10n l, int? day) =>
      day == null ? l.settingsCalendarUnset : l.settingsDayOfMonth(day);

  /// The zones offered. The phone's own zone is suggested, never applied
  /// silently (the account's zone is deliberately not the device's).
  static const List<String> _zones = <String>[
    'Africa/Cairo',
    'Asia/Riyadh',
    'Asia/Dubai',
    'Asia/Kuwait',
    'Asia/Qatar',
    'Asia/Baghdad',
    'Europe/Istanbul',
    'Europe/London',
    'Europe/Berlin',
    'America/New_York',
    'America/Chicago',
    'America/Los_Angeles',
    'America/Toronto',
  ];

  static Future<void> _pickTimeZone(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final device = DateTime.now().timeZoneName;
    final current = ref.read(accountTimeZoneProvider);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l.settingsTimeZoneTitle),
        children: <Widget>[
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, ''),
            child: Text(l.settingsTimeZoneDefaultOption),
          ),
          for (final z in _zones)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, z),
              child: Text(z == current ? '$z  ✓' : z),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l.settingsTimeZoneDeviceNow(device)),
          ),
        ],
      ),
    );
    if (choice == null) return;
    await saveAccountTimeZone(
      ref.read(supabaseClientProvider),
      choice.isEmpty ? null : choice,
    );
    await ref.read(settingsControllerProvider.notifier).refresh(force: true);
  }

  static Future<void> _pickCycleDay(BuildContext context, WidgetRef ref) async {
    final current = ref
        .read(settingsControllerProvider)
        .settings
        ?.cycleStartDay;
    final choice = await showDialog<_CycleChoice>(
      context: context,
      builder: (_) => _CycleDayDialog(current: current),
    );
    if (choice == null) return;
    await ref
        .read(settingsControllerProvider.notifier)
        .setCycleStartDay(choice.day);
  }
}

/// A switch with its explanation under it over the full width of the card:
/// beside the switch the words had a third of a small phone.
class _SwitchRow extends StatelessWidget {
  const new({
    required this.art,
    required this.color,
    required this.title,
    required this.body,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final ZadIconArt art;
  final Color color;
  final String title;
  final String body;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    // The words flip the switch too, not only the row above them.
    child: InkWell(
      onTap: switch (onChanged) {
        final change? => () => change(!value),
        null => null,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SwitchListTile(
            secondary: SettingsScreen._tile(art, color),
            title: Text(title),
            value: value,
            onChanged: onChanged,
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
            child: Text(
              body,
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            ),
          ),
        ],
      ),
    ),
  );
}

/// اللغة (ZAD_PLAN ٦.١): the phone's, or one picked by name.
class _LanguageRows extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final choice = ref.watch(appLanguageProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
          child: Text(l10n.settingsLanguageSection, style: ZadType.titleSmall),
        ),
        // Chips, not segments: four names do not fit one row on a phone.
        Wrap(
          key: const ValueKey<String>('app-language'),
          spacing: ZadSpacing.sm,
          children: <Widget>[
            for (final MapEntry(:key, :value) in <AppLanguage, String>{
              AppLanguage.system: l10n.languageSystem,
              ...languageNames(l10n),
            }.entries)
              ChoiceChip(
                label: Text(value),
                selected: choice == key,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) =>
                    ref.read(appLanguageProvider.notifier).choose(key),
              ),
          ],
        ),
      ],
    );
  }
}

/// Says that something typed here has not reached the server.
class _UnsentBanner extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      settingsControllerProvider.select((v) => v.queuedWrites),
    );

    return ZadCard(
      color: ZadColors.mint50,
      child: Row(
        children: <Widget>[
          const Icon(ZadIcons.pending, size: 20, color: ZadColors.green700),
          const SizedBox(width: ZadSpacing.md),
          Expanded(
            child: Text(
              count == 1
                  ? context.l10n.settingsPendingOne
                  : context.l10n.settingsPendingMany(count),
              style: ZadType.bodySmall.copyWith(color: ZadColors.slate),
            ),
          ),
        ],
      ),
    );
  }
}

/// The bank channel's permission, and the one control that changes it.
class _BankChannelRows extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bankAccessControllerProvider);
    final controller = ref.read(bankAccessControllerProvider.notifier);

    final (icon, accent, status) = switch (state.health) {
      BankAccessHealth.notGranted => (
        ZadIcons.pending,
        ZadColors.mustardOchre,
        context.l10n.settingsBankNotGranted,
      ),
      BankAccessHealth.grantedButSilent => (
        ZadIcons.synced,
        ZadColors.green600,
        context.l10n.bankWaitingFirst,
      ),
      BankAccessHealth.stalled => (
        ZadIcons.failed,
        ZadColors.terracottaRust,
        context.l10n.settingsBankStalled,
      ),
      BankAccessHealth.flowing => (
        ZadIcons.synced,
        ZadColors.green600,
        context.l10n.settingsBankFlowing,
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ZadWorldRow(
          leading: ZadWorldTile(
            color: accent,
            child: Icon(icon, color: accent, size: 24),
          ),
          title: context.l10n.settingsNotificationsTitle,
          subtitle: status,
          trailing: state.checking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : IconButton(
                  onPressed: controller.refresh,
                  icon: const Icon(ZadIcons.retry),
                  tooltip: context.l10n.settingsCheckAgain,
                  style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
                ),
        ),
        const SizedBox(height: ZadSpacing.sm),
        Text(
          // The reassurance belongs next to the button, not in a help page:
          // this is the permission a customer is most likely to refuse, and
          // the reason is usually that it sounds like more than it is.
          context.l10n.settingsBankReassure,
          style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
        ),
        // Waiting for the first message is not something to go and fix.
        if (state.health != BankAccessHealth.grantedButSilent) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          // Always offered, even when the channel is flowing: the system screen
          // is also where the customer goes to turn it *off*, and a settings
          // screen that hides that is making the decision for them.
          FilledButton(
            onPressed: state.granted
                ? controller.openSettings
                : () => unawaited(ZadScreens.showBankAccessGuide(context)),
            child: Text(
              state.granted
                  ? context.l10n.settingsOpenSystemSettings
                  : context.l10n.settingsEnableStepByStep,
            ),
          ),
        ],
      ],
    );
  }
}

/// What the day dialog returns. A class rather than a bare `int?`, because
/// null is a real answer here — "back to the calendar month" — and it has to
/// be distinguishable from a dismissed dialog.
class _CycleChoice {
  const new(this.day);

  final int? day;
}

class _CycleDayDialog extends StatelessWidget {
  const new({required this.current});

  final int? current;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.settingsSalaryDayPrompt),
    content: SizedBox(
      width: double.maxFinite,
      // RadioGroup owns the selection and the callback; the tiles only carry
      // their own value. That is the shape `RadioListTile` wants since its
      // `groupValue`/`onChanged` were deprecated.
      child: RadioGroup<int?>(
        groupValue: current,
        onChanged: (value) => Navigator.of(context).pop(_CycleChoice(value)),
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
              child: Text(
                context.l10n.settingsCycleExplainer,
                style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
              ),
            ),
            RadioListTile<int?>(
              value: null,
              title: Text(context.l10n.settingsFromMonthStart),
            ),
            for (var day = 1; day <= 31; day++)
              RadioListTile<int?>(
                value: day,
                title: Text(context.l10n.settingsDayN(day)),
                // A cycle anchored past the 28th is clamped to the month's
                // real length by `periodPayday`, on both clients. Said here so
                // the choice is not a surprise in February.
                subtitle: day > 28
                    ? Text(
                        context.l10n.settingsShortMonthNote,
                        style: ZadType.labelSmall.copyWith(
                          color: ZadColors.inkMuted,
                        ),
                      )
                    : null,
              ),
          ],
        ),
      ),
    ),
    actions: <Widget>[
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.l10n.commonCancel),
      ),
    ],
  );
}

String _money(double amount) => NumberFormat('#,##0.##', 'en').format(amount);
