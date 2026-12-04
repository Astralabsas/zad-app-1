// E33 7.1: the card shows what the server answered — the source and date of an
// inferred trait with "right"/"wrong", nothing inferred for a child, and the
// adult's own choice to share or stop.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/data/member_traits_remote.dart';
import 'package:zad/shared/family/presentation/member_traits_card.dart';

class _Remote implements MemberTraitsRemote {
  new(this.answer);

  final Map<String, dynamic> answer;
  final List<String> calls = <String>[];

  @override
  Future<MemberTraits> fetch(String? member) async =>
      MemberTraits.fromJson(answer);

  @override
  Future<void> add(String? member, String text) async => calls.add('add:$text');

  @override
  Future<void> delete(String id) async => calls.add('delete:$id');

  @override
  Future<void> judge(String? member, String key, String verdict) async =>
      calls.add('judge:$key:$verdict');

  @override
  Future<void> consent(String status) async => calls.add('consent:$status');
}

Future<void> _pump(WidgetTester tester, _Remote remote) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [memberTraitsRemoteProvider.overrideWithValue(remote)],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: const Scaffold(
          body: SingleChildScrollView(child: MemberTraitsCard(memberId: 'm')),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  testWidgets('own page: source, date, verdicts and consent', (tester) async {
    final remote = _Remote(<String, dynamic>{
      'ok': true,
      'is_me': true,
      'inference': 'self',
      'can_share': true,
      'can_add': true,
      'traits': <dynamic>[
        <String, dynamic>{
          'key': 'place:1',
          'kind': 'interest',
          'source': 'transactions',
          'data': <String, dynamic>{'name': 'كافيه الركن'},
          'date': '2026-12-01',
          'evidence': 4,
        },
      ],
    });
    await _pump(tester, remote);

    expect(find.textContaining('كافيه الركن'), findsOneWidget);
    expect(find.textContaining('من المصاريف · '), findsOneWidget);
    await tester.tap(find.text('غلط'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('خلّي مسؤول العيلة يشوفها'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('وقّف الاستنتاج'));
    await tester.pumpAndSettle();

    expect(remote.calls, <String>[
      'judge:place:1:wrong',
      'consent:approved',
      'consent:stopped',
    ]);
  });

  testWidgets('a child: only what was typed, no consent buttons', (
    tester,
  ) async {
    await _pump(
      tester,
      _Remote(<String, dynamic>{
        'ok': true,
        'is_me': false,
        'inference': 'minor',
        'can_add': true,
        'facts': <dynamic>[
          <String, dynamic>{
            'id': 'f1',
            'text': 'بيحب الرسم',
            'source': 'you',
            'date': '2026-12-01',
            'can_delete': true,
          },
        ],
      }),
    );

    expect(find.text('بيحب الرسم'), findsOneWidget);
    expect(find.textContaining('مفيش أي استنتاج للأطفال'), findsOneWidget);
    expect(find.text('وقّف الاستنتاج'), findsNothing);
    expect(find.text('خلّي مسؤول العيلة يشوفها'), findsNothing);
  });
}
