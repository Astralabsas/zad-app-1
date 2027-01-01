/// Today's occasion, for Home's card and the brain page's day plan.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/shared/brain/domain/occasion.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/settings/data/settings_repository.dart';

/// Today's occasion on the account's calendar, or null.
final occasionTodayProvider = Provider<Occasion?>((ref) {
  final zone = tz.getLocation(ref.watch(accountTimeZoneProvider));
  final local = tz.TZDateTime.from(ref.read(nowProvider)().toUtc(), zone);
  final country = ref.watch(settingsRepositoryProvider).cached()?.country;
  return occasionOn(
    DateTime(local.year, local.month, local.day),
    country: country,
    l10n: ref.watch(zadL10nProvider),
  );
});
