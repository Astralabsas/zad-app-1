// Only a switch the server would accept is offered, and a refusal is said.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/family/presentation/house_money_card.dart';
import 'package:zad/shared/family/data/house_money_remote.dart';
import 'package:zad/shared/family/domain/family.dart';

class _Remote implements HouseMoneyRemote {
  new(this.rows, {this.fails = false});

  final List<HouseMoneyHolder> rows;
  final bool fails;
  final List<(String, bool)> calls = <(String, bool)>[];

  @override
  Future<List<HouseMoneyHolder>> holders(String familyId) async => rows;

  @override
  Future<void> set(String userId, {required bool on}) async {
    if (fails) throw StateError('refused');
    calls.add((userId, on));
  }
}

FamilyMember _m(String id, [FamilyRole role = FamilyRole.member]) =>
    FamilyMember(id: 'row-$id', userId: id, role: role, alias: id);

Future<void> _pump(WidgetTester t, _Remote remote) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [houseMoneyRemoteProvider.overrideWithValue(remote)],
      child: MaterialApp(
        theme: ZadTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: HouseMoneyCard(
              family: Family(
                id: 'f',
                inviteCode: 'c',
                members: <FamilyMember>[
                  _m('me', FamilyRole.admin),
                  _m('other'),
                  _m('kid', FamilyRole.child),
                ],
              ),
              userId: 'me',
            ),
          ),
        ),
      ),
    ),
  );
  await t.pump();
}

SwitchListTile _tile(WidgetTester t, String id) =>
    t.widget(find.byKey(ValueKey<String>('house-money-$id')));

void main() {
  testWidgets('nobody holds it: only I can take it, never a child', (t) async {
    final remote = _Remote(<HouseMoneyHolder>[]);
    await _pump(t, remote);
    expect(_tile(t, 'other').onChanged, isNull);
    expect(find.byKey(const ValueKey<String>('house-money-kid')), findsNothing);
    await t.tap(find.byKey(const ValueKey<String>('house-money-me')));
    await t.pump();
    expect(remote.calls, <(String, bool)>[('me', true)]);
  });

  testWidgets('I hold it: I can give it to another adult', (t) async {
    final remote = _Remote(<HouseMoneyHolder>[(userId: 'me', grantedBy: null)]);
    await _pump(t, remote);
    await t.tap(find.byKey(const ValueKey<String>('house-money-other')));
    await t.pump();
    expect(remote.calls, <(String, bool)>[('other', true)]);
  });

  testWidgets('another holds it: neither switch is mine', (t) async {
    await _pump(
      t,
      _Remote(<HouseMoneyHolder>[(userId: 'other', grantedBy: null)]),
    );
    expect(_tile(t, 'me').onChanged, isNull);
    expect(_tile(t, 'other').onChanged, isNull);
    expect(_tile(t, 'other').value, isTrue);
  });

  testWidgets('a refusal is said', (t) async {
    await _pump(t, _Remote(<HouseMoneyHolder>[], fails: true));
    await t.tap(find.byKey(const ValueKey<String>('house-money-me')));
    await t.pump();
    expect(find.textContaining('ماتحفظش'), findsOneWidget);
  });
}
