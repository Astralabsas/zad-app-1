// The two pages with a way to act: a waiting lesson is confirmed or refused,
// and a deleted row comes back.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/data/learned_log_remote.dart';
import 'package:zad/features/brain/data/trash_remote.dart';
import 'package:zad/features/brain/domain/learned_log.dart';
import 'package:zad/features/brain/presentation/trash_screen.dart';
import 'package:zad/features/brain/presentation/what_i_learned_screen.dart';

class _Learned implements LearnedLogRemote {
  final List<(String, bool)> answers = <(String, bool)>[];
  bool fails = false;

  @override
  Future<LearnedLog> load() async => (
    pending: <LearnedPending>[
      if (answers.isEmpty) (id: 'p1', summary: 'خصم 50 — قهوة'),
    ],
    log: <LearnedEntry>[],
    plans: <LearnedPlan>[],
  );

  @override
  Future<void> answer(String pendingId, {required bool right}) async {
    if (fails) throw StateError('refused');
    answers.add((pendingId, right));
  }
}

class _Trash implements TrashRemote {
  final List<int> restored = <int>[];
  bool fails = false;

  @override
  Future<List<TrashItem>> load() async => <TrashItem>[
    if (restored.isEmpty)
      (id: 7, table: 'zad_subscriptions', name: 'نتفليكس', at: null),
  ];

  @override
  Future<void> restore(int id) async {
    if (fails) throw StateError('refused');
    restored.add(id);
  }
}

Future<void> _pump(WidgetTester t, Widget home, Override override) async {
  t.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await t.pumpWidget(
    ProviderScope(
      overrides: <Override>[override],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: home,
      ),
    ),
  );
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  for (final (label, right) in <(String, bool)>[
    ('صح، سجّلها', true),
    ('لأ، غلط', false),
  ]) {
    testWidgets('«$label» answers the waiting one', (t) async {
      final remote = _Learned();
      await _pump(
        t,
        const WhatILearnedScreen(),
        learnedLogRemoteProvider.overrideWithValue(remote),
      );
      await t.ensureVisible(find.text(label));
      await t.tap(find.text(label));
      await _settle(t);
      expect(remote.answers, <(String, bool)>[('p1', right)]);
      expect(find.text('خصم 50 — قهوة'), findsNothing);
    });
  }

  testWidgets('a refused answer says so and stays', (t) async {
    await _pump(
      t,
      const WhatILearnedScreen(),
      learnedLogRemoteProvider.overrideWithValue(_Learned()..fails = true),
    );
    await t.ensureVisible(find.text('صح، سجّلها'));
    await t.tap(find.text('صح، سجّلها'));
    await _settle(t);
    expect(find.textContaining('ماتسجّلش'), findsOneWidget);
    expect(find.text('خصم 50 — قهوة'), findsOneWidget);
  });

  for (final fails in <bool>[false, true]) {
    testWidgets('restore a deleted row, refused: $fails', (t) async {
      final remote = _Trash()..fails = fails;
      await _pump(
        t,
        const TrashScreen(),
        trashRemoteProvider.overrideWithValue(remote),
      );
      expect(find.text('اشتراك'), findsOneWidget);
      await t.tap(find.text('رجّعها'));
      await _settle(t);
      expect(find.text('نتفليكس'), fails ? findsOneWidget : findsNothing);
      expect(
        find.text(fails ? 'مارجعتش. جرّب تاني.' : 'رجعت مكانها.'),
        findsOneWidget,
      );
    });
  }

  test('the name comes from the saved row', () {
    final i = trashItemFromRow(<String, dynamic>{
      'id': 1,
      'table_name': 'zad_inventory',
      'row_data': <String, dynamic>{'item_name': ' لبن '},
      'deleted_at': '2026-12-20T10:00:00Z',
    });
    expect(i.name, 'لبن');
    expect(i.at, isNotNull);
  });
}
