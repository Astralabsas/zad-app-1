/// The customer's view of whether Zad is working: connected, the two
/// permissions it needs, and today's allowance as a share. No counts, no
/// queues, and no way from here into the developer's health screen.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/application/brain_health_controller.dart';
import 'package:zad/shared/alerts/application/notification_access.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/presentation/attempts_chip.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_tone.dart';

/// The card.
class BrainStatusCard extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<BrainStatusCard> createState() => _CardState();
}

class _CardState extends ConsumerState<BrainStatusCard> {
  @override
  void initState() {
    super.initState();
    unawaited(
      Future<void>.microtask(
        () => mounted
            ? ref.read(brainHealthControllerProvider.notifier).refresh()
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final view = ref.watch(brainHealthControllerProvider);
    final health = view.health;
    final notifications = ref.watch(notificationStandProvider);
    final bank = ref.watch(bankAccessControllerProvider);
    final balance = ref.watch(attemptsBalanceProvider).value;
    final ink = ZadWorldTone.dark.ink;
    final muted = ZadWorldTone.dark.inkMuted;
    final ratio = balance != null && balance.perCycle > 0
        ? 1.0 - (balance.left / balance.perCycle).clamp(0.0, 1.0)
        : health?.chatQuotaRatio.clamp(0.0, 1.0);
    final percent = ratio == null ? null : (ratio * 100).round();

    Widget permission(
      String name,
      VoidCallback allow, {
      required bool granted,
    }) => Row(
      children: <Widget>[
        Icon(
          granted ? Icons.check_circle : Icons.error_outline,
          size: 18,
          color: ZadWorldColors.darkGlow,
        ),
        const SizedBox(width: ZadSpacing.sm),
        Expanded(
          child: Text(name, style: ZadType.bodyMedium.copyWith(color: ink)),
        ),
        if (granted)
          Text(
            l.brainStatusAllowed,
            style: ZadType.labelSmall.copyWith(color: muted),
          )
        else
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: allow,
            child: Text(l.brainStatusAllow),
          ),
      ],
    );

    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l.brainStatusTitle,
            style: ZadType.titleMedium.copyWith(color: ink),
          ),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            health != null
                ? l.brainStatusConnected
                : view.isLoading
                ? l.brainStatusChecking
                : l.brainStatusOffline,
            style: ZadType.bodyMedium.copyWith(color: muted),
          ),
          const SizedBox(height: ZadSpacing.sm),
          // Unknown (no platform to ask) is not said to be refused.
          if (notifications != NotificationStand.unknown)
            permission(
              l.brainStatusNotifications,
              () => unawaited(ref.read(enableNotificationsProvider)()),
              granted: notifications == NotificationStand.granted,
            ),
          permission(
            l.brainStatusBank,
            () => unawaited(ZadScreens.showBankAccessGuide(context)),
            granted: bank.granted,
          ),
          if (percent != null) ...<Widget>[
            const SizedBox(height: ZadSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(ZadSpacing.xs),
              child: LinearProgressIndicator(
                value: percent / 100,
                minHeight: 8,
                color: ZadWorldColors.darkGlow,
                backgroundColor: ZadWorldColors.darkOutline,
              ),
            ),
            const SizedBox(height: ZadSpacing.xs),
            Text(
              // The balance is per cycle (hours, or a month on a plan), so it
              // says when it comes back, as the chat does, not «today».
              balance == null
                  ? l.brainStatusQuota(percent)
                  : refillLine(
                      l,
                      balance,
                      ref.read(nowProvider)(),
                      ref.watch(accountTimeZoneProvider),
                    ),
              style: ZadType.labelSmall.copyWith(color: muted),
            ),
          ],
        ],
      ),
    );
  }
}
