// «خطة البيت» on Home: the server's lines in order, «خلص» behind a tap,
// nothing without a plan, and a new read after a request is answered.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/data/home_plan_remote.dart';
import 'package:zad/features/home/presentation/home_plan_card.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/errands/data/errand_inbox.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';

const _answer = <String, dynamic>{
  'ok': true,
  'plan': <String, dynamic>{
    'attention': <String>['دوا ماما محتاج حد تاني دلوقتي، ومايتأجلش'],
    'left': <String>['يتشتري: لبن وعيش وجبنة وزبادي وبيض وطماطم وخيار'],
    'set': <String>['«توصيل ماما» الساعة 5:00 م'],
    'done': <String>['اتدفع النهارده 140 جنيه: مية'],
    'done_count': 3,
    'money': 'معاك كاش 460 جنيه بعد اللي اتدفع.',
    'more': 2,
  },
};

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required List<Override> overrides,
  String locale = 'ar',
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        locale: Locale(locale),
        home: const Scaffold(
          body: SingleChildScrollView(child: HomePlanCard()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(HomePlanCard)));
}

class _Family extends FamilyController {
  new(this.members);

  final int members;

  @override
  FamilyView build() => FamilyView(
    userId: 'u0',
    status: InFamily(
      Family(
        id: 'f1',
        inviteCode: 'ZAD-1A2B3C4D5E',
        members: <FamilyMember>[
          for (var i = 0; i < members; i++)
            FamilyMember(
              id: 'm$i',
              userId: 'u$i',
              role: FamilyRole.admin,
              alias: 'فرد $i',
            ),
        ],
      ),
    ),
  );
}

List<Override> _with(HomePlan? plan, {int members = 1}) => <Override>[
  homePlanProvider.overrideWith((ref) async => plan),
  familyControllerProvider.overrideWith(() => _Family(members)),
];

void main() {
  test('only a good answer with a plan is a plan', () {
    expect(HomePlan.tryParse(_answer)!.doneCount, 3);
    for (final bad in <Object?>[
      null,
      <String, dynamic>{'ok': false},
      <String, dynamic>{'ok': true, 'plan': null},
    ]) {
      expect(HomePlan.tryParse(bad), isNull);
    }
  });

  testWidgets('sections in order, done opens, asking offers the question', (
    tester,
  ) async {
    final container = await _pump(
      tester,
      overrides: _with(HomePlan.tryParse(_answer)),
    );
    final tops = <double>[
      for (final text in <String>[
        'خطة البيت',
        'خد بالك',
        'لسه فاضل',
        'مترتب',
        'خلص 3',
        'و2 كمان',
        'معاك كاش 460 جنيه بعد اللي اتدفع.',
        'غيّر أو اسأل زاد',
      ])
        tester.getTopLeft(find.text(text)).dy,
    ];
    expect(tops, orderedEquals(<double>[...tops]..sort()));

    expect(find.textContaining('اتدفع النهارده'), findsNothing);
    await tester.tap(find.text('خلص 3'));
    await tester.pump();
    expect(find.textContaining('اتدفع النهارده'), findsOneWidget);

    container.listen(chatPrefillProvider, (_, _) {});
    await tester.tap(find.text('غيّر أو اسأل زاد'));
    expect(container.read(chatPrefillProvider), 'إيه اللي فاضل؟');
    expect(container.read(shellNavigationProvider), ShellTab.chat);
  });

  testWidgets(
    'each line shows the state the server sent, and none without it',
    (tester) async {
      const states = <String, dynamic>{
        'left:0': <String, dynamic>{'state': 'done'},
        'left:1': <String, dynamic>{'state': 'waiting'},
        'left:2': <String, dynamic>{'state': 'not_yet'},
        'left:3': <String, dynamic>{'state': 'partial'},
        'left:4': <String, dynamic>{'state': 'cant', 'alt': 'نشيله من الخطة'},
      };
      Map<String, dynamic> answer(Object? withStates) => <String, dynamic>{
        'ok': true,
        'plan': <String, dynamic>{
          'attention': <String>[],
          'left': <String>['a', 'b', 'c', 'd', 'e'],
          'set': <String>[],
          'done': <String>[],
          'done_count': 0,
          'states': ?withStates,
        },
      };
      await _pump(tester, overrides: _with(HomePlan.tryParse(answer(states))));
      for (final t in <String>[
        'اتعمل',
        'مستنيين الرد',
        'لسه',
        'اتعمل جزء',
        'ماقدرش',
        'نشيله من الخطة',
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('a'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, overrides: _with(HomePlan.tryParse(answer(null))));
      expect(find.text('a'), findsOneWidget);
      expect(find.text('ماقدرش'), findsNothing);
      expect(find.text('مستنيين الرد'), findsNothing);
    },
  );

  testWidgets('no plan and nobody to share with draw nothing', (tester) async {
    await _pump(tester, overrides: _with(null));
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('no plan yet: a family sees what it is for and how to start', (
    tester,
  ) async {
    final container = await _pump(tester, overrides: _with(null, members: 2));
    expect(find.text('خطة البيت'), findsOneWidget);
    container.listen(chatPrefillProvider, (_, _) {});
    await tester.tap(find.text('وزّع شغل البيت'));
    expect(container.read(chatPrefillProvider), contains('وسارة تودّي'));
    expect(container.read(shellNavigationProvider), ShellTab.chat);
  });

  testWidgets('an English 320 px screen with 2x text keeps Arabic lines', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await _pump(
      tester,
      overrides: _with(HomePlan.tryParse(_answer)),
      locale: 'en',
    );
    expect(tester.takeException(), isNull);
    expect(find.text("The home's plan"), findsOneWidget);
    final line = tester.widget<Text>(find.textContaining('يتشتري'));
    expect(line.textDirection, TextDirection.rtl);
  });

  test('asked once, and again after the requests are read again', () async {
    var asked = 0;
    final client = SupabaseClient(
      'http://localhost',
      'anon',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        expect(request.url.path, endsWith('/functions/v1/zad-brain'));
        expect(jsonDecode(request.body), <String, dynamic>{
          'action': 'home_plan',
        });
        asked++;
        return http.Response.bytes(
          utf8.encode(jsonEncode(_answer)),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }),
    );
    final container = ProviderContainer(
      overrides: <Override>[
        supabaseClientProvider.overrideWithValue(client),
        errandInboxProvider.overrideWith((ref) async => const <Errand>[]),
      ],
    );
    addTearDown(container.dispose);
    container.listen(homePlanProvider, (_, _) {});

    expect((await container.read(homePlanProvider.future))!.more, 2);
    expect(asked, 1);
    container.invalidate(errandInboxProvider);
    await container.pump();
    await container.read(homePlanProvider.future);
    expect(asked, 2);
  });
}
