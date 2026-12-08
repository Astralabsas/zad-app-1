// v2 1.2: «who lives with you» — written only on the customer's own add, with
// all three answers, through the one door.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/brain/data/household_people.dart';
import 'package:zad/shared/brain/presentation/household_people_card.dart';

import '../../support/fonts.dart';

class _People implements HouseholdPeopleRepository {
  new(this.people);

  final List<HouseholdPerson>? people;
  final List<(String, String, int)> added = <(String, String, int)>[];
  final List<String> removed = <String>[];

  @override
  Future<List<HouseholdPerson>?> list() async => people;

  @override
  Future<void> add({
    required String name,
    required String relation,
    required int age,
  }) async => added.add((name, relation, age));

  @override
  Future<void> remove(String id) async => removed.add(id);
}

void main() {
  setUpAll(loadZadFonts);

  Future<void> pump(WidgetTester tester, _People people) async {
    tester.view
      ..physicalSize = const Size(360, 740)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          householdPeopleRepositoryProvider.overrideWithValue(people),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: kZadLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(
            body: SingleChildScrollView(child: HouseholdPeopleCard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool canConfirm(WidgetTester tester) =>
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'ضيفه'))
          .onPressed !=
      null;

  testWidgets('name, age and relation are all needed before the add', (
    tester,
  ) async {
    final people = _People(<HouseholdPerson>[]);
    await pump(tester, people);
    expect(find.text('لسه ماضفتش حد.'), findsOneWidget);
    await tester.tap(find.text('ضيف فرد'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('person-name')), 'يوسف');
    await tester.enterText(find.byKey(const Key('person-age')), '٧');
    await tester.pump();
    expect(canConfirm(tester), isFalse);
    await tester.ensureVisible(find.text('ابن'));
    await tester.tap(find.text('ابن'));
    await tester.pump();
    expect(canConfirm(tester), isTrue);
    await tester.tap(find.text('ضيفه'));
    await tester.pumpAndSettle();
    expect(people.added, <(String, String, int)>[('يوسف', 'son', 7)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing the dialog writes nothing', (tester) async {
    final people = _People(<HouseholdPerson>[]);
    await pump(tester, people);
    await tester.tap(find.text('ضيف فرد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('رجوع'));
    await tester.pumpAndSettle();
    expect(people.added, isEmpty);
  });

  testWidgets('only a person the customer added can be removed', (
    tester,
  ) async {
    final people = _People(<HouseholdPerson>[
      const HouseholdPerson(id: 'f', name: 'سلمى', fromFamily: true),
      const HouseholdPerson(
        id: 'm',
        name: 'أمينة',
        relation: 'mother',
        birthYear: 1955,
      ),
    ]);
    await pump(tester, people);
    expect(find.text('أمينة · أم · مواليد 1955'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'شيله'));
    await tester.pumpAndSettle();
    expect(people.removed, <String>['m']);
  });

  testWidgets('a minor sees nothing', (tester) async {
    await pump(tester, _People(null));
    expect(find.text('مين معاك في البيت؟'), findsNothing);
  });

  test('the door gets the add and the removal; a minor reads null', () async {
    var minor = false;
    final sent = <Map<String, dynamic>>[];
    final client = SupabaseClient(
      'http://localhost',
      'anon',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        Object body = <String, dynamic>{'ok': true};
        if (request.url.path.endsWith('/rpc/zad_i_am_minor')) {
          body = minor;
        } else if (request.url.path.endsWith('/zad_household_members')) {
          expect(request.url.queryParameters['kind'], 'neq.self');
          expect(request.url.queryParameters['archived_at'], 'is.null');
          body = <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'p',
              'display_name': 'سلمى',
              'synced_from_family': true,
            },
          ];
        } else {
          expect(request.url.path, endsWith('/rpc/zad_commit_my_intent'));
          sent.add(jsonDecode(request.body) as Map<String, dynamic>);
        }
        return http.Response(
          jsonEncode(body),
          200,
          headers: <String, String>{'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final repository = SupabaseHouseholdPeopleRepository(client);
    expect((await repository.list())!.single.fromFamily, isTrue);
    minor = true;
    expect(await repository.list(), isNull);
    await repository.add(name: 'يوسف', relation: 'son', age: 7);
    await repository.remove('p');
    expect(sent.map((s) => s['p_kind']), <String>[
      'household.person_added',
      'household.person_removed',
    ]);
    expect(sent.first['p_payload'], <String, dynamic>{
      'name': 'يوسف',
      'relation': 'son',
      'age': 7,
    });
    expect(sent.last['p_payload'], <String, dynamic>{'member_id': 'p'});
  });
}
