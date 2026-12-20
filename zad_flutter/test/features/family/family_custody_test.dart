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
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/family/data/custody_remote.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_slots.dart';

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
  @override
  Future<void> delegate(String childId, String until) =>
      _call('delegate $childId $until');
  @override
  Future<void> acceptDelegation(String delegationId) =>
      _call('accept $delegationId');
  @override
  Future<void> declineDelegation(String delegationId) =>
      _call('turn down $delegationId');
  @override
  Future<void> stopDelegation(String delegationId) =>
      _call('end $delegationId');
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
  bool canMessage = false,
  List<Named> myChildren = const <Named>[],
}) => (
  canManage: canManage,
  canMessage: canMessage,
  links: canManage ? <Named>[(id: 'l1', name: 'Nour')] : <Named>[],
  myChildren: myChildren,
  children: children,
);

CustodyChild _child({
  bool active = true,
  bool todayOurs = false,
  CustodyPending? pending,
  bool needsChild = false,
  CustodyDelegation? delegation,
  bool canDelegate = false,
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
  delegation: delegation,
  canDelegate: canDelegate,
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
          'delegation': <String, dynamic>{
            'delegation_id': 'd1',
            'status': 'pending',
            'until': '2027-01-12',
            'ours': true,
            'mine': false,
          },
          'can_delegate': false,
        },
      ],
    });
    expect(read.links, <Named>[(id: 'l1', name: 'Nour')]);
    expect(read.myChildren, <Named>[(id: 'm1', name: 'Sami')]);
    expect(read.children, <CustodyChild>[
      _child(
        delegation: (
          id: 'd1',
          pending: true,
          until: '2027-01-12',
          ours: true,
          mine: false,
        ),
      ),
    ]);
  });

  CustodyDelegation offer({
    bool pending = true,
    bool ours = false,
    bool mine = true,
  }) =>
      (id: 'd1', pending: pending, until: '2027-01-12', ours: ours, mine: mine);

  group('message the other parent', () {
    const label = 'Message the other parent about Sami';

    testWidgets('shows only with an active schedule and the flag on', (
      tester,
    ) async {
      await pump(
        tester,
        _Remote(_custody(canMessage: true, children: [_child()])),
      );
      expect(find.text(label), findsOneWidget);
    });

    testWidgets('hides without an active schedule', (tester) async {
      await pump(
        tester,
        _Remote(
          _custody(
            canMessage: true,
            children: [
              _child(active: false, pending: (version: _v, mine: true)),
            ],
          ),
        ),
      );
      expect(find.text(label), findsNothing);
    });

    testWidgets('hides when the flag is off', (tester) async {
      await pump(tester, _Remote(_custody(children: [_child()])));
      expect(find.text(label), findsNothing);
    });

    testWidgets('opens the chat with the draft and sends nothing', (
      tester,
    ) async {
      ZadSlots.chatScreen = () => const Scaffold(body: Text('chat'));
      final remote = _Remote(_custody(canMessage: true, children: [_child()]));
      late ProviderContainer container;
      await pump(tester, remote);
      container = ProviderScope.containerOf(
        tester.element(find.byType(FamilyCustodyCard)),
      );
      await tap(tester, find.text(label));
      expect(find.text('chat'), findsOneWidget);
      expect(
        container.read(chatPrefillProvider),
        'Message the other parent about Sami:',
      );
      expect(remote.calls, isEmpty);
    });
  });

  testWidgets('delegating sends the picked last day', (tester) async {
    final remote = _Remote(_custody(children: [_child(canDelegate: true)]));
    await pump(tester, remote);
    await tap(tester, find.text('Hand responsibility to the other home'));
    await tap(tester, find.text('OK'));
    expect(remote.calls.single, matches(r'^delegate c1 \d{4}-\d\d-\d\d$'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the other home takes a delegation on or turns it down', (
    tester,
  ) async {
    final remote = _Remote(
      _custody(children: [_child(delegation: offer(ours: true, mine: false))]),
    );
    await pump(tester, remote);
    expect(
      find.text(
        'The other home asks you to be responsible for Sami to the end of '
        'Tue, Jan 12',
      ),
      findsOneWidget,
    );
    await tap(tester, find.text('Take it on'));
    await tap(tester, find.text('Turn it down'));
    expect(remote.calls, <String>['accept d1', 'turn down d1']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an offer is withdrawn, a running one ended', (tester) async {
    final waiting = _Remote(_custody(children: [_child(delegation: offer())]));
    await pump(tester, waiting);
    await tap(tester, find.text('Withdraw the offer'));
    expect(waiting.calls, <String>['end d1']);

    await tester.pumpWidget(const SizedBox.shrink());
    final running = _Remote(
      _custody(
        children: [
          _child(delegation: offer(pending: false, ours: true, mine: false)),
        ],
      ),
    );
    await pump(tester, running);
    expect(
      find.text('Delegated to our home to the end of Tue, Jan 12'),
      findsOneWidget,
    );
    await tap(tester, find.text('End the delegation'));
    expect(running.calls, <String>['end d1']);
  });

  testWidgets('a non-admin only reads a delegation', (tester) async {
    await pump(
      tester,
      _Remote(
        _custody(
          canManage: false,
          children: [_child(delegation: offer(pending: false))],
        ),
      ),
    );
    expect(
      find.text('Delegated to the other home to the end of Tue, Jan 12'),
      findsOneWidget,
    );
    expect(find.byType(TextButton), findsNothing);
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
      'propose null c1 null null ${_v.days}${_v.days} 18:00 Africa/Cairo',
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
