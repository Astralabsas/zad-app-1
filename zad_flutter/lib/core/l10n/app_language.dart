/// Which language the app speaks (ZAD_PLAN ٦.١).
///
/// The owner's decision (2026-10-18): English beside Arabic, the customer
/// switches in settings, and the first language comes from the phone. Not an
/// English launch — a choice for whoever is used to it.
///
/// Each member picks their own: the choice is kept in the `device` box and,
/// when signed in, on the member's own account ([AccountLanguage]), so it
/// follows them to another phone.
library;

import 'dart:async';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';

/// Whether the English translation covers enough to follow the phone.
///
/// Until it does (ZAD_PLAN ٦.٣), «زي الموبايل» stays Arabic even on an
/// English phone: an English layout over Arabic text helps nobody. Choosing
/// English by hand works already, with a note that it is incomplete.
const bool kEnglishFollowsPhone = false;

/// The choice in settings.
enum AppLanguage {
  /// The phone's language.
  system,

  /// Arabic.
  arabic,

  /// English.
  english,

  /// Turkish.
  turkish,
}

/// Saudi Arabic (ZAD_PLAN ١٠.١٦): `app_ar_SA.arb` overrides the strings that
/// read Egyptian; every other string falls back to `ar`.
const Locale kSaudiArabic = Locale('ar', 'SA');

/// The languages the app has.
const List<Locale> kZadLocales = <Locale>[
  Locale('ar'),
  kSaudiArabic,
  Locale('en'),
  Locale('tr'),
];

/// The Arabic the account speaks — `'SA'` for Saudi, null for the default
/// (Egyptian) one. Comes from the account's market and the customer's own
/// dialect choice, which live in `shared/`; the app binds it at start
/// (`app/bootstrap.dart`). Null in tests and before the account is known.
final arabicVariantProvider = Provider<String?>((ref) => null);

/// The locale a choice comes to on a phone set to [phone], for an account
/// whose Arabic is [arabicVariant].
Locale resolveAppLocale(
  AppLanguage choice,
  Locale phone, {
  bool englishFollowsPhone = kEnglishFollowsPhone,
  String? arabicVariant,
}) {
  final arabic = arabicVariant == 'SA' ? kSaudiArabic : const Locale('ar');
  const english = Locale('en');
  const turkish = Locale('tr');
  return switch (choice) {
    AppLanguage.arabic => arabic,
    AppLanguage.english => english,
    AppLanguage.turkish => turkish,
    // Turkish waits for the same thing English does: screens with Arabic
    // still written in the code.
    AppLanguage.system =>
      !englishFollowsPhone
          ? arabic
          : switch (phone.languageCode) {
              'ar' => arabic,
              'tr' => turkish,
              _ => english,
            },
  };
}

/// Where the signed-in member's account keeps their language.
abstract interface class AccountLanguage {
  /// The account.
  String get userId;

  /// The [AppLanguage] name stored on the account, or null.
  String? get saved;

  /// Stores [name] on the account. Throws when it did not get there.
  Future<void> save(String name);
}

/// The signed-in account's language store; null signed out and in tests. The
/// app binds it at start (`app/bootstrap.dart`).
final accountLanguageProvider = Provider<AccountLanguage?>((ref) => null);

/// The choice, remembered on this phone and on the member's account.
class AppLanguageController extends Notifier<AppLanguage> {
  static const String _key = 'app_language';

  /// The account whose choice has not reached the server yet.
  static const String _unsentKey = 'app_language_unsent';

  @override
  AppLanguage build() {
    final account = ref.watch(accountLanguageProvider);
    String? stored;
    String? unsent;
    try {
      final device = ref.read(localStoreProvider).device;
      stored = device.get(_key);
      unsent = device.get(_unsentKey);
    } on Object {
      // No store (a test): the phone decides.
    }
    final local = _parse(stored) ?? AppLanguage.system;
    if (account == null) return local;
    // Chosen on this phone while it could not be sent: that is the newer one.
    if (unsent == account.userId) {
      unawaited(_send(account, local));
      return local;
    }
    final saved = _parse(account.saved);
    if (saved == null) return local;
    if (saved != local) _write(_key, saved.name);
    return saved;
  }

  /// Switches to [language]. The app redraws at once; the writes follow.
  void choose(AppLanguage language) {
    if (state == language) return;
    state = language;
    _write(_key, language.name);
    final account = ref.read(accountLanguageProvider);
    if (account != null) unawaited(_send(account, language));
  }

  static AppLanguage? _parse(String? name) =>
      AppLanguage.values.where((l) => l.name == name).firstOrNull;

  Future<void> _send(AccountLanguage account, AppLanguage language) async {
    _write(_unsentKey, account.userId);
    try {
      await account.save(language.name);
      _write(_unsentKey, null);
    } on Object {
      // Offline: the mark stays and the next start sends it.
    }
  }

  void _write(String key, String? value) {
    try {
      final device = ref.read(localStoreProvider).device;
      unawaited(value == null ? device.delete(key) : device.put(key, value));
    } on Object {
      // No store (a test): the choice lives for this run only.
    }
  }
}

/// The choice.
final appLanguageProvider =
    NotifierProvider<AppLanguageController, AppLanguage>(
      AppLanguageController.new,
    );

/// The phone's own language; a test replaces it.
final phoneLocaleProvider = Provider<Locale>(
  (ref) => PlatformDispatcher.instance.locale,
);

/// The locale the app is drawn in.
final appLocaleProvider = Provider<Locale>(
  (ref) => resolveAppLocale(
    ref.watch(appLanguageProvider),
    ref.watch(phoneLocaleProvider),
    arabicVariant: ref.watch(arabicVariantProvider),
  ),
);

/// The strings in the app's language, for code with a `ref` and no context:
/// controllers, the home-screen widget, notifications.
final zadL10nProvider = Provider<ZadL10n>(
  (ref) => lookupZadL10n(ref.watch(appLocaleProvider)),
);
