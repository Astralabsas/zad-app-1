// The one account page: six doors, and every destination the old profile,
// the avatar sheet and the settings screen offered is behind exactly one of
// them. Also a 360dp phone with 1.3x text, where nothing may overflow.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/profile/presentation/account_pages.dart';
import 'package:zad/features/profile/presentation/profile_screen.dart';
import 'package:zad/features/profile/presentation/version_line.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/profile/application/profile_controller.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/settings/domain/account_settings.dart';
import 'package:zad/shared/support/support_tools.dart';

import '../../support/quiet_household.dart';

class _Kids extends KidsModeController {
  @override
  KidsModeState build() => (manual: false, pinUnlocked: false);
}

class _Profile extends ProfileController {
  @override
  ProfileView build() => const ProfileView(name: 'محمد', shortId: 'AB12CD34');
  @override
  Future<void> refresh() async {}
}

class _Settings extends SettingsController {
  @override
  SettingsView build() =>
      const SettingsView(settings: AccountSettings(country: 'SA'));
  @override
  Future<void> refresh({bool force = false}) async {}
}

Future<void> _open(
  WidgetTester tester, {
  Size dp = const Size(430, 4000),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = dp * 2
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        supportToolsProvider.overrideWithValue(true),
        appVersionProvider.overrideWith((ref) async => '1.1.4'),
        ...quietOrbOverrides,
        kidsModeProvider.overrideWith(_Kids.new),
        familyControllerProvider.overrideWith(QuietFamily.new),
        profileControllerProvider.overrideWith(_Profile.new),
        settingsControllerProvider.overrideWith(_Settings.new),
        attemptsBalanceProvider.overrideWith((ref) async => null),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const ProfileScreen(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // door -> the rows inside it, each of which must be there exactly once.
  const pages = <String, List<String>>{
    'بياناتي': [
      'تعديل الملف الشخصي',
      'إدارة العيلة',
      'هدف حياة جديد',
      'الإنجازات والرتب',
    ],
    'الإشعارات والأذونات': [
      'تنبيهات المساعد الذكي',
      'بوت زاد على تليجرام',
      'نغمة المنبّه',
      'زاد يقرا من إيه؟',
      'أماكنك وتنبيهات الشارع',
    ],
    'الخصوصية والأمان': [
      'حاجتي أنا',
      'حالتي الصحية',
      'زاد عارف عني إيه',
      'اللي زاد عمله ليك',
      'نمط استهلاكك',
      'أمان وخصوصية بيتك',
      'تصدير بياناتي',
      'حذف الحساب',
    ],
    'تعرّف على زاد': ['فيديو عن زاد', 'جولة في زاد', 'تشخيص الأتمتة'],
    'الإعدادات': [
      'كل الإعدادات',
      'الإعدادات الإقليمية',
      'الميزانية وطرق الدفع',
      'كشف الحساب',
      'رفيق زاد',
    ],
  };

  testWidgets('every destination is behind exactly one door', (tester) async {
    final before = ZadScreens.worldScreen;
    addTearDown(() => ZadScreens.worldScreen = before);
    ZadScreens.worldScreen = (_) => (_) async {};
    await _open(tester);
    for (final MapEntry(:key, :value) in pages.entries) {
      await tester.tap(find.text(key));
      await _settle(tester);
      for (final row in value) {
        expect(find.text(row), findsOneWidget, reason: '$row under $key');
      }
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await _settle(tester);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the phone rows open their screens', (tester) async {
    final hit = <String>[];
    final before = ZadScreens.worldScreen;
    addTearDown(() => ZadScreens.worldScreen = before);
    ZadScreens.worldScreen = (w) =>
        (_) async => hit.add(w.name);
    ZadScreens.showAppChoice = (_) async => hit.add('apps');
    await _open(tester);
    await tester.tap(find.text('الإشعارات والأذونات'));
    await _settle(tester);
    await tester.tap(find.text('زاد يقرا من إيه؟'));
    await _settle(tester);
    await tester.tap(find.text('أماكنك وتنبيهات الشارع'));
    await _settle(tester);
    expect(hit, <String>['apps', 'places']);
    await tester.tap(find.text('نغمة المنبّه'));
    await _settle(tester);
    expect(find.byType(AlarmTonePage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('doors that are slots call their screens', (tester) async {
    final hit = <String>[];
    ZadScreens.showPaywallScreen = (_) async => hit.add('paywall');
    ZadScreens.showSettingsScreen = (_) async => hit.add('settings');
    ZadScreens.showHelpSupportScreen = (_) async => hit.add('help');
    ZadScreens.showGuidedTour = (_) async => hit.add('tour');
    ZadScreens.showMemoryScreen = (_) async => hit.add('memory');
    ZadScreens.showTelegramBotSheet = (_) async => hit.add('telegram');
    await _open(tester);
    await tester.tap(find.text('الاشتراك والمحاولات'));
    await _settle(tester);

    Future<void> through(String door, String row) async {
      await tester.tap(find.text(door));
      await _settle(tester);
      await tester.ensureVisible(find.text(row));
      await tester.tap(find.text(row));
      await _settle(tester);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await _settle(tester);
    }

    await through('الإشعارات والأذونات', 'بوت زاد على تليجرام');
    await through('الخصوصية والأمان', 'زاد عارف عني إيه');
    await through('تعرّف على زاد', 'جولة في زاد');
    // Support is one tap from the page, as in the old app.
    await tester.tap(find.text('الدعم الفني'));
    await _settle(tester);
    await through('الإعدادات', 'كل الإعدادات');
    expect(hit, <String>[
      'paywall',
      'telegram',
      'memory',
      'tour',
      'help',
      'settings',
    ]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a 360dp phone at 1.3x text: no overflow, sign-out reachable', (
    tester,
  ) async {
    await _open(tester, dp: const Size(360, 640), textScale: 1.3);
    expect(tester.takeException(), isNull);
    for (final door in pages.keys) {
      await tester.ensureVisible(find.text(door));
      await tester.tap(find.text(door));
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: door);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await _settle(tester);
    }
    final signOut = find.text('تسجيل الخروج');
    await tester.scrollUntilVisible(
      signOut,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(signOut, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('seven taps in a row on the version open support tools', (
    tester,
  ) async {
    await _open(tester);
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
}
