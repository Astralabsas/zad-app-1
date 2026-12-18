import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/paywall/presentation/paywall_cancel_sheet.dart';
import 'package:zad/features/paywall/presentation/paywall_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';

import '../../support/quiet_household.dart';

Future<void> _openSheet(
  WidgetTester tester, {
  Locale locale = const Locale('ar'),
  Future<bool> Function(Uri)? openUrl,
  VoidCallback? onOpenSupport,
}) async {
  tester.view
    ..physicalSize = const Size(360, 640)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ZadTheme.light(),
      locale: locale,
      localizationsDelegates: ZadL10n.localizationsDelegates,
      supportedLocales: ZadL10n.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showPaywallCancelSheet(
              context,
              openUrl: openUrl,
              onOpenSupport: onOpenSupport,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'renders Arabic cancellation and refund guidance without overflow',
    (tester) async {
      await _openSheet(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('إدارة الاشتراك والإلغاء'), findsOneWidget);
      expect(find.text('إلغاء التجديد التلقائي في أي وقت'), findsOneWidget);
      expect(find.textContaining('٤٨ ساعة'), findsOneWidget);
      expect(find.text('فتح اشتراكات Google Play'), findsOneWidget);
      expect(find.text('التواصل مع الدعم للمساعدة'), findsOneWidget);
    },
  );

  testWidgets(
    'renders English cancellation and refund guidance without overflow',
    (tester) async {
      await _openSheet(tester, locale: const Locale('en'));
      expect(tester.takeException(), isNull);
      expect(find.text('Manage subscription & cancellation'), findsOneWidget);
      expect(find.text('Cancel auto-renewal anytime'), findsOneWidget);
      expect(find.textContaining('48 hours'), findsOneWidget);
      expect(find.text('Open Google Play Subscriptions'), findsOneWidget);
      expect(find.text('Contact Support for help'), findsOneWidget);
    },
  );

  testWidgets(
    'renders Turkish cancellation and refund guidance without overflow',
    (tester) async {
      await _openSheet(tester, locale: const Locale('tr'));
      expect(tester.takeException(), isNull);
      expect(find.text('Abonelik yönetimi ve iptal'), findsOneWidget);
      expect(find.text('Google Play Aboneliklerini Aç'), findsOneWidget);
      expect(find.text('Destek ile İletişime Geç'), findsOneWidget);
    },
  );

  testWidgets(
    'Play Subscriptions button invokes injected openUrl with Play URI',
    (tester) async {
      final opened = <Uri>[];
      await _openSheet(
        tester,
        locale: const Locale('en'),
        openUrl: (uri) async {
          opened.add(uri);
          return true;
        },
      );
      final playButton = find.byKey(
        const ValueKey<String>('paywall-cancel-open-play'),
      );
      await tester.ensureVisible(playButton);
      await tester.pumpAndSettle();
      await tester.tap(playButton);
      await tester.pumpAndSettle();
      expect(
        opened,
        <Uri>[Uri.parse('https://play.google.com/store/account/subscriptions')],
      );
    },
  );

  testWidgets(
    'shows SnackBar fallback when Play Subscriptions URL fails to open',
    (tester) async {
      await _openSheet(
        tester,
        locale: const Locale('en'),
        openUrl: (_) async => false,
      );
      final playButton = find.byKey(
        const ValueKey<String>('paywall-cancel-open-play'),
      );
      await tester.ensureVisible(playButton);
      await tester.pumpAndSettle();
      await tester.tap(playButton);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SelectableText &&
              w.data == 'https://play.google.com/store/account/subscriptions',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Support button invokes injected onOpenSupport callback',
    (tester) async {
      var supportTapped = 0;
      await _openSheet(
        tester,
        locale: const Locale('en'),
        onOpenSupport: () => supportTapped++,
      );
      final supportButton = find.byKey(
        const ValueKey<String>('paywall-cancel-open-support'),
      );
      await tester.ensureVisible(supportButton);
      await tester.pumpAndSettle();
      await tester.tap(supportButton);
      await tester.pumpAndSettle();
      expect(supportTapped, 1);
    },
  );

  testWidgets(
    'PaywallScreen renders manage/cancel trigger and opens sheet on tap',
    (tester) async {
      tester.view
        ..physicalSize = const Size(412, 2400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...quietOrbOverrides,
            adsAllowedProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: const PaywallScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final trigger = find.byKey(
        const ValueKey<String>('paywall-manage-cancel'),
      );
      expect(trigger, findsOneWidget);

      await tester.tap(trigger);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey<String>('paywall-cancel-open-play')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('paywall-cancel-open-support')),
        findsOneWidget,
      );
    },
  );
}
