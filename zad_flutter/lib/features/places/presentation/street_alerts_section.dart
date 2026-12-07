/// The settings row for street alerts, and the sheet that says why they need
/// "Allow all the time" before Android asks.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/places/application/street_alerts_controller.dart';
import 'package:zad/shared/alerts/application/notification_access.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/places/presentation/location_disclosure.dart';
import 'package:zad/shared/worlds/art/art.dart';

/// Turns street alerts on: why first, then the controller and its location
/// disclosures. False when the customer agreed and Android or the phone's
/// position still would not have it.
Future<bool> turnOnStreetAlerts(BuildContext context, WidgetRef ref) async {
  final controller = ref.read(streetAlertsControllerProvider.notifier);
  final agreed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(ZadRadii.sheet)),
    ),
    builder: (_) => const _WhySheet(),
  );
  if (!(agreed ?? false)) return true;
  await controller.turnOn(
    consent: (use) async =>
        context.mounted && await discloseLocation(context, use),
  );
  if (!context.mounted) return true;
  return switch (ref.read(streetAlertsControllerProvider).status) {
    StreetAlertsStatus.needsAlways ||
    StreetAlertsStatus.needsLocation ||
    StreetAlertsStatus.noFix ||
    StreetAlertsStatus.failed => false,
    _ => true,
  };
}

/// Turns them off.
Future<void> turnOffStreetAlerts(WidgetRef ref) =>
    ref.read(streetAlertsControllerProvider.notifier).turnOff();

/// Street alerts: on, off, and what is missing when it is on but cannot work.
class StreetAlertsSection extends ConsumerStatefulWidget {
  /// Creates the section.
  const new({super.key});

  @override
  ConsumerState<StreetAlertsSection> createState() =>
      _StreetAlertsSectionState();
}

class _StreetAlertsSectionState extends ConsumerState<StreetAlertsSection>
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

  // Back from the system page where "all the time" or notifications are
  // chosen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(streetAlertsControllerProvider.notifier).reload());
      unawaited(ref.read(refreshNotificationStandProvider)());
    }
  }

  Future<void> _toggleCommute(bool on) async {
    final notifier = ref.read(streetAlertsControllerProvider.notifier);
    if (on) {
      final yes = await showModalBottomSheet<bool>(
        context: context,
        builder: (_) => const _CommuteConsent(),
      );
      if (yes != true) return;
    }
    await notifier.setCommute(on: on);
  }

  Future<bool> _consent(LocationUse use) async =>
      mounted && await discloseLocation(context, use);

  Future<void> _toggle(bool on) async =>
      on ? await turnOnStreetAlerts(context, ref) : turnOffStreetAlerts(ref);

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(streetAlertsControllerProvider);
    if (view.status == StreetAlertsStatus.unavailable) {
      return const SizedBox.shrink();
    }
    final on =
        view.status == StreetAlertsStatus.on ||
        view.status == StreetAlertsStatus.needsAlways;
    // A shop alert is only ever a notification: without the permission the
    // fences fire and nothing is seen. Outings are still recorded.
    final stand = ref.watch(notificationStandProvider);
    final muted =
        view.status == StreetAlertsStatus.on &&
        (stand == NotificationStand.denied ||
            stand == NotificationStand.blocked);
    final (status, fix) = switch (view.status) {
      StreetAlertsStatus.on when muted => (
        context.l10n.placesNeedNotifications,
        context.l10n.placesAllowNotifications,
      ),
      StreetAlertsStatus.on => (
        view.homeLearned
            ? 'شغّالة — زاد عارف بيتك وهيفكّرك عند المحلات'
            : 'شغّالة — زاد بيتعلّم مكان بيتك في ليلتين',
        null,
      ),
      StreetAlertsStatus.needsAlways => (
        'محتاجة «السماح طول الوقت» عشان تشتغل والتطبيق مقفول',
        'افتح الإعدادات',
      ),
      StreetAlertsStatus.needsLocation => (
        'الموقع مقفول أو مرفوض على الموبايل',
        'افتح الإعدادات',
      ),
      StreetAlertsStatus.noFix => (
        'ماقدرناش نعرف مكانك دلوقتي — جرّب تاني برّه',
        null,
      ),
      StreetAlertsStatus.failed => (
        'أندرويد رفض تسجيل المحلات — جرّب تاني',
        null,
      ),
      _ => ('زاد يفكّرك بنواقصك لما تعدّي جنب ماركت أو صيدلية', null),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(
            right: ZadSpacing.xs,
            bottom: ZadSpacing.sm,
          ),
          child: Text(
            'وانت في الشارع',
            style: ZadType.labelLarge.copyWith(color: ZadColors.inkMuted),
          ),
        ),
        ZadCard(
          padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
          // The switches are ListTiles: they paint their ink on the nearest
          // Material, which must sit inside the card's filled box.
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  secondary: Icon(
                    ZadIcons.location,
                    color: on ? ZadColors.green600 : ZadColors.inkMuted,
                  ),
                  title: const Text('تنبيهات قرب المحلات'),
                  subtitle: Text(
                    status,
                    style: ZadType.bodySmall.copyWith(
                      color: ZadColors.inkMuted,
                    ),
                  ),
                  value: on,
                  onChanged:
                      view.busy || view.status == StreetAlertsStatus.unknown
                      ? null
                      : (v) => unawaited(_toggle(v)),
                ),
                if (on)
                  SwitchListTile(
                    key: const ValueKey<String>('commute'),
                    secondary: Icon(
                      ZadIcons.home,
                      color: view.commuteOn
                          ? ZadColors.green600
                          : ZadColors.inkMuted,
                    ),
                    title: Text(context.l10n.commuteTitle),
                    subtitle: Text(
                      context.l10n.commuteBody,
                      style: ZadType.bodySmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                    value: view.commuteOn,
                    onChanged: view.busy
                        ? null
                        : (v) => unawaited(_toggleCommute(v)),
                  ),
                if (fix != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      ZadSpacing.lg,
                      0,
                      ZadSpacing.lg,
                      ZadSpacing.md,
                    ),
                    child: FilledButton(
                      onPressed: () => unawaited(
                        muted
                            ? ref.read(enableNotificationsProvider)()
                            : ref
                                  .read(streetAlertsControllerProvider.notifier)
                                  .openSettings(consent: _consent),
                      ),
                      child: Text(fix),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Asks before Zad learns the routine. Nothing is learned unless «موافق».
class _CommuteConsent extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ZadSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ZadSheetHero(
              art: ZadArt.icon(ZadIconArt.house, size: 64),
              title: l.commuteConsentTitle,
            ),
            const SizedBox(height: ZadSpacing.md),
            Text(l.commuteConsentBody, style: ZadType.bodyMedium),
            const SizedBox(height: ZadSpacing.lg),
            FilledButton(
              key: const ValueKey<String>('commute-agree'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l.commuteConsentAgree),
            ),
            const SizedBox(height: ZadSpacing.sm),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l.commuteConsentDecline),
            ),
          ],
        ),
      ),
    );
  }
}

/// Why, before Android asks — and what never leaves the phone.
class _WhySheet extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 20, color: ZadColors.green600),
          const SizedBox(width: ZadSpacing.md),
          Expanded(child: Text(text, style: ZadType.bodyMedium)),
        ],
      ),
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          ZadSpacing.xl,
          ZadSpacing.xl,
          ZadSpacing.xl,
          ZadSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ZadSheetHero(
              art: ZadArt.icon(ZadIconArt.pin, size: 64),
              title: 'زاد معاك في الشارع',
            ),
            const SizedBox(height: ZadSpacing.lg),
            point(
              ZadIcons.shopping,
              'تعدّي جنب ماركت أو صيدلية؟ زاد يقولك الناقص في البيت '
              'والأدوية اللي قربت تخلص.',
            ),
            point(
              ZadIcons.home,
              'ترجع البيت بعد خروجة؟ يقولك صرفت كام وفين. مكان بيتك بيفضل '
              'على موبايلك بس — السيرفر بيعرف وقت خروجك ورجوعك بس.',
            ),
            point(
              ZadIcons.location,
              'أندرويد هو اللي بيراقب المحلات، مش GPS شغال طول الوقت — '
              'فالبطارية مش هتتأثر. وتقدر تقفلها من هنا في أي وقت.',
            ),
            const SizedBox(height: ZadSpacing.sm),
            Text(
              'في الخطوة الجاية اختار «السماح طول الوقت».',
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            ),
            const SizedBox(height: ZadSpacing.lg),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('كمّل'),
            ),
            const SizedBox(height: ZadSpacing.sm),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('مش دلوقتي'),
            ),
          ],
        ),
      ),
    );
  }
}
