// A shop alert is only ever a notification: with the permission off, street
// alerts say so and offer the fix instead of claiming all is well.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/places/application/street_alerts_controller.dart';
import 'package:zad/features/places/presentation/street_alerts_section.dart';
import 'package:zad/shared/alerts/application/notification_access.dart';

class _Alerts extends StreetAlertsController {
  new(this.status);

  final StreetAlertsStatus status;

  @override
  StreetAlertsView build() => StreetAlertsView(status: status);
}

void main() {
  var asked = 0;
  var looked = 0;

  Future<ZadL10n> pump(
    WidgetTester tester,
    NotificationStand stand, {
    StreetAlertsStatus status = StreetAlertsStatus.on,
  }) async {
    asked = 0;
    looked = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          streetAlertsControllerProvider.overrideWith(() => _Alerts(status)),
          notificationStandProvider.overrideWithValue(stand),
          enableNotificationsProvider.overrideWithValue(() async => asked++),
          refreshNotificationStandProvider.overrideWithValue(
            () async => looked++,
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: const Scaffold(
            body: SingleChildScrollView(child: StreetAlertsSection()),
          ),
        ),
      ),
    );
    await tester.pump();
    return ZadL10n.of(tester.element(find.byType(StreetAlertsSection)));
  }

  for (final stand in <NotificationStand>[
    NotificationStand.denied,
    NotificationStand.blocked,
  ]) {
    testWidgets('$stand: says why and asks for notifications', (tester) async {
      final l = await pump(tester, stand);
      expect(find.text(l.placesNeedNotifications), findsOneWidget);
      await tester.tap(
        find.widgetWithText(FilledButton, l.placesAllowNotifications),
      );
      await tester.pump();
      expect(asked, 1);
    });
  }

  for (final stand in <NotificationStand>[
    NotificationStand.granted,
    NotificationStand.unknown,
  ]) {
    testWidgets('$stand: no notifications blocker', (tester) async {
      final l = await pump(tester, stand);
      expect(find.text(l.placesNeedNotifications), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
    });
  }

  testWidgets('switched off: nothing to fix yet', (tester) async {
    final l = await pump(
      tester,
      NotificationStand.denied,
      status: StreetAlertsStatus.off,
    );
    expect(find.text(l.placesNeedNotifications), findsNothing);
  });

  testWidgets('back from the system page: the permission is read again', (
    tester,
  ) async {
    await pump(tester, NotificationStand.denied);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(looked, 1);
  });
}
