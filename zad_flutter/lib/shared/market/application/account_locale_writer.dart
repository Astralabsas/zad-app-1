/// Writes the customer's own time zone and language to their `zad_users` row
/// through `zad_set_my_locale` (own row only, validated on the server).
///
/// A preference, not money, so it does not go through the intent door.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

/// The `ui_language` the server keeps for an `AppLanguage` name, or null for
/// "follow the phone" (nothing to store).
String? uiLanguageOf(String appLanguageName) => switch (appLanguageName) {
  'arabic' => 'ar',
  'english' => 'en',
  'turkish' => 'tr',
  _ => null,
};

/// Stores the chosen IANA [zone]; null puts the account back on its market's.
Future<void> saveAccountTimeZone(SupabaseClient client, String? zone) =>
    client.rpc<void>(
      'zad_set_my_locale',
      params: <String, dynamic>{
        'p_timezone': zone,
        'p_clear_timezone': zone == null,
      },
    );

/// Stores the language the app is in, when it is one the server knows.
Future<void> saveAccountUiLanguage(
  SupabaseClient client,
  String appLanguageName,
) async {
  final code = uiLanguageOf(appLanguageName);
  if (code == null) return;
  await client.rpc<void>(
    'zad_set_my_locale',
    params: <String, dynamic>{'p_ui_language': code},
  );
}
