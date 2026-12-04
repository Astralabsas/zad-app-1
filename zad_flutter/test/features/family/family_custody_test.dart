// E29: where a child stays between two linked homes — the card on a 360dp
// phone with large text: today and the next handover, approving the exact
// version, proposing, stopping. The server decides who may.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/core/data/sync/sync_failure.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_custody_card.dart';
import 'package:zad/shared/family/data/custody_remote.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

class _Remote implements CustodyRemote {
  new(this.data);
  Custody data;
  String? refuse;
  final List<String> calls = <String>[];

  Future<void> _call(String what) async {
    calls.add(what);
    final reason = refuse;
    if (reason != null) throw ServerRefusal('zad_commit_my_intent', reason);
  }

  @override
  Future<Custody> load() async => data;
  @override
  Future<void> propose({
    required String days,
    required String handover,
    required String timezone,
    required String anchor,
    String? linkId,
    ChildPick? child,
    String? childId,
  }) => _call(
    'propose $linkId $childId ${child?.memberId} ${child?.name} '
    '$days $handover $timezone',
  );
  @override
  Future<void> confirm(String scheduleId, {ChildPick? child}) =>
      _call('confirm $scheduleId ${child?.memberId} ${child?.name}');
  @override
  Future<void> decline(String scheduleId) => _call('decline $scheduleId');
  @override
  Future<void> stop(String childId) => _call('stop $childId');
}

const CustodyVersion _v = (
  id: 's1',
  days: 'oootttt',
  cycleStart: '2027-01-02',
  handover: '18:00',
  timezone: 'Africa/Cairo',
);

Custody _custody({
  List<CustodyChild> children = const <CustodyChild>[],
  bool canManage = true,
  List<Named> myChildren = const <Named>[],
}) => (
  canManage: canManage,
  links: canManage ? <Named>[(id: 'l1', name: 'Nour')] : <Named>[],
  myChildren: myChildren,
  children: children,
);

CustodyChild _child({
  bool active = true,
  bool todayOurs = false,
  CustodyPending? pending,
  bool needsChild = false,
}) => (
  id: 'c1',
  homeName: 'Nour',
  name: 'Sami',
  needsChild: needsChild,
  active: active
      ? (
          version: _v,
          todayOurs: todayOurs,
          next: '2027-01-09T18:00',
          nextOurs: !todayOurs,
        )
      : null,
  pending: pending,
);

void main() {
  setUpAll(tz_data.initializeTimeZones);

  Future<void> pump(
    WidgetTester tester,
    _Remote remote, {
    String language = 'en',
  }) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          custodyRemoteProvider.overrideWithValue(remote),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: Locale(language),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const Scaffold(
            body: SingleChildScrollView(child: FamilyCustodyCard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  test('reads the server answer', () {
    final read = custodyFromJson(<String, dynamic>{
      'can_manage': true,
      'links': <dynamic>[
        <String, dynamic>{'link_id': 'l1', 'name': 'Nour'},
      ],
      'my_children': <dynamic>[
        <String, dynamic>{'member_id': 'm1', 'name': 'Sami'},
      ],
      'children': <dynamic>[
        <String, dynamic>{
          'child_id': 'c1',
          'home_name': 'Nour',
          'child_name': 'Sami',
          'needs_child': false,
          'active': <String, dynamic>{
            'schedule_id': 's1',
            'days': 'oootttt',
            'cycle_start': '2027-01-02',
            'handover': '18:00',
            'timezone': 'Africa/Cairo',
            'today': 'theirs',
            'next': '2027-01-09T18:00',
            'next_home': 'ours',
          },
          'pending': null,
        },
      ],
    });
    expect(read.links, <Named>[(id: 'l1', name: 'Nour')]);
    expect(read.myChildren, <Named>[(id: 'm1', name: 'Sami')]);
    expect(read.children, <CustodyChild>[_child()]);
  });

  testWidgets('says where the child is and when the handover is', (
    tester,
  ) async {
    await pump(
      tester,
      _Remote(_custody(canManage: false, children: [_child()])),
    );
    expect(find.text("Sami is at Nour's home today"), findsOneWidget);
    expect(
      find.text('Next handover to our home: Sat, Jan 9 6:00 PM'),
      findsOneWidget,
    );
    expect(find.byType(TextButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('draws nothing for who may see nothing', (tester) async {
    await pump(tester, _Remote(_custody(canManage: false)));
    expect(find.text('Where the child stays'), findsNothing);
  });

  testWidgets('the other home approves the version it sees, naming its child', (
    tester,
  ) async {
    final remote = _Remote(
      _custody(
        children: [
          _child(
            active: false,
            needsChild: true,
            pending: (version: _v, mine: false),
          ),
        ],
      ),
    );
    await pump(tester, remote);
    expect(find.text('Stop the schedule'), findsNothing);
    await tap(tester, find.text('Approve'));
    final approve = find.widgetWithText(FilledButton, 'Approve');
    expect(tester.widget<FilledButton>(approve).onPressed, isNull);
    await tester.enterText(find.byType(TextField), ' Adam ');
    await tester.pumpAndSettle();
    await tap(tester, approve);
    expect(remote.calls, <String>['confirm s1 null Adam']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a stale version says so, and declining declines it', (
    tester,
  ) async {
    final remote = _Remote(
      _custody(children: [_child(pending: (version: _v, mine: false))]),
    )..refuse = 'stale_version';
    await pump(tester, remote);
    await tap(tester, find.text('Approve'));
    expect(
      find.text('The proposal changed. Look at the latest one.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Decline'));
    expect(remote.calls, <String>['confirm s1 null null', 'decline s1']);
  });

  testWidgets('proposing needs a child and a day for each home', (
    tester,
  ) async {
    final remote = _Remote(
      _custody(myChildren: <Named>[(id: 'm1', name: 'Sami')]),
    );
    await pump(tester, remote);
    await tap(tester, find.text('Propose a schedule'));
    final send = find.widgetWithText(FilledButton, 'Send the proposal');
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await tap(tester, find.byKey(const ValueKey<String>('custody-day-6')));
    await tap(tester, send);
    expect(remote.calls, <String>[
      'propose l1 null m1 null oooooot 18:00 Africa/Cairo',
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a change repeats the week into two, and stopping asks first', (
    tester,
  ) async {
    final remote = _Remote(_custody(children: [_child(todayOurs: true)]));
    await pump(tester, remote);
    expect(find.text('Sami is at our home today'), findsOneWidget);
    await tap(tester, find.text('Propose a change'));
    await tap(tester, find.text('Two weeks'));
    await tap(tester, find.widgetWithText(FilledButton, 'Send the proposal'));
    await tap(tester, find.text('Stop the schedule'));
    await tap(tester, find.text('Cancel'));
    await tap(tester, find.text('Stop the schedule'));
    await tap(tester, find.widgetWithText(FilledButton, 'Stop the schedule'));
    expect(remote.calls, <String>[
      'propose null c1 null null oootttt'
          'oootttt 18:00 Africa/Cairo',
      'stop c1',
    ]);
  });

  testWidgets('fits in Arabic with a pending change', (tester) async {
    await pump(
      tester,
      _Remote(
        _custody(
          children: [
            _child(
              pending: (
                version: (
                  id: 's2',
                  days:
                      'oooooootttttt'
                      't',
                  cycleStart: '2027-01-02',
                  handover: '09:30',
                  timezone: 'America/Argentina/Buenos_Aires',
                ),
                mine: false,
              ),
            ),
          ],
        ),
      ),
      language: 'ar',
    );
    expect(find.text('جدول الإقامة'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tap(tester, find.text('اقترح تعديل'));
    expect(tester.takeException(), isNull);
  });
}
