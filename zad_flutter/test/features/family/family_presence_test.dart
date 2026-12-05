// «Who is home»: the rule that turns what the phone sees into a state, the
// salted hash, and the card (off by default, sleeping, nothing for a child).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_presence_card.dart';
import 'package:zad/shared/presence/data/presence_remote.dart';
import 'package:zad/shared/presence/domain/presence.dart';

final DateTime _now = DateTime.utc(2026, 12, 5, 12);

PresenceView _view({
  bool eligible = true,
  bool share = true,
  Whereabouts state = Whereabouts.unknown,
  String? source,
  DateTime? updatedAt,
  List<HomeMember> members = const <HomeMember>[],
}) => (
  eligible: eligible,
  share: share,
  state: state,
  source: source,
  updatedAt: updatedAt,
  isHead: true,
  wifi: null,
  members: members,
);

({Whereabouts state, String source})? _decide(
  PresenceView view, {
  bool wifi = false,
  bool home = false,
  double? metres,
}) => decidePresence(
  view: view,
  hasWifi: wifi,
  onHomeWifi: home,
  metresFromHome: metres,
  homeRadius: 150,
  now: _now,
);

class _Remote implements PresenceRemote {
  new(this.current);

  PresenceView current;
  final List<String> calls = <String>[];

  @override
  Future<PresenceView> view() async => current;

  @override
  Future<void> share({required bool on}) async => calls.add('share $on');

  @override
  Future<void> set(Whereabouts state, String source) async =>
      calls.add('set ${state.name} $source');

  @override
  Future<void> saveWifi({required String salt, required String hash}) async {}
}

Future<void> _pump(WidgetTester tester, _Remote remote) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [presenceRemoteProvider.overrideWithValue(remote)],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: const Scaffold(
          body: SingleChildScrollView(child: FamilyPresenceCard()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('the home Wi-Fi or a fix inside home says «home»', () {
    expect(_decide(_view(), wifi: true, home: true)?.source, 'wifi');
    expect(_decide(_view(), metres: 40)?.state, Whereabouts.home);
    expect(_decide(_view(), metres: 900), isNull);
  });

  test('an automatic «home» is taken back to unknown, never to out', () {
    final byWifi = _view(state: Whereabouts.home, source: 'wifi');
    expect(_decide(byWifi)?.state, Whereabouts.unknown);
    expect(_decide(byWifi, metres: 900)?.state, Whereabouts.unknown);
    // Another Wi-Fi alone (a second access point at home) changes nothing.
    expect(_decide(byWifi, wifi: true), isNull);
  });

  test('a manual tap wins for an hour', () {
    PresenceView tapped(Duration ago) => _view(
      state: Whereabouts.away,
      source: 'manual',
      updatedAt: _now.subtract(ago),
    );
    expect(
      _decide(tapped(const Duration(minutes: 10)), wifi: true, home: true),
      isNull,
    );
    expect(
      _decide(tapped(const Duration(hours: 2)), wifi: true, home: true)?.state,
      Whereabouts.home,
    );
  });

  test('the hash is salted and does not depend on the letter case', () {
    expect(wifiHash('s', 'AA:BB'), wifiHash('s', 'aa:bb'));
    expect(wifiHash('s', 'aa:bb'), isNot(wifiHash('t', 'aa:bb')));
    expect(wifiHash('s', 'aa:bb'), hasLength(64));
    expect(newWifiSalt(), hasLength(32));
  });

  testWidgets('sleeping at home is said; the quick buttons write', (
    tester,
  ) async {
    final remote = _Remote(
      _view(
        members: <HomeMember>[
          (name: 'بابا', state: Whereabouts.home, sleeping: true),
        ],
      ),
    );
    await _pump(tester, remote);
    expect(find.text('في البيت — نايم 😴'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'برا البيت 🚗'));
    await tester.pumpAndSettle();
    expect(remote.calls, <String>['set away manual']);
  });

  testWidgets('not shared: no quick buttons', (tester) async {
    await _pump(tester, _Remote(_view(share: false)));
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('a child sees nothing', (tester) async {
    await _pump(tester, _Remote(_view(eligible: false)));
    expect(find.byType(Switch), findsNothing);
  });
}
