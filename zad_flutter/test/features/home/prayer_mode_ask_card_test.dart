// Plan 4.20: prayer mode is asked once. Never asked -> the card shows; any
// answer (yes or "not now") makes it go away and is saved through the settings.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/prayer_mode_ask_card.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/settings/domain/account_settings.dart';

class _Settings extends SettingsController {
  new(this.start);
  final AccountSettings? start;
  final List<bool> saved = <bool>[];

  @override
  SettingsView build() => SettingsView(settings: start);

  @override
  Future<void> refresh({bool force = false}) async {}

  @override
  Future<bool> setPrayerMode({required bool on}) async {
    saved.add(on);
    state = SettingsView(
      settings: (start ?? const AccountSettings()).copyWith(prayerMode: on),
    );
    return true;
  }
}

Future<_Settings> _pump(WidgetTester tester, AccountSettings? start) async {
  final fake = _Settings(start);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [settingsControllerProvider.overrideWith(() => fake)],
      child: const MaterialApp(
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(body: PrayerModeAskCard()),
      ),
    ),
  );
  return fake;
}

void main() {
  testWidgets('not asked yet: shows, and "yes" saves true and hides', (
    tester,
  ) async {
    final fake = await _pump(tester, const AccountSettings());
    expect(
      find.byKey(const ValueKey<String>('prayer-mode-yes')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('prayer-mode-yes')));
    await tester.pump();
    expect(fake.saved, <bool>[true]);
    expect(find.byKey(const ValueKey<String>('prayer-mode-yes')), findsNothing);
  });

  testWidgets('"not now" saves false and hides', (tester) async {
    final fake = await _pump(tester, const AccountSettings());
    await tester.tap(find.byKey(const ValueKey<String>('prayer-mode-no')));
    await tester.pump();
    expect(fake.saved, <bool>[false]);
    expect(find.byKey(const ValueKey<String>('prayer-mode-no')), findsNothing);
  });

  testWidgets('already answered, or settings not loaded: nothing', (
    tester,
  ) async {
    await _pump(tester, const AccountSettings(prayerMode: false));
    expect(find.byKey(const ValueKey<String>('prayer-mode-yes')), findsNothing);
    await _pump(tester, null);
    expect(find.byKey(const ValueKey<String>('prayer-mode-yes')), findsNothing);
  });
}
