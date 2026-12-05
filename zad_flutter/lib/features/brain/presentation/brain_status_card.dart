/// The customer's view of whether Zad is working: connected, the two
/// permissions it needs, and today's allowance as a share. No counts, no
/// queues. Seven taps on the title open the developer's health screen.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/application/brain_health_controller.dart';
import 'package:zad/features/brain/presentation/brain_health_screen.dart';
import 'package:zad/shared/alerts/application/notification_access.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_tone.dart';

/// Taps on the title that open the developer's screen.
const int kDeveloperTaps = 7;

/// The card.
class BrainStatusCard extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<BrainStatusCard> createState() => _CardState();
}

class _CardState extends ConsumerState<BrainStatusCard> {
  int _taps = 0;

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

  void _tapTitle() {
    if (++_taps < kDeveloperTaps) return;
    _taps = 0;
    unawaited(showBrainHealth(context));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final view = ref.watch(brainHealthControllerProvider);
    final health = view.health;
    final notifications = ref.watch(notificationStandProvider);
    final bank = ref.watch(bankAccessControllerProvider);
    final ink = ZadWorldTone.dark.ink;
    final muted = ZadWorldTone.dark.inkMuted;
    final percent = health == null
        ? null
        : (health.chatQuotaRatio.clamp(0.0, 1.0) * 100).round();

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
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _tapTitle,
            child: Text(
              l.brainStatusTitle,
              style: ZadType.titleMedium.copyWith(color: ink),
            ),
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
              l.brainStatusQuota(percent),
              style: ZadType.labelSmall.copyWith(color: muted),
            ),
          ],
        ],
      ),
    );
  }
}
