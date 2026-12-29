/// The app's language for code that runs with no provider graph: the
/// background isolates that build notifications while the app is closed.
///
/// The app writes the locale it is drawn in to the `device` box; a background
/// isolate reads a snapshot of that box's file. It never opens the box itself:
/// Hive is not made for two isolates, and opening can rewrite the file.
library;

import 'dart:io';
import 'dart:ui' show Locale;

import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';

const String _key = 'app_locale';

/// Keeps [locale] where a background isolate can read it.
Future<void> saveDeviceLocale(Box<String> device, Locale locale) =>
    device.put(_key, locale.toLanguageTag());

/// Reads [key] from a snapshot of the `device` box file without opening the
/// box itself. Returns null when the key is missing or the file cannot be read.
Future<String?> readDeviceBoxSnapshot(String key) async {
  try {
    final directory = await getApplicationDocumentsDirectory();
    final bytes = await File('${directory.path}/${ZadBoxes.device}.hive')
        .readAsBytes();
    final snapshot = await Hive.openBox<String>(
      '${ZadBoxes.device}_snapshot',
      bytes: bytes,
    );
    try {
      return snapshot.get(key);
    } finally {
      await snapshot.close();
    }
  } on Object {
    // Nothing saved yet, or no file system here.
    return null;
  }
}

/// The strings of the saved locale; Arabic when there is none to read.
Future<ZadL10n> loadDeviceStrings() async {
  final tag = await readDeviceBoxSnapshot(_key);
  if (tag != null) {
    final parts = tag.split('-');
    return lookupZadL10n(
      Locale(parts.first, parts.length > 1 ? parts.last : null),
    );
  }
  return lookupZadL10n(const Locale('ar'));
}
