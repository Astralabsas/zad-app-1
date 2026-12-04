/// The language sheet: one list for every place that offers the switch.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/l10n.dart';

/// Each language under its own name, so it can be found from any other.
Map<AppLanguage, String> languageNames(ZadL10n l10n) => <AppLanguage, String>{
  AppLanguage.arabic: l10n.languageArabic,
  AppLanguage.english: l10n.languageEnglish,
  AppLanguage.turkish: l10n.languageTurkish,
};

/// The language the app is drawn in, as a choice.
AppLanguage shownLanguage(Locale locale) => switch (locale.languageCode) {
  'en' => AppLanguage.english,
  'tr' => AppLanguage.turkish,
  _ => AppLanguage.arabic,
};

/// Asks which language, and switches to it.
Future<void> showLanguagePicker(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final shown = shownLanguage(Localizations.localeOf(context));
  final choice = await showModalBottomSheet<AppLanguage>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final MapEntry(:key, :value) in languageNames(
            context.l10n,
          ).entries)
            ListTile(
              key: ValueKey<String>('language-${key.name}'),
              title: Text(value),
              selected: key == shown,
              trailing: key == shown ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop(key),
            ),
        ],
      ),
    ),
  );
  if (choice != null) {
    container.read(appLanguageProvider.notifier).choose(choice);
  }
}
