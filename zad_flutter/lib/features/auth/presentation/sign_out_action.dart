/// The way out.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_hero_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/auth/domain/auth_failure.dart';
import 'package:zad/shared/family_vault/application/family_vault_controller.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// Signs out, after asking — and after saying what it would cost.
class SignOutAction extends ConsumerWidget {
  /// Creates the button.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    icon: const Icon(Icons.exit_to_app),
    tooltip: context.l10n.authSignOut,
    onPressed: () => confirmAndSignOut(context, ref),
  );
}

/// The same thing as a row, for a list of settings.
///
/// Shares [confirmAndSignOut] with [SignOutAction] rather than restating the
/// dialog: the count of unsent writes and the warning built around it are the
/// substance here, and two copies of that would drift.
class SignOutTile extends ConsumerWidget {
  /// Creates the row.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    leading: Icon(Icons.exit_to_app, color: ZadColors.terracottaRust),
    title: Text(
      context.l10n.authSignOut,
      style: ZadType.titleSmall.copyWith(color: ZadColors.terracottaRust),
    ),
    onTap: () => confirmAndSignOut(context, ref),
  );
}

/// Asks, then signs out.
///
/// Public because two widgets offer it and the question it asks — what this
/// costs in unsent writes — is the part that must not be duplicated.
Future<void> confirmAndSignOut(BuildContext context, WidgetRef ref) async {
  final session = ref.read(sessionControllerProvider.notifier);
  final pending = session.pendingWriteCount;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => ZadHeroDialog(
      art: ZadArt.icon(ZadIconArt.person, size: 64),
      tint: ZadColors.terracottaRust,
      scrollable: true,
      title: Text(dialogContext.l10n.authSignOutTitle),
      content: Consumer(
        // The vault's key is wiped on sign-out: say so when its recovery code
        // was never confirmed. A keystore that cannot be read says nothing.
        builder: (_, ref, _) => Text(
          (ref.watch(vaultUnconfirmedProvider).value ?? false
                  ? '${dialogContext.l10n.vaultSignOutUnsaved}\n\n'
                  : '') +
              (pending == 0
                  ? dialogContext.l10n.authSignOutBody
                  // Said plainly, with the number, because these are rows the
                  // customer was already told were saved. They stay on the
                  // device — the outbox is not one of the caches a sign-out
                  // clears — but they carry this account's id, so the next
                  // session's token cannot send them and the server would
                  // refuse them outright.
                  : dialogContext.l10n.authSignOutPending(pending)),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(dialogContext.l10n.commonWait),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(dialogContext.l10n.authSignOutConfirm),
        ),
      ],
    ),
  );

  if (confirmed != true || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  // The gate swaps the app's root for the login screen, but a screen pushed
  // over it (settings is one) stays on top and covers it: the dialog closed
  // and the customer saw nothing happen (2026-10-10). Every route above the
  // root belongs to the account that just left.
  final navigator = Navigator.of(context);
  // Shown until the popUntil below: the server calls take seconds on a bad
  // network, and the login screen must not be used before the cleanup ends.
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: Center(
          child: CircularProgressIndicator(semanticsLabel: l10n.authSignOut),
        ),
      ),
    ),
  );
  try {
    await session.signOut();
  } on AuthFailure catch (failure) {
    // The device is signed out regardless — gotrue drops the stored session
    // before it calls the server — so this is a note, not a failure the
    // customer has to do anything about.
    messenger.showSnackBar(SnackBar(content: Text(failure.localized(l10n))));
  } finally {
    if (navigator.mounted) navigator.popUntil((route) => route.isFirst);
  }
}
