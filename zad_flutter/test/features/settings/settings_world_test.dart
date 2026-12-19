// The settings world: five groups, every control still reachable, the state
// line from real data, and the sounds switch still working.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/settings/presentation/settings_screen.dart';
import 'package:zad/features/settings/presentation/version_line.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/companion/application/fourth_wall.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/seasons/season_controller.dart';
import 'package:zad/shared/seasons/season_theme.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/settings/domain/account_settings.dart';
import 'package:zad/shared/support/support_tools.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Settings extends SettingsController {
  new(this.settings);
  final AccountSettings? settings;
  @override
  SettingsView build() => SettingsView(settings: settings);
  @override
  Future<void> refresh({bool force = false}) async {}
}

class _Wall extends FourthWallEnabledController {
  @override
  bool build() => true;
  @override
  void set({required bool enabled}) => state = enabled;
}

class _Season extends SeasonPrefsController {
  @override
  SeasonPrefs build() => const SeasonPrefs();
  @override
  void setEnabled({required bool enabled}) =>
      state = SeasonPrefs(enabled: enabled, chosen: state.chosen);
  @override
  void setChosen(ZadSeason season, {required bool on}) {
    final next = <ZadSeason>{...state.chosen};
    on ? next.add(season) : next.remove(season);
    state = SeasonPrefs(enabled: state.enabled, chosen: next);
  }

  @override
  void setCountryOccasions({required bool on}) => state = SeasonPrefs(
    enabled: state.enabled,
    chosen: state.chosen,
    countryOccasions: on,
  );
}

class _Bank extends BankAccessController {
  @override
  BankAccessState build() => const BankAccessState(granted: false, pending: 0);
  @override
  Future<void> refresh() async {}
}

Widget _app(AccountSettings? settings) {
  ZadSlots.alertsSettingsSection = () => const Text('slot-alerts');
  ZadSlots.streetAlertsSection = () => const Text('slot-street');
  ZadSlots.keepAliveGuide = () => const Text('slot-keepalive');
  ZadSlots.signOutTile = () => const ListTile(title: Text('تسجيل الخروج'));
  return ProviderScope(
    overrides: <Override>[
      ...quietOrbOverrides,
      settingsControllerProvider.overrideWith(() => _Settings(settings)),
      bankAccessControllerProvider.overrideWith(_Bank.new),
      fourthWallEnabledProvider.overrideWith(_Wall.new),
      seasonPrefsProvider.overrideWith(_Season.new),
      attemptsBalanceProvider.overrideWith((ref) async => null),
      appVersionProvider.overrideWith((ref) async => '1.1.4'),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ZadTheme.light(),
      locale: const Locale('ar'),
      supportedLocales: ZadL10n.supportedLocales,
      localizationsDelegates: ZadL10n.localizationsDelegates,
      home: const SettingsScreen(),
    ),
  );
}

Future<void> _open(WidgetTester tester, Widget app, {double h = 7600}) async {
  tester.view
    ..physicalSize = Size(860, h)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(app);
  await tester.pump(const Duration(milliseconds: 400));
}

const AccountSettings _sa = AccountSettings(
  country: 'SA',
  currency: 'ر.س',
  monthlyLimit: 8000,
  cycleStartDay: 25,
);

void main() {
  testWidgets('the brain health row opens ZadScreens.showBrainHealth', (
    tester,
  ) async {
    var opened = 0;
    ZadScreens.showBrainHealth = (_) async => opened++;
    await _open(tester, _app(_sa));
    final row = find.byKey(const ValueKey<String>('brain-health'));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pump();
    expect(opened, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('five groups, every control, and a state line of real data', (
    tester,
  ) async {
    await _open(tester, _app(_sa));
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('السعودية · 8,000 ر.س'), findsOneWidget);
    for (final g in <String>[
      'الفلوس',
      'رفيق زاد',
      'الأصوات واللغة',
      'الإعلانات والخصوصية',
      'الحساب',
    ]) {
      expect(find.text(g), findsOneWidget, reason: g);
    }
    for (final r in <String>[
      'السقف الشهري',
      'يوم الراتب',
      'يوم 25 من كل شهر',
      'السماح بقراءة الإشعارات',
      'فعّلها خطوة بخطوة',
      'أصوات الواجهة',
      'الإعلانات',
      'الشروط والأحكام',
      'اللي زاد اتعلّمه',
      'slot-alerts',
      'slot-street',
      'slot-keepalive',
      'تسجيل الخروج',
    ]) {
      expect(find.text(r), findsOneWidget, reason: r);
    }
    expect(find.byKey(const ValueKey<String>('pet-calls')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('fourth-wall')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('food-pattern')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('app-language')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the Zado speech switch flips the fourth-wall flag', (
    tester,
  ) async {
    await _open(tester, _app(_sa));
    final key = find.byKey(const ValueKey<String>('fourth-wall'));
    final container = ProviderScope.containerOf(tester.element(key));
    expect(container.read(fourthWallEnabledProvider), isTrue);
    await tester.ensureVisible(key);
    await tester.tap(key);
    await tester.pump();
    expect(container.read(fourthWallEnabledProvider), isFalse);
    expect(tester.widget<SwitchListTile>(key).value, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the seasonal look switch turns it off and picks occasions', (
    tester,
  ) async {
    await _open(tester, _app(_sa));
    final key = find.byKey(const ValueKey<String>('season-look'));
    final container = ProviderScope.containerOf(tester.element(key));
    expect(container.read(seasonPrefsProvider).enabled, isTrue);
    final xmas = find.byKey(const ValueKey<String>('season-christmas'));
    await tester.ensureVisible(xmas);
    await tester.tap(xmas);
    await tester.pump();
    expect(container.read(seasonPrefsProvider).chosen, {ZadSeason.newYear});
    final own = find.byKey(const ValueKey<String>('season-country'));
    await tester.ensureVisible(own);
    await tester.tap(own);
    await tester.pump();
    expect(container.read(seasonPrefsProvider).countryOccasions, isFalse);
    await tester.ensureVisible(key);
    await tester.tap(key);
    await tester.pump();
    expect(container.read(seasonPrefsProvider).enabled, isFalse);
    expect(xmas, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('seven taps in a row on the version open support tools', (
    tester,
  ) async {
    await _open(tester, _app(_sa));
    final line = find.text('الإصدار 1.1.4');
    await tester.scrollUntilVisible(
      line,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    final container = ProviderScope.containerOf(tester.element(line));
    Future<void> tap(int times) async {
      for (var i = 0; i < times; i++) {
        await tester.tap(line);
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.ensureVisible(line);
    await tap(kSupportTaps - 1);
    // A pause starts the count again.
    await tester.pump(const Duration(seconds: 3));
    await tap(kSupportTaps - 1);
    expect(container.read(supportUnlockProvider), isFalse);
    await tap(1);
    expect(container.read(supportUnlockProvider), isTrue);
    expect(find.textContaining('وضع التشخيص اتفتح'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('prefs round-trip through their stored text', () {
    const p = SeasonPrefs(enabled: false, chosen: {ZadSeason.newYear});
    final back = SeasonPrefsController.decode(SeasonPrefsController.encode(p));
    expect(back.enabled, isFalse);
    expect(back.chosen, {ZadSeason.newYear});
    expect(SeasonPrefsController.decode(null).enabled, isTrue);
    expect(SeasonPrefsController.decode('junk').chosen.length, 2);
    expect(back.countryOccasions, isTrue);
    const off = SeasonPrefs(countryOccasions: false);
    expect(
      SeasonPrefsController.decode(SeasonPrefsController.encode(off))
          .countryOccasions,
      isFalse,
    );
  });

  testWidgets('nothing set yet says so instead of showing a zero', (
    tester,
  ) async {
    await _open(tester, _app(null));
    expect(find.text('لسه متحددش'), findsWidgets);
    expect(find.text('من أول الشهر (لسه مش متحدد)'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('screenshot: the settings world', (tester) async {
    await loadZadFonts();
    await _open(tester, _app(_sa), h: 3400);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../build/screens/world_settings.png'),
    );
    await tester.pumpWidget(const SizedBox());
  }, skip: Platform.environment['ZAD_SCREENS'] != '1');
}
