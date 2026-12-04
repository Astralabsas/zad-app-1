// Learned notification items are private until the owner says yes, per
// member; the yes can be taken back.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/family/presentation/notification_sharing.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/notification_sharing_remote.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

import '../../support/quiet_household.dart';

class _Remote implements NotificationSharingRemote {
  new({
    this.sharing = (ask: const <String>[], allowed: const <String>[]),
    this.shared = const <SharedNotificationItem>[],
  });

  final NotificationSharing sharing;
  final List<SharedNotificationItem> shared;
  final List<String> calls = <String>[];

  @override
  Future<NotificationSharing> mine() async => sharing;

  @override
  Future<void> set(String viewerId, {required bool allow}) async =>
      calls.add('set $viewerId $allow');

  @override
  Future<List<SharedNotificationItem>> items(String ownerId) async => shared;
}

Future<void> _pump(WidgetTester tester, _Remote remote, Widget child) =>
    tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationSharingRemoteProvider.overrideWithValue(remote),
          familyControllerProvider.overrideWith(QuietFamily.new),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: Scaffold(body: child),
        ),
      ),
    );

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  testWidgets('a question is answered, and a yes stopped', (tester) async {
    final remote = _Remote(
      sharing: (ask: <String>['mom'], allowed: <String>['dad']),
    );
    await _pump(tester, remote, const NotificationSharingCard());
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey<String>('notif-share-yes-mom')));
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey<String>('notif-share-stop-dad')),
    );
    await tester.pump();
    expect(remote.calls, <String>['set mom true', 'set dad false']);
  });

  testWidgets('nothing to ask and nobody allowed: no card', (tester) async {
    await _pump(tester, _Remote(), const NotificationSharingCard());
    await tester.pump();
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('a member sees only what was shared', (tester) async {
    final section = SharedNotificationItemsSection(
      ownerId: 'dad',
      builder: (child) => child,
    );
    await _pump(
      tester,
      _Remote(shared: <SharedNotificationItem>[(title: 'اجتماع', at: null)]),
      section,
    );
    await tester.pump();
    expect(find.text('• اجتماع'), findsOneWidget);
  });

  test('a private answer is an empty list; offers carry their store', () {
    expect(
      sharedItemsFromJson(<String, dynamic>{'ok': false, 'reason': 'private'}),
      isEmpty,
    );
    final items = sharedItemsFromJson(<String, dynamic>{
      'ok': true,
      'life_events': <dynamic>[
        <String, dynamic>{'title': 'ميعاد', 'event_at': null},
      ],
      'offers': <dynamic>[
        <String, dynamic>{'item': 'لبن', 'store': 'كارفور'},
      ],
    });
    expect(items.map((i) => i.title), <String>['ميعاد', 'لبن — كارفور']);
  });
}
