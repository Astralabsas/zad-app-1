/// ج١.٢ (ZAD_OR_PLAN): the essential permissions from the first run, each
/// explained before the system dialog, and one card on Home that finishes or
/// reviews them at any time. A refusal never closes the app.
///
/// The wording here follows the published privacy policy
/// (`website/public/privacy.html`): Zad reads bank notifications to record a
/// purchase, and keeps only the ones that look like a transaction; the
/// notification and battery items are for reminders and for keeping the
/// reading alive in the background.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/rescue_card.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/alerts/application/notification_access.dart';
import 'package:zad/shared/alerts/domain/notification_asked.dart';
import 'package:zad/shared/alerts/presentation/alarm_ring_settings.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/bank/presentation/bank_disclosure.dart';
import 'package:zad/shared/calendar/calendar_sync.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/places/data/background_location.dart';
import 'package:zad/shared/places/presentation/location_disclosure.dart';
import 'package:zad/shared/worlds/art/art.dart';

/// The permissions the proactive brain needs from day one.
enum EssentialPermission {
  /// Push alerts: doses, bills, the morning brief.
  notifications,

  /// Doses and suhoor at their minute; Android 14 starts with it off.
  exactAlarms,

  /// Reading bank notifications.
  bankReading,

  /// Copying the next 14 days of calendar events (switch off by default).
  calendar,

  /// Not optimised in the background, so the listener is not killed.
  battery,

  /// Location «طول الوقت», for street alerts and a child's zones; asked only
  /// of an account that uses them.
  locationAlways,
}

/// The device flag: the first-run sheet was shown (once, never nagged).
const String kPermissionsIntroKey = 'essential_permissions_intro';

/// What is still missing, in the order they are asked. A reading the platform
/// cannot give (a test host) counts as nothing missing.
final FutureProvider<List<EssentialPermission>> missingPermissionsProvider =
    FutureProvider.autoDispose<List<EssentialPermission>>((ref) async {
      // Every read before the first await: the provider is autoDispose, and
      // a ref used after it is disposed throws (seen on the emulator, 1.2.0).
      final alerts = ref.watch(notificationStandProvider);
      final bank = ref.watch(
        bankAccessControllerProvider.select((v) => v.granted),
      );
      final askedInOnboarding = _now(
        () =>
            ref.read(localStoreProvider).device.get(kNotificationsAskedKey) !=
            null,
      );
      final calendarOn = _now(() => ref.read(calendarSyncProvider).isOn);
      final readExact = _now(
        () => ref.read(localRemindersProvider).canScheduleExact,
      );
      final readBattery = ref.read(batteryUnrestrictedProvider);
      final readNeedsAlways = _now(
        () => ref.read(rescueLocationNeededProvider),
      );
      final background = _now(() => ref.read(backgroundLocationProvider));
      final exact = readExact == null ? null : await _try(readExact);
      final battery = await readBattery();
      final needsAlways = readNeedsAlways == null
          ? null
          : await _try(readNeedsAlways);
      final always = needsAlways == true && background != null
          ? await _try(background.granted)
          : null;
      return <EssentialPermission>[
        if (askedInOnboarding != true &&
            (alerts == NotificationStand.denied ||
                alerts == NotificationStand.blocked))
          EssentialPermission.notifications,
        if (exact == false) EssentialPermission.exactAlarms,
        if (!bank) EssentialPermission.bankReading,
        if (calendarOn == false) EssentialPermission.calendar,
        if (battery == false) EssentialPermission.battery,
        if (always == false) EssentialPermission.locationAlways,
      ];
    });

T? _now<T>(T Function() read) {
  try {
    return read();
  } on Object {
    // No plugin or wiring (a test host): counts as nothing missing.
    return null;
  }
}

Future<T?> _try<T>(Future<T> Function() read) async {
  try {
    return await read();
  } on Object {
    // No plugin or wiring (a test host): counts as nothing missing.
    return null;
  }
}

/// Asks for one permission; the system dialog (or settings page) only opens
/// from here, after the explanation the customer just read. Location and
/// notification access also take their own disclosure with a yes or no; a no
/// asks nothing.
Future<void> requestEssential(
  BuildContext context,
  WidgetRef ref,
  EssentialPermission p,
) async {
  switch (p) {
    case EssentialPermission.notifications:
      await ref.read(enableNotificationsProvider)();
    case EssentialPermission.exactAlarms:
      await ref.read(localRemindersProvider).requestExact();
    case EssentialPermission.bankReading:
      final bank = ref.read(bankAccessControllerProvider.notifier);
      if (!await discloseBankReading(context)) return;
      await bank.openSettings();
    case EssentialPermission.calendar:
      await ref.read(calendarSyncProvider).enable(context);
    case EssentialPermission.battery:
      await ref.read(batteryExemptionRequestProvider)();
    case EssentialPermission.locationAlways:
      final always = ref.read(backgroundLocationProvider);
      if (!await discloseLocation(context, LocationUse.background)) return;
      if (!await always.request()) await always.openSettings();
  }
}

String _title(ZadL10n l, EssentialPermission p) => switch (p) {
  EssentialPermission.notifications => l.permNotificationsTitle,
  EssentialPermission.exactAlarms => l.permExactAlarmsTitle,
  EssentialPermission.bankReading => l.permBankTitle,
  EssentialPermission.calendar => l.permCalendarTitle,
  EssentialPermission.battery => l.permBatteryTitle,
  EssentialPermission.locationAlways => l.permLocationAlwaysTitle,
};

String _why(ZadL10n l, EssentialPermission p) => switch (p) {
  EssentialPermission.notifications => l.permNotificationsWhy,
  EssentialPermission.exactAlarms => l.permExactAlarmsWhy,
  EssentialPermission.bankReading => l.permBankWhy,
  EssentialPermission.calendar => l.permCalendarWhy,
  EssentialPermission.battery => l.permBatteryWhy,
  EssentialPermission.locationAlways => l.permLocationAlwaysWhy,
};

IconData _icon(EssentialPermission p) => switch (p) {
  EssentialPermission.notifications => Icons.notifications_active_outlined,
  EssentialPermission.exactAlarms => Icons.alarm_on_outlined,
  EssentialPermission.bankReading => Icons.account_balance_outlined,
  EssentialPermission.calendar => Icons.event_outlined,
  EssentialPermission.battery => Icons.battery_charging_full_outlined,
  EssentialPermission.locationAlways => Icons.near_me_outlined,
};

/// Shows the first-run sheet once per device, when something is missing.
Future<void> maybeShowPermissionsIntro(
  BuildContext context,
  WidgetRef ref,
) async {
  final device = ref.read(localStoreProvider).device;
  if (device.get(kPermissionsIntroKey) != null) return;
  final missing = await ref.read(missingPermissionsProvider.future);
  if (missing.isEmpty || !context.mounted) return;
  await device.put(
    kPermissionsIntroKey,
    DateTime.now().toUtc().toIso8601String(),
  );
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const PermissionsSheet(),
  );
}

/// One row per missing permission, with what it gives the household and a
/// button; «مش دلوقتي» closes it and nothing else changes.
class PermissionsSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({super.key});

  @override
  ConsumerState<PermissionsSheet> createState() => _PermissionsSheetState();
}

class _PermissionsSheetState extends ConsumerState<PermissionsSheet>
    with WidgetsBindingObserver {
  bool _asking = false;

  Future<void> _ask(EssentialPermission p) async {
    if (_asking) return;
    _asking = true;
    try {
      await requestEssential(context, ref, p);
    } on PlatformException catch (e) {
      // Keep the row so the customer can tap again.
      debugPrint('permission request failed ($p): $e');
    } finally {
      _asking = false;
      // The calendar's switch is saved after the system dialog has closed.
      if (mounted) ref.invalidate(missingPermissionsProvider);
    }
  }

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
    // Back from a system page: look again, so a granted row disappears.
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(refreshNotificationStandProvider)());
      unawaited(ref.read(bankAccessControllerProvider.notifier).refresh());
      ref.invalidate(missingPermissionsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final missing =
        ref.watch(missingPermissionsProvider).value ??
        const <EssentialPermission>[];
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  ZadSheetHero(
                    art: ZadArt.icon(ZadIconArt.shield, size: 64),
                    title: l.permSheetTitle,
                    line: l.permSheetBody,
                  ),
                  const SizedBox(height: ZadSpacing.md),
                  for (final p in missing)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ZadSpacing.md),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(_icon(p)),
                          const SizedBox(width: ZadSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  _title(l, p),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(_why(l, p)),
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(64, 48),
                                    ),
                                    onPressed: () => unawaited(_ask(p)),
                                    child: Text(l.permEnable),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Divider(height: 32),
                  const AlarmRingSettings(showExactPermission: false),
                  const SizedBox(height: ZadSpacing.md),
                  Text(l.permPrivacy),
                ],
              ),
            ),
          ),
          // Outside the scroll: the way out stays in sight however long the
          // list above it grows.
          Padding(
            padding: const EdgeInsets.all(ZadSpacing.lg),
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(missing.isEmpty ? l.permDone : l.permLater),
            ),
          ),
        ],
      ),
    );
  }
}

/// The Home card: while anything is missing, one button reopens the sheet.
class EssentialPermissionsCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missing = ref.watch(missingPermissionsProvider).value;
    if (missing == null || missing.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: Card(
        child: ListTile(
          leading: ZadArt.icon(ZadIconArt.shield, size: 32),
          title: Text(l.permCardTitle(missing.length)),
          subtitle: Text(l.permCardBody),
          trailing: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
            onPressed: () => unawaited(
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (_) => const PermissionsSheet(),
              ),
            ),
            child: Text(l.permEnable),
          ),
        ),
      ),
    );
  }
}
