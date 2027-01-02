// The learned page shows finished day plans with their result words,
// and hides the section when there are none.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/data/learned_log_remote.dart';
import 'package:zad/features/brain/domain/learned_log.dart';
import 'package:zad/features/brain/presentation/what_i_learned_screen.dart';

class _Learned implements LearnedLogRemote {
  new(this.plans);

  final List<LearnedPlan> plans;

  @override
  Future<LearnedLog> load() async => (
    pending: <LearnedPending>[],
    log: <LearnedEntry>[],
    plans: plans,
  );

  @override
  Future<void> answer(String pendingId, {required bool right}) async {}
}

Future<void> _pump(WidgetTester t, Override override) async {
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
        home: const WhatILearnedScreen(),
      ),
    ),
  );
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('shows the three result kinds with their words', (t) async {
    await _pump(
      t,
      learnedLogRemoteProvider.overrideWithValue(
        _Learned(<LearnedPlan>[
          (label: 'خطة أ', result: 'done_all', resultValue: 100, at: null),
          (label: 'خطة ب', result: 'done_part', resultValue: 60, at: null),
          (label: 'خطة ج', result: 'changed', resultValue: 0, at: null),
        ]),
      ),
    );
    expect(find.text('الخطط اللي خلصت'), findsOneWidget);
    expect(find.text('خطة أ — اتعملت كلها'), findsOneWidget);
    expect(find.text('خطة ب — اتعمل منها 60٪'), findsOneWidget);
    expect(find.text('خطة ج — اتغيرت'), findsOneWidget);
  });

  testWidgets('hides the section when there are no plans', (t) async {
    await _pump(
      t,
      learnedLogRemoteProvider.overrideWithValue(
        _Learned(const <LearnedPlan>[]),
      ),
    );
    expect(find.text('الخطط اللي خلصت'), findsNothing);
  });
}
