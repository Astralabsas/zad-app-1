// The roster's card pieces: emoji vs picture, presence, «آخر ظهور», and the
// chips that appear only when the server sent a number.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_roster_widgets.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/family_characters.dart';
import 'package:zad/shared/worlds/presentation/roster_avatar.dart';

import '../../support/shell_harness.dart';

final DateTime _now = DateTime(2026, 11, 29, 12);
final ShellHarness _harness = ShellHarness();

Future<void> _pump(WidgetTester t, RosterMember m) async {
  ZadNetworkImage.diskCache = false;
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: _harness.container('user-1'),
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Scaffold(
          body: Column(
            children: <Widget>[
              RosterAvatar(member: m, online: rosterIsOnline(m, _now)),
              RosterInfo(member: m, now: _now, openChores: 0),
            ],
          ),
        ),
      ),
    ),
  );
}

RosterMember _m({String? avatar, DateTime? seen, int? missed, int? tasks}) =>
    RosterMember(
      id: 'm1',
      userId: 'u1',
      name: 'ماما',
      isMe: false,
      kind: 'adult',
      role: 'member',
      avatar: avatar,
      lastSeenAt: seen,
      missedDoses: missed,
      openTasks: tasks,
    );

void main() {
  setUpAll(_harness.open);
  testWidgets('online under 2 minutes; chips show for non-null counts', (
    t,
  ) async {
    await _pump(
      t,
      _m(
        avatar: '🦊',
        seen: _now.subtract(const Duration(seconds: 90)),
        missed: 2,
        tasks: 0,
      ),
    );
    expect(find.text('🦊'), findsOneWidget);
    expect(find.text('متصل دلوقتي'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('roster-chip-missed')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('roster-chip-tasks')),
      findsOneWidget,
    );
  });

  testWidgets('hidden counts draw no chip; an old sighting is «آخر ظهور»', (
    t,
  ) async {
    await _pump(t, _m(seen: _now.subtract(const Duration(minutes: 10))));
    // No photo and no emoji: the member's app character, not a letter.
    expect(find.byType(FamilyCharacter), findsOneWidget);
    expect(find.textContaining('آخر ظهور'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('roster-chip-missed')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('roster-chip-tasks')),
      findsNothing,
    );
  });

  testWidgets('a picture URL is an image, never shown as text', (t) async {
    await _pump(t, _m(avatar: 'https://x.test/a.png'));
    expect(find.byType(ZadNetworkImage), findsOneWidget);
    expect(find.text('https://x.test/a.png'), findsNothing);
    expect(find.text('لسه ماظهرش'), findsOneWidget);
  });
}
