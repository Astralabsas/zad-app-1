/// The five pages behind the account page's rows. Each only groups rows that
/// already existed in the profile; the features behind them are unchanged.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/profile/presentation/automation_diagnostics_screen.dart';
import 'package:zad/features/profile/presentation/consumption_pattern_screen.dart';
import 'package:zad/features/profile/presentation/profile_screen.dart';
import 'package:zad/features/profile/presentation/profile_sub_screens.dart';
import 'package:zad/shared/alerts/presentation/alarm_ring_settings.dart';
import 'package:zad/shared/family_vault/application/family_vault_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/onboarding/presentation/discovery.dart';
import 'package:zad/shared/onboarding/presentation/explainer_video.dart';
import 'package:zad/shared/support/support_tools.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/world_group.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// A page of grouped rows, in the profile's frame.
class _AccountPage extends StatelessWidget {
  const new({required this.title, required this.groups});

  final String title;
  final List<Widget> groups;

  @override
  Widget build(BuildContext context) => ProfileSubPage(
    title: title,
    body: ListView(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.sm,
        ZadSpacing.gutter,
        ZadSpacing.xl,
      ),
      children: groups,
    ),
  );
}

/// One row, in the profile's colour.
Widget _row(
  ZadIconArt art,
  String title,
  String subtitle,
  VoidCallback onTap, {
  bool danger = false,
}) => ZadWorldMenuRow(
  art: art,
  color: ZadWorld.profile.color,
  title: title,
  subtitle: subtitle,
  onTap: onTap,
  danger: danger,
);

/// بياناتي: who I am, my family, my goals.
class MyDetailsPage extends ConsumerWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    void push(Widget page) =>
        Navigator.of(context)
            .push<void>(MaterialPageRoute<void>(builder: (_) => page));
    return _AccountPage(
      title: l.acctMyDetails,
      groups: <Widget>[
        ZadWorldGroup(
          title: l.profileGroupAccount,
          children: <Widget>[
            _row(
              ZadIconArt.person,
              l.prfEditProfileTitle,
              l.prfEditProfileSubtitle,
              () => push(const EditProfileScreen()),
            ),
            _row(
              ZadIconArt.family,
              l.prfFamilyTitle,
              l.prfFamilySubtitle,
              () => unawaited(showFamilyManagementScreen(context)),
            ),
          ],
        ),
        ZadWorldGroup(
          title: l.acctGroupGoals,
          children: <Widget>[
            _row(
              ZadIconArt.target,
              l.prfNewGoalTitle,
              l.prfNewGoalSubtitle,
              () => unawaited(startNewGoal(context, ref)),
            ),
            _row(
              ZadIconArt.trophy,
              l.familyToolAchievements,
              l.prfAchievementsSubtitle,
              () => unawaited(ZadScreens.showAchievementsScreen(context)),
            ),
          ],
        ),
      ],
    );
  }
}

/// الإشعارات والأذونات.
class NotificationsAccountPage extends StatelessWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return _AccountPage(
      title: l.acctNotifications,
      groups: <Widget>[
        ZadWorldGroup(
          title: l.acctGroupAlerts,
          children: <Widget>[
            _row(
              ZadIconArt.bell,
              l.prfAssistantAlertsTitle,
              l.prfAssistantAlertsSubtitle,
              () => unawaited(showAssistantAlertsScreen(context)),
            ),
            _row(
              ZadIconArt.chat,
              l.rewardsTelegram,
              l.profileTelegramSubtitle,
              () => unawaited(ZadScreens.showTelegramBotSheet(context)),
            ),
          ],
        ),
        // What Zad does on the phone itself. Each sat deep inside another
        // feature, and the owner could not find any of them (2026-12-31).
        ZadWorldGroup(
          title: l.acctGroupPhone,
          children: <Widget>[
            _row(
              ZadIconArt.bell,
              l.psSoundTitle,
              l.acctToneSub,
              () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const AlarmTonePage()),
              ),
            ),
            _row(
              ZadIconArt.shield,
              l.appChoiceTitle,
              l.acctAppsSub,
              () => unawaited(ZadScreens.showAppChoice(context)),
            ),
            if (ZadScreens.worldScreen(ZadWorld.places) case final open?)
              _row(
                ZadIconArt.target,
                l.acctPlacesTitle,
                l.acctPlacesSub,
                () => unawaited(open(context)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Zad's own alarm: on or off, its tone, and a test ring.
class AlarmTonePage extends StatelessWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context) => _AccountPage(
    title: context.l10n.psSoundTitle,
    groups: const <Widget>[AlarmRingSettings()],
  );
}

/// الخصوصية والأمان, with deleting the account two taps from the account.
class PrivacyAccountPage extends ConsumerWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return _AccountPage(
      title: l.acctPrivacy,
      groups: <Widget>[
        ZadWorldGroup(
          title: l.acctGroupKnows,
          children: <Widget>[
            // Not drawn at all for a child or in kids mode.
            if (ref.watch(privateSpaceAllowedProvider))
              _row(
                ZadIconArt.shield,
                l.psTitle,
                l.psMenuSubtitle,
                () => unawaited(ZadScreens.showPrivateSpaceScreen(context)),
              ),
            // Adults only, and only while the server switch is on.
            if (ref.watch(familyVaultAvailableProvider).value ?? false)
              _row(
                ZadIconArt.lock,
                l.vaultTitle,
                l.vaultMenuSubtitle,
                () => unawaited(ZadScreens.showFamilyVaultScreen(context)),
              ),
            _row(
              ZadIconArt.stethoscope,
              l.hcTitle,
              l.hcMenuSubtitle,
              () => unawaited(ZadScreens.showHealthContextScreen(context)),
            ),
            _row(
              ZadIconArt.idcard,
              l.brainCardMemoryTitle,
              l.prfMemorySubtitle,
              () => unawaited(ZadScreens.showMemoryScreen(context)),
            ),
            _row(
              ZadIconArt.ledger,
              l.brainCardLogTitle,
              l.prfLogSubtitle,
              () => unawaited(ZadScreens.showAgentActionLog(context)),
            ),
            _row(
              ZadIconArt.trend,
              l.patternTitle,
              l.patternMenuSubtitle,
              () => unawaited(showConsumptionPatternScreen(context)),
            ),
          ],
        ),
        ZadWorldGroup(
          title: l.acctGroupData,
          children: <Widget>[
            _row(
              ZadIconArt.shield,
              l.discPrivacyTitle,
              l.discPrivacySubtitle,
              () => unawaited(showPrivacyShield(context)),
            ),
            _row(
              ZadIconArt.download,
              l.profileExportTitle,
              l.profileExportSubtitle,
              () => unawaited(exportMyData(context, ref)),
            ),
            _row(
              ZadIconArt.trash,
              l.prfDeleteAccountTitle,
              l.prfDeleteAccountSubtitle,
              () => unawaited(deleteAccount(context, ref)),
              danger: true,
            ),
          ],
        ),
      ],
    );
  }
}

/// Opens «تعرّف على زاد».
Future<void> showKnowZad(BuildContext context) => Navigator.of(context)
    .push<void>(MaterialPageRoute<void>(builder: (_) => const KnowZadPage()));

/// تعرّف على زاد: the video and the tour. Support has its own row in حسابي.
class KnowZadPage extends ConsumerWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return _AccountPage(
      title: l.acctKnow,
      groups: <Widget>[
        ZadWorldGroup(
          title: l.acctGroupLearn,
          children: <Widget>[
            if (explainerSpeaks(Localizations.localeOf(context)))
              _row(
                ZadIconArt.clapper,
                l.tourVideo,
                l.tourVideoBody,
                () => unawaited(showExplainerVideo(context)),
              ),
            _row(
              ZadIconArt.compass,
              l.tourOpen,
              l.profileTourSubtitle,
              () => unawaited(ZadScreens.showGuidedTour(context)),
            ),
          ],
        ),
        if (ref.watch(supportToolsProvider))
          ZadWorldGroup(
            title: l.acctGroupHelp,
            children: <Widget>[
              _row(
                ZadIconArt.gear,
                l.diagTitle,
                l.diagMenuSubtitle,
                () => unawaited(showAutomationDiagnosticsScreen(context)),
              ),
            ],
          ),
      ],
    );
  }
}

/// الإعدادات: region, money, the companion, then the full settings (language,
/// home style, sounds, privacy choices).
class SettingsAccountPage extends StatelessWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return _AccountPage(
      title: l.settingsWorldTitle,
      groups: <Widget>[
        ZadWorldGroup(
          title: l.profileGroupMoney,
          children: <Widget>[
            _row(
              ZadIconArt.pin,
              l.prfRegionalTitle,
              l.prfRegionalSubtitle,
              () => unawaited(showRegionalSheet(context)),
            ),
            _row(
              ZadIconArt.coin,
              l.prfBudgetTitle,
              l.prfBudgetSubtitle,
              () => unawaited(showPaymentAndBudgetScreen(context)),
            ),
            _row(
              ZadIconArt.download,
              l.worldLabelStmt,
              l.prfStatementSubtitle,
              () => unawaited(ZadScreens.showStatementImportScreen(context)),
            ),
          ],
        ),
        ZadWorldGroup(
          title: l.acctGroupApp,
          children: <Widget>[
            _row(
              ZadIconArt.sprout,
              l.profileCompanionTitle,
              l.profileCompanionSubtitle,
              () => unawaited(ZadScreens.showCompanionStudio(context)),
            ),
            _row(
              ZadIconArt.gear,
              l.acctAllSettings,
              l.profileSettingsSubtitle,
              () => unawaited(ZadScreens.showSettingsScreen(context)),
            ),
          ],
        ),
      ],
    );
  }
}
