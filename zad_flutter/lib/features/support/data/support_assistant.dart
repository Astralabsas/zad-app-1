/// The support screen's assistant: زاد herself (zad-brain's `agent_turn` with
/// `surface: support`), who sees the account, solves what she can and opens a
/// ticket for the team when a person is needed (`open_support_ticket`).
///
/// It used to be a separate model with its own prompt that saw no account
/// data and could not reach a person: zero tickets were ever opened from it
/// (the «تشخيص زاد» report, 2026-10-01).
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/support/domain/support_faq.dart';
import 'package:zad/shared/chat/data/agent_remote.dart';
import 'package:zad/shared/chat/domain/agent_turn.dart';

/// Answers one usage question.
class SupportAssistant {
  /// Creates the assistant over a Supabase client.
  const new(
    this._client, {
    String Function()? language,
    ZadL10n Function()? l10n,
  }) : _language = language,
       _l10n = l10n;

  final SupabaseClient _client;
  final String Function()? _language;
  final ZadL10n Function()? _l10n;

  /// Long enough for the server to walk its model chain; after that the
  /// customer gets the fallback instead of a typing dot that never ends.
  static const Duration timeout = Duration(seconds: 40);

  /// The model's answer; when it cannot be had, the built-in answer to the
  /// question if one fits ([faqAnswer]), and only then the fallback: what to do
  /// next, instead of Kotlin's bare apology.
  ///
  /// [onOutOfAttempts] hears a turn the server refused for want of attempts,
  /// where an ad can pay for it.
  Future<String> ask(
    String question, {
    void Function()? onOutOfAttempts,
  }) async {
    final answer = await _askModel(question, onOutOfAttempts);
    if (answer != null) return answer;
    final l = _l10n?.call() ?? zadL10nArabic;
    return faqAnswer(question, l) ?? l.supFallback;
  }

  Future<String?> _askModel(
    String question,
    void Function()? onOutOfAttempts,
  ) async {
    try {
      final language = resolveTurnLanguageCode(
        explicit: _language?.call(),
        accountLanguage:
            _client.auth.currentUser?.userMetadata?['app_language'] as String?,
      );
      final response = await _client.functions
          .invoke(
            'zad-brain',
            body: <String, dynamic>{
              'action': 'agent_turn',
              'message': question,
              'surface': 'support',
              'language': language,
            },
          )
          .timeout(timeout);
      final data = response.data;
      if (data is! Map || data['ok'] != true) return null;
      final lock =
          AgentLock.fromJson(data['entitlement']) ??
          (data['needs_ad_credit'] == true
              ? const AgentLock(reason: AgentLock.needsAdCredit)
              : null);
      if (lock?.adCanHelp ?? false) onOutOfAttempts?.call();
      final reply = (data['reply'] as String?)?.trim() ?? '';
      final receipts = <String>[
        for (final e
            in (data['executed'] as List<Object?>?) ?? const <Object?>[])
          if (e is Map && e['summary'] is String) '${e['summary']}',
      ];
      final answer = <String>[
        if (reply.isNotEmpty) reply,
        ...receipts,
      ].join('\n');
      return answer.isEmpty ? null : answer;
    } on Object {
      return null;
    }
  }
}

/// The support screen's usage-help assistant.
final supportAssistantProvider = Provider<SupportAssistant>(
  (ref) => SupportAssistant(
    ref.watch(supabaseClientProvider),
    language: () => ref.read(appLocaleProvider).languageCode,
    l10n: () => ref.read(zadL10nProvider),
  ),
);
