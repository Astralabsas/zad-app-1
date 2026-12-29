/// Who is signed in, and what has to happen when that changes.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/auth/data/auth_gateway.dart';
import 'package:zad/shared/session/account_scope.dart';

/// The signed-in account id, or null.
///
/// Seeded **synchronously** from the client's restored session rather than
/// awaited from the stream. `Supabase.initialize` has already read the session
/// off disk by the time `bootstrap` returns, so the id is known before the
/// first frame — and a `StreamProvider` here would still have opened on
/// `AsyncLoading`, which is a spinner shown to somebody who was never signed
/// out. That is the same white-screen-on-open this app's whole cache exists to
/// avoid.
class SessionController extends Notifier<String?> {
  @override
  String? build() {
    final gateway = ref.watch(authGatewayProvider);

    final subscription = gateway.userIdChanges.listen((id) {
      // The stream is a ReplaySubject, so subscribing replays the events that
      // came before this listener existed and the seed is usually re-delivered
      // verbatim. Comparing first keeps that from looking like an account
      // change and invalidating the world on every rebuild.
      if (!ref.mounted || state == id) return;
      state = id;
      _forgetPreviousAccount();

      // A session is the one thing the queue was missing. Entries that failed
      // with `FlushStop.unauthenticated` are still sitting there uncharged —
      // including bank notifications captured before anybody signed in — and
      // the periodic tick would get to them within thirty seconds. Asking now
      // costs one call and makes signing in the moment the backlog moves.
      if (id != null) unawaited(_afterSignIn(id));
    });
    ref.onDispose(subscription.cancel);

    final current = gateway.currentUserId;
    // An app opened with its session kept never passes through the stream.
    if (current != null) {
      unawaited(
        Future<void>.microtask(() async {
          if (!ref.mounted) return;
          await _quietly(() => AccountScope.onSignIn(ref, current));
        }),
      );
    }
    return current;
  }

  Future<void> _afterSignIn(String userId) async {
    await _quietly(() => AccountScope.onSignIn(ref, userId));
    if (!ref.mounted || state != userId) return;
    await _quietly(() => ref.read(outboxRunnerProvider).flushNow());
  }

  /// Unsent writes belonging to the signed-in account.
  ///
  /// The screen asks before signing out, because these are rows the customer
  /// was already told were saved. They survive a sign-out — the outbox is not
  /// a cache — but they carry the *previous* account's `user_id`, so sending
  /// them under the next session's token is an RLS refusal, which the outbox
  /// classifies as permanent and turns into a dead letter.
  int get pendingWriteCount =>
      ref.read(outboxProvider).entries(includeDead: false).length;

  /// Ends the session and leaves nothing of it on the device.
  ///
  /// Throws `AuthFailure` if the server call fails — but the caches are cleared
  /// either way. gotrue removes the stored session before it
  /// talks to the server, so a throw here means "signed out locally, the server
  /// was not told": keeping the previous account's figures on screen for that
  /// case would be the worst possible reading of an error.
  Future<void> signOut() async {
    // First, while the session can still delete its own row: this phone
    // stops receiving the account's alerts, and — Kotlin's
    // PharmacyReminderScheduler.cancelAll — the next account on this phone
    // is not reminded of the last one's medicines. Bound in app/wiring.
    await _quietly(() => AccountScope.beforeSignOut(ref, userId: state));
    // gotrue drops the session as this is called, which shows the login
    // screen: the cleanup runs now, not after the server answers.
    final server = ref.read(authGatewayProvider).signOut()..ignore();
    await _quietly(() => ref.read(localStoreProvider).clearCaches());
    // Kotlin's LocalAccountData: the next account on this phone starts
    // with no kids-mode PIN and no hand-over mode.
    await _quietly(() => AccountScope.afterSignOut(ref));
    try {
      await server;
    } finally {
      if (ref.mounted) {
        state = null;
        _forgetPreviousAccount();
      }
    }
  }

  /// A cleanup step that fails must not keep the account signed in.
  Future<void> _quietly(Future<void> Function() step) async {
    try {
      await step();
    } on Object catch (error) {
      debugPrint('[sign-out] cleanup failed: $error');
    }
  }

  /// Drops every screen's in-memory copy of the last account's data.
  ///
  /// Clearing the boxes is not enough on its own: the controllers already read
  /// those boxes into state, and a `Notifier` that is not invalidated keeps
  /// holding what it read. Invalidating marks them stale without building
  /// them, so the screens that are actually on display refetch and the ones
  /// that are not cost nothing. Which providers hold account data is the
  /// app's list (`app/wiring/zad_wiring.dart`), not the session's.
  void _forgetPreviousAccount() => AccountScope.forgetPreviousAccount(ref);
}

/// The session.
final sessionControllerProvider = NotifierProvider<SessionController, String?>(
  SessionController.new,
);
