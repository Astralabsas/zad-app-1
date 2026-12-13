/// The member's language, kept in their own auth account metadata: it follows
/// them to another phone with no table of its own, and goes with the account
/// when it is deleted.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/market/application/account_locale_writer.dart';

const String _field = 'app_language';

String? _languageOf(User? user) => switch (user?.userMetadata?[_field]) {
  final String name => name,
  _ => null,
};

/// The stored name as the session changes: a refreshed token brings what
/// another phone chose.
final _savedLanguageProvider = StreamProvider<String?>(
  (ref) => ref
      .watch(supabaseClientProvider)
      .auth
      .onAuthStateChange
      .map((state) => _languageOf(state.session?.user))
      .distinct(),
);

/// The signed-in account's language store, or null signed out.
final supabaseAccountLanguageProvider = Provider<AccountLanguage?>((ref) {
  final userId = ref.watch(sessionControllerProvider);
  if (userId == null) return null;
  final client = ref.watch(supabaseClientProvider);
  final saved =
      ref.watch(_savedLanguageProvider).value ??
      _languageOf(client.auth.currentUser);
  return _SupabaseAccountLanguage(client, userId, saved);
});

class _SupabaseAccountLanguage implements AccountLanguage {
  const new(this._client, this.userId, this.saved);

  final SupabaseClient _client;

  @override
  final String userId;

  @override
  final String? saved;

  @override
  Future<void> save(String name) async {
    // A sign-out between the choice and the send must not write it elsewhere.
    if (_client.auth.currentUser?.id != userId) {
      throw StateError('not signed in as $userId');
    }
    await _client.auth.updateUser(
      UserAttributes(data: <String, dynamic>{_field: name}),
    );
    // The server writes its own texts in this language. Best effort: the
    // metadata above is the source of truth the app reads back.
    try {
      await saveAccountUiLanguage(_client, name);
    } on Object {
      // Offline or the column is not there yet: the next choice sends it.
    }
  }
}
