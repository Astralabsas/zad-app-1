// E29: linking two homes from the family screen's card — make or enter a code,
// see the linked homes, unlink. The server decides who may.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/sync/sync_failure.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_home_links_card.dart';
import 'package:zad/shared/family/data/family_links_remote.dart';

class _Remote implements FamilyLinksRemote {
  new(this.data);
  HomeLinks data;
  String? refuse;
  final List<String> calls = <String>[];

  Future<void> _call(String what) async {
    calls.add(what);
    final reason = refuse;
    if (reason != null) throw ServerRefusal('zad_commit_my_intent', reason);
  }

  @override
  Future<HomeLinks> load() async => data;
  @override
  Future<void> invite() => _call('invite');
  @override
  Future<void> accept(String code) => _call('accept $code');
  @override
  Future<void> revoke(String linkId) => _call('revoke $linkId');

  LinkMedicines meds = (
    people: <String, List<LinkPerson>>{},
    sharedWithMe: <({String? owner, List<SharedMedicine> medicines})>[],
  );
  @override
  Future<LinkMedicines> medicines() async => meds;
  @override
  Future<void> shareMedicines(
    String linkId,
    String userId, {
    required bool on,
  }) => _call('share $linkId $userId $on');
}

const HomeLink _linked = (id: 'l1', active: true, name: 'Nour', code: null);
const HomeLink _waiting = (
  id: 'l2',
  active: false,
  name: null,
  code: 'LINK-0123456789',
);

void main() {
  Future<void> pump(WidgetTester tester, _Remote remote) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [familyLinksRemoteProvider.overrideWithValue(remote)],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('en'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(
            body: SingleChildScrollView(child: FamilyHomeLinksCard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('reads the server answer', () {
    final read = homeLinksFromJson(<String, dynamic>{
      'can_manage': true,
      'links': <dynamic>[
        <String, dynamic>{'id': 'l1', 'status': 'active', 'name': 'Nour'},
        <String, dynamic>{
          'id': 'l2',
          'status': 'pending',
          'code': 'LINK-0123456789',
        },
      ],
    });
    expect(read.canManage, isTrue);
    expect(read.links, <HomeLink>[_linked, _waiting]);
  });

  testWidgets('an adult admin creates, copies and enters codes', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final remote = _Remote((canManage: true, links: <HomeLink>[_waiting]));
    await pump(tester, remote);

    await tester.tap(find.text('Copy the code'));
    await tester.pumpAndSettle();
    expect(copied, 'LINK-0123456789');

    await tester.tap(find.text('Create a link code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I have a link code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' LINK-ABCDEF0123 ');
    await tester.tap(find.text('Link the two homes'));
    await tester.pumpAndSettle();
    expect(remote.calls, <String>['invite', 'accept LINK-ABCDEF0123']);
  });

  testWidgets('unlinking asks first', (tester) async {
    final remote = _Remote((canManage: true, links: <HomeLink>[_linked]));
    await pump(tester, remote);
    expect(find.text("Nour's home"), findsOneWidget);

    await tester.tap(find.text('Unlink'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(remote.calls, isEmpty);

    await tester.tap(find.text('Unlink'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Unlink'));
    await tester.pumpAndSettle();
    expect(remote.calls, <String>['revoke l1']);
  });

  testWidgets('medicines open only on a tap on one named person', (
    tester,
  ) async {
    final remote = _Remote((canManage: false, links: <HomeLink>[_linked]))
      ..meds = (
        people: <String, List<LinkPerson>>{
          'l1': <LinkPerson>[(userId: 'u2', name: 'Sami', shared: false)],
        },
        sharedWithMe: <({String? owner, List<SharedMedicine> medicines})>[
          (
            owner: 'Nour',
            medicines: <SharedMedicine>[
              (name: 'Panadol', dosage: null, times: '09:00', forPerson: null),
            ],
          ),
        ],
      );
    await pump(tester, remote);
    expect(find.text('Panadol · 09:00'), findsOneWidget);
    expect(remote.calls, isEmpty);

    await tester.tap(find.text('Who sees my medicines'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
    await tester.tap(find.text('Sami'));
    await tester.pumpAndSettle();
    expect(remote.calls, <String>['share l1 u2 true']);
  });

  test('reads the medicine answer', () {
    final read = linkMedicinesFromJson(<String, dynamic>{
      'links': <dynamic>[
        <String, dynamic>{
          'link_id': 'l1',
          'people': <dynamic>[
            <String, dynamic>{'user_id': 'u2', 'name': 'Sami', 'shared': true},
          ],
        },
      ],
      'shared_with_me': <dynamic>[],
    });
    expect(read.people['l1'], <LinkPerson>[
      (userId: 'u2', name: 'Sami', shared: true),
    ]);
    expect(read.sharedWithMe, isEmpty);
  });

  testWidgets('a refusal says why', (tester) async {
    final remote = _Remote((canManage: true, links: <HomeLink>[]))
      ..refuse = 'too_many_codes';
    await pump(tester, remote);
    await tester.tap(find.text('Create a link code'));
    await tester.pumpAndSettle();
    expect(
      find.text('Too many codes are waiting. Cancel one first.'),
      findsOneWidget,
    );
  });

  testWidgets('a member who may not manage only reads', (tester) async {
    await pump(tester, _Remote((canManage: false, links: <HomeLink>[_linked])));
    expect(find.text("Nour's home"), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);
  });

  testWidgets('and sees no card with nothing linked', (tester) async {
    await pump(tester, _Remote((canManage: false, links: <HomeLink>[])));
    expect(find.text('Linked homes'), findsNothing);
  });
}
