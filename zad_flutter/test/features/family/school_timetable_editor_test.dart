// A week that could not be read says so. It used to say the lesson was not
// saved, on a card the parent had only just opened.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/school_timetable_editor.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_life_remote.dart';

class _Remote extends Fake implements FamilyLifeRemote {
  Future<Map<String, dynamic>> Function() answer = () async =>
      throw StateError('offline');

  @override
  Future<Map<String, dynamic>> fetchKidHome({String? memberId}) => answer();
}

Future<void> _pump(WidgetTester tester, _Remote remote) => tester.pumpWidget(
  ProviderScope(
    overrides: [familyLifeRemoteProvider.overrideWithValue(remote)],
    child: const MaterialApp(
      locale: Locale('ar'),
      supportedLocales: ZadL10n.supportedLocales,
      localizationsDelegates: ZadL10n.localizationsDelegates,
      home: Scaffold(body: SchoolTimetableEditor(memberId: 'm2')),
    ),
  ),
);

void main() {
  testWidgets('a failed read says it could not load, and retries', (
    tester,
  ) async {
    final remote = _Remote();
    await _pump(tester, remote);
    await tester.pumpAndSettle();
    final l = ZadL10n.of(tester.element(find.byType(SchoolTimetableEditor)));

    expect(find.text(l.schoolLoadFailed), findsOneWidget);
    expect(find.text(l.schoolSlotFailed), findsNothing);

    remote.answer = () async => <String, dynamic>{
      'timetable_week': <dynamic>[],
    };
    await tester.tap(find.text(l.commonRetry));
    await tester.pumpAndSettle();
    expect(find.text(l.schoolTimetableEmpty), findsOneWidget);
  });

  testWidgets('a read with no answer gives up', (tester) async {
    final remote = _Remote()
      ..answer = () => Completer<Map<String, dynamic>>().future;
    await _pump(tester, remote);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    await tester.pump(kScreenReadTimeout + const Duration(seconds: 1));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byType(TextButton), findsOneWidget);
  });
}
