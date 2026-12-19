// The family council card: hidden when off, one vote per tap with the right
// arguments, the kinds of refusal said plainly, the minor's smaller menu, a
// bad row left out, and large text without overflow.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_council_card.dart';
import 'package:zad/shared/family/data/council_remote.dart';

import '../../support/fake_council_remote.dart';

CouncilSession _open({
  String id = 'o1',
  bool canVeto = true,
  bool canResolve = false,
  String domain = 'general',
  Map<String, CouncilVote> votes = const <String, CouncilVote>{},
}) => (
  id: id,
  topic: 'Where to go',
  domain: domain,
  options: <String>['Sea', 'Luxor'],
  status: 'open',
  closesAt: DateTime.now().add(const Duration(hours: 5)),
  mine: true,
  canResolve: canResolve,
  canVeto: canVeto,
  myVotes: votes,
  voted: 1,
  members: 3,
  decision: null,
  iGaveWay: false,
  canRate: false,
  outcome: null,
);

CouncilSession _done({
  bool gaveWay = false,
  String domain = 'general',
  bool canRate = false,
}) => (
  id: 'r1',
  topic: 'Friday dinner',
  domain: domain,
  options: <String>['Koshari', 'Pizza'],
  status: 'resolved',
  closesAt: null,
  mine: false,
  canResolve: false,
  canVeto: false,
  myVotes: <String, CouncilVote>{},
  voted: 3,
  members: 3,
  decision: 'Koshari',
  iGaveWay: gaveWay,
  canRate: canRate,
  outcome: null,
);

CouncilState _state(
  List<CouncilSession> sessions, {
  bool enabled = true,
  bool inFamily = true,
  bool protected = true,
}) => (
  enabled: enabled,
  inFamily: inFamily,
  canOpenProtected: protected,
  sessions: sessions,
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    FakeCouncilRemote remote, {
    double scale = 1.3,
    Brightness brightness = Brightness.light,
    bool generalOnly = false,
  }) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [councilRemoteProvider.overrideWithValue(remote)],
        child: MaterialApp(
          theme: brightness == Brightness.light
              ? ZadTheme.light()
              : ZadTheme.dark(),
          locale: const Locale('en'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: FamilyCouncilCard(generalOnly: generalOnly),
            ),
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

  testWidgets('draws nothing when the council is off or no family', (
    tester,
  ) async {
    await pump(tester, FakeCouncilRemote(_state([_open()], enabled: false)));
    expect(find.byType(Card), findsNothing);
    expect(find.text('Open a council'), findsNothing);
    await pump(tester, FakeCouncilRemote(_state([_open()], inFamily: false)));
    expect(find.text('Open a council'), findsNothing);
  });

  testWidgets('a vote sends session, option, score and veto', (tester) async {
    final remote = FakeCouncilRemote(
      _state([
        _open(votes: {'Sea': (score: 1, veto: false)}),
      ]),
    );
    await pump(tester, remote);
    expect(find.textContaining('1 of 3 voted'), findsOneWidget);
    await tap(
      tester,
      find.byKey(const ValueKey<String>('council-vote-Luxor--1')),
    );
    expect(remote.calls, <String>['vote o1 Luxor -1 false']);
  });

  testWidgets('veto sits behind the overflow and sends veto true', (
    tester,
  ) async {
    final remote = FakeCouncilRemote(_state([_open()]));
    await pump(tester, remote);
    expect(find.text('Completely rejected'), findsNothing);
    await tap(tester, find.byKey(const ValueKey<String>('council-more-Sea')));
    await tap(tester, find.text('Completely rejected'));
    expect(remote.calls, <String>['vote o1 Sea -1 true']);
  });

  testWidgets('a minor sees no veto, and no money or health on opening', (
    tester,
  ) async {
    final remote = FakeCouncilRemote(
      _state([_open(canVeto: false)], protected: false),
    );
    await pump(tester, remote);
    expect(
      find.byKey(const ValueKey<String>('council-more-Sea')),
      findsNothing,
    );
    await tap(tester, find.byKey(const ValueKey<String>('council-open')));
    expect(find.text('General'), findsNothing);
    expect(find.text('Money'), findsNothing);
    expect(find.text('Health'), findsNothing);
  });

  testWidgets('an adult can pick money and health when opening', (
    tester,
  ) async {
    await pump(tester, FakeCouncilRemote(_state([])));
    await tap(tester, find.byKey(const ValueKey<String>('council-open')));
    expect(find.text('Money'), findsOneWidget);
    expect(find.text('Health'), findsOneWidget);
  });

  testWidgets('opening keeps the typed draft when it fails', (tester) async {
    final remote = FakeCouncilRemote(_state([]))..refuse = 'too_many_open';
    await pump(tester, remote);
    await tap(tester, find.byKey(const ValueKey<String>('council-open')));
    await tester.enterText(
      find.byKey(const ValueKey<String>('council-topic')),
      'Trip',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('council-option-0')),
      'Sea',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('council-option-1')),
      'Luxor',
    );
    await tap(tester, find.byKey(const ValueKey<String>('council-send')));
    expect(remote.calls, <String>['open Trip general Sea|Luxor 48']);
    expect(
      find.text('There are many open councils. Decide one first.'),
      findsOneWidget,
    );
    expect(find.text('Trip'), findsOneWidget);
    expect(find.text('Luxor'), findsOneWidget);
  });

  testWidgets('need_votes says how many are still needed', (tester) async {
    final remote = FakeCouncilRemote(_state([_open(canResolve: true)]))
      ..refuse = 'need_votes'
      ..have = 1
      ..need = 3;
    await pump(tester, remote);
    await tap(tester, find.byKey(const ValueKey<String>('council-resolve-o1')));
    expect(
      find.text(
        'More votes are needed: 1 of 3. Wait for the rest of the family to '
        'vote.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('tie and no_agreement each have their own message', (
    tester,
  ) async {
    final remote = FakeCouncilRemote(_state([_open(canResolve: true)]))
      ..refuse = 'tie';
    await pump(tester, remote);
    await tap(tester, find.byKey(const ValueKey<String>('council-resolve-o1')));
    expect(find.textContaining("It's a tie"), findsOneWidget);
    remote.refuse = 'no_agreement';
    await tester.pump(const Duration(seconds: 5));
    await tap(tester, find.byKey(const ValueKey<String>('council-resolve-o1')));
    await tester.pump(const Duration(seconds: 5));
    expect(find.textContaining('No option works for everyone'), findsWidgets);
  });

  testWidgets('the kind line shows only for a general decision', (
    tester,
  ) async {
    await pump(tester, FakeCouncilRemote(_state([_done(gaveWay: true)])));
    expect(find.text('Decision: Koshari'), findsOneWidget);
    expect(find.textContaining('Thank you for giving way'), findsOneWidget);
    await pump(
      tester,
      FakeCouncilRemote(_state([_done(gaveWay: true, domain: 'money')])),
    );
    expect(find.textContaining('Thank you for giving way'), findsNothing);
  });

  testWidgets('rating sends the answer', (tester) async {
    final remote = FakeCouncilRemote(_state([_done(canRate: true)]));
    await pump(tester, remote);
    await tap(
      tester,
      find.byKey(const ValueKey<String>('council-rate-yes-r1')),
    );
    expect(remote.calls, <String>['outcome r1 true']);
  });

  testWidgets('large text and dark mode do not overflow', (tester) async {
    final remote = FakeCouncilRemote(
      _state([_open(canResolve: true), _done(canRate: true, gaveWay: true)]),
    );
    await pump(tester, remote, scale: 2, brightness: Brightness.dark);
    expect(tester.takeException(), isNull);
    await tap(tester, find.byKey(const ValueKey<String>('council-open')));
    expect(tester.takeException(), isNull);
  });

  test('a malformed session is left out, not a crash', () {
    final state = councilFromJson(<String, dynamic>{
      'ok': true,
      'enabled': true,
      'in_family': true,
      'can_open_protected': false,
      'sessions': <dynamic>[
        <String, dynamic>{'id': 1, 'topic': null},
        'junk',
        <String, dynamic>{
          'id': 's1',
          'topic': 'Ok',
          'domain': 'general',
          'options': <String>['a', 'b'],
          'status': 'open',
          'my_votes': <String, dynamic>{
            'a': <String, dynamic>{'score': 1, 'veto': false},
          },
        },
      ],
    });
    expect(state.sessions.map((s) => s.id), <String>['s1']);
    expect(state.sessions.single.myVotes['a']?.score, 1);
    expect(councilFromJson('nope').enabled, isFalse);
  });

  testWidgets('kids mode keeps the plain questions and drops the money ones', (
    tester,
  ) async {
    final remote = FakeCouncilRemote(
      _state(<CouncilSession>[
        _open(id: 'plain'),
        _open(id: 'cash', domain: 'money'),
      ]),
    );
    await pump(tester, remote, generalOnly: true);
    expect(find.byKey(const ValueKey<String>('council-plain')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('council-cash')), findsNothing);
  });
}
