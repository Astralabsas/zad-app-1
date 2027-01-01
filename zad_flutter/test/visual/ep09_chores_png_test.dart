// A camera, not a gate: the real chore distribution sheet, for the promo episode.
@Tags(['screens-png'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/chore_planning.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_life_remote.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';

import '../support/fonts.dart';

class _Family extends FamilyController {
  @override
  FamilyView build() => const FamilyView(
    status: InFamily(
      Family(
        id: 'f1',
        inviteCode: 'ZAD-1',
        members: <FamilyMember>[
          FamilyMember(
            id: 'm1',
            userId: 'me',
            role: FamilyRole.admin,
            alias: 'أم فهد',
          ),
        ],
      ),
    ),
    userId: 'me',
  );

  @override
  Future<void> refresh() async {}
}

const List<(String, String, int)> _plan = <(String, String, int)>[
  ('غسيل الملابس', 'أم فهد', 40),
  ('شراء الحليب', 'أبو فهد', 15),
  ('إخراج الزبالة', 'أبو فهد', 10),
  ('غسيل الصحون', 'فهد', 25),
  ('ترتيب الصالة', 'فهد', 20),
  ('شنطة المدرسة', 'سارة', 10),
];

class _Server implements FamilyLifeRemote {
  @override
  Future<Map<String, dynamic>> chorePlan(String familyId) async {
    final load = <String, int>{};
    for (final (_, who, minutes) in _plan) {
      load[who] = (load[who] ?? 0) + minutes;
    }
    return <String, dynamic>{
      'ok': true,
      'assignments': <Map<String, dynamic>>[
        for (final (i, (title, who, minutes)) in _plan.indexed)
          <String, dynamic>{
            'chore_id': 'c$i',
            'member_id': who,
            'minutes': minutes,
            'title': title,
            'member_name': who,
          },
      ],
      'unassigned': <Map<String, dynamic>>[],
      'load': <Map<String, dynamic>>[
        for (final MapEntry(key: who, value: minutes) in load.entries)
          <String, dynamic>{
            'member_id': who,
            'member_name': who,
            'minutes': minutes,
            'week': 120,
          },
      ],
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString();
    if (name.contains('fetch')) {
      return Future<List<Map<String, dynamic>>>.value(<Map<String, dynamic>>[]);
    }
    if (name.contains('watch')) {
      return const Stream<List<Map<String, dynamic>>>.empty();
    }
    return Future<void>.value();
  }
}

void main() {
  setUpAll(loadZadFonts);

  testWidgets('chores', (tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    debugDisableShadows = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adsAllowedProvider.overrideWithValue(false),
          familyControllerProvider.overrideWith(_Family.new),
          familyLifeRemoteProvider.overrideWithValue(_Server()),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ZadTheme.light(),
          locale: const Locale('ar', 'SA'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: const [
            ZadL10n.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () => unawaited(showChorePlanSheet(context, ref)),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('شنطة المدرسة'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/chores.png'),
    );
    debugDisableShadows = true;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
