/// «تسمح لفلان يشوف اللي اتعلّمته من إشعاراتك؟» — asked once, stoppable, and
/// what another member opened to this account.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/notification_sharing_remote.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

/// For the owner of the notifications: the open questions and who is allowed.
/// Nothing when there is neither.
class NotificationSharingCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  Future<void> _set(
    BuildContext context,
    WidgetRef ref,
    String viewerId, {
    required bool allow,
  }) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    var say = l.notifShareSaved;
    try {
      await ref
          .read(notificationSharingRemoteProvider)
          .set(viewerId, allow: allow);
      ref.invalidate(notificationSharingProvider);
    } on Object {
      say = l.notifShareFailed;
    }
    messenger?.showSnackBar(SnackBar(content: Text(say)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sharing = ref.watch(notificationSharingProvider).value;
    if (sharing == null || (sharing.ask.isEmpty && sharing.allowed.isEmpty)) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    final members =
        ref.watch(familyControllerProvider).family?.members ??
        const <FamilyMember>[];
    String name(String userId) {
      for (final m in members) {
        if (m.userId == userId && m.alias.isNotEmpty) return m.alias;
      }
      return l.notifShareSomeone;
    }

    TextButton button(String key, String label, VoidCallback onPressed) =>
        TextButton(
          key: ValueKey<String>(key),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: onPressed,
          child: Text(label),
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: ZadCard(
        color: ZadColors.mint50,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.notifShareTitle, style: ZadType.titleSmall),
            const SizedBox(height: ZadSpacing.xs),
            Text(
              l.notifShareNote,
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            ),
            for (final id in sharing.ask)
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l.notifShareAsk(name(id)),
                      style: ZadType.bodyMedium,
                    ),
                  ),
                  button(
                    'notif-share-no-$id',
                    l.notifShareNo,
                    () => unawaited(_set(context, ref, id, allow: false)),
                  ),
                  button(
                    'notif-share-yes-$id',
                    l.notifShareYes,
                    () => unawaited(_set(context, ref, id, allow: true)),
                  ),
                ],
              ),
            for (final id in sharing.allowed)
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l.notifShareAllowed(name(id)),
                      style: ZadType.bodyMedium,
                    ),
                  ),
                  button(
                    'notif-share-stop-$id',
                    l.notifShareStop,
                    () => unawaited(_set(context, ref, id, allow: false)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// On a member's page: the titles and dates they opened to this account.
/// Nothing when private or empty. [builder] wraps it in the page's card.
class SharedNotificationItemsSection extends ConsumerWidget {
  /// Creates the section.
  const new({required this.ownerId, required this.builder, super.key});

  /// Whose notifications.
  final String ownerId;

  /// The page's card around the section.
  final Widget Function(Widget child) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(sharedNotificationItemsProvider(ownerId)).value;
    if (items == null || items.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    final zone = ref.watch(accountTimeZoneProvider);
    String line(SharedNotificationItem item) {
      final at = item.at;
      if (at == null) return '• ${item.title}';
      final day = DateFormat.MMMd(l.localeName).format(civilDayIn(at, zone));
      return '• ${item.title} — $day';
    }

    return builder(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l.notifShareItemsTitle, style: ZadType.titleSmall),
          const SizedBox(height: ZadSpacing.sm),
          for (final item in items) Text(line(item), style: ZadType.bodyMedium),
        ],
      ),
    );
  }
}
