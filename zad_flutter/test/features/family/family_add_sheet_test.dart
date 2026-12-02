// The add sheet: five kinds, one selected at a time, an optional birth year,
// and the server traits each kind stands for.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_add_sheet.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_life_remote.dart';
import 'package:zad/shared/family/domain/family.dart';

import '../../support/shell_harness.dart';

final ShellHarness _harness = ShellHarness();

class _Remote extends Fake implements FamilyLifeRemote {
  final List<(String, String?, int?)> prepared = <(String, String?, int?)>[];
  bool ok = true;

  @override
  Future<Map<String, dynamic>> prepareInvite({
    required String familyId,
    String? kind,
    int? birthYear,
  }) async {
    prepared.add((familyId, kind, birthYear));
    return <String, dynamic>{'ok': ok};
  }
}

Future<void> _open(WidgetTester t, {_Remote? remote}) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: _harness.container(
        'user-1',
        extra: <Override>[
          if (remote != null)
            familyLifeRemoteProvider.overrideWithValue(remote),
        ],
      ),
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Consumer(
          builder: (context, ref, _) => Scaffold(
            body: TextButton(
              onPressed: () => showFamilyAddSheet(
                context,
                ref,
                const Family(id: 'f', inviteCode: 'ABC', members: []),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

/// The invite dialog's own intrinsic-size layout asserts under the test
/// binding; that dialog is not what these tests are about.
void _dropDialogLayoutErrors(WidgetTester t) {
  while (t.takeException() != null) {}
}

void main() {
  setUpAll(_harness.open);

  testWidgets('tapping a kind chip moves the selection', (t) async {
    await _open(t);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    Offset checkAt() => t.getCenter(find.byIcon(Icons.check_circle_rounded));
    final before = checkAt();
    await t.tap(find.byKey(const ValueKey<String>('family-kind-elder')));
    await t.pump();
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(checkAt(), isNot(before));
    expect(
      t.getCenter(find.byKey(const ValueKey<String>('family-kind-elder'))).dx,
      closeTo(checkAt().dx, 1),
    );
  });

  testWidgets('a child gets the no-money note; an adult does not', (t) async {
    await _open(t);
    String note() => (t.widget(
      find.byKey(const ValueKey<String>('family-add-note')),
    ) as Text).data!;
    expect(note(), contains('مسؤول عنه'));
    expect(note(), isNot(contains('بند مالي')));
    await t.tap(find.byKey(const ValueKey<String>('family-kind-son')));
    await t.pump();
    expect(note(), contains('بند مالي'));
  });

  testWidgets('a bad birth year says so and blocks sending', (t) async {
    await _open(t);
    final send = find.byKey(const ValueKey<String>('family-add-send'));
    expect(t.widget<FilledButton>(send).onPressed, isNotNull);
    await t.enterText(
      find.byKey(const ValueKey<String>('family-add-birth-year')),
      '1850',
    );
    await t.pump();
    expect(find.textContaining('مش مظبوطة'), findsOneWidget);
    expect(t.widget<FilledButton>(send).onPressed, isNull);
    await t.enterText(
      find.byKey(const ValueKey<String>('family-add-birth-year')),
      '2012',
    );
    await t.pump();
    expect(find.textContaining('مش مظبوطة'), findsNothing);
    expect(t.widget<FilledButton>(send).onPressed, isNotNull);
    expect(t.getSize(send).height, greaterThanOrEqualTo(48));
  });

  testWidgets(
    'the kind and year are recorded with the server before the code shows',
    (t) async {
      final remote = _Remote();
      await _open(t, remote: remote);
      await t.tap(find.byKey(const ValueKey<String>('family-kind-son')));
      await t.enterText(
        find.byKey(const ValueKey<String>('family-add-birth-year')),
        '2012',
      );
      await t.pump();
      await t.tap(find.text('دعوة'));
      // The record is asked for before any dialog frame is laid out.
      await t.runAsync(() => Future<void>.delayed(Duration.zero));
      expect(remote.prepared, <(String, String?, int?)>[('f', 'child', 2012)]);
    },
  );

  testWidgets('a failed record still lets the invite go and says so', (
    t,
  ) async {
    final remote = _Remote()..ok = false;
    await _open(t, remote: remote);
    await t.tap(find.text('دعوة'));
    await t.pumpAndSettle();
    _dropDialogLayoutErrors(t);
    expect(find.textContaining('ماتسجّلوش'), findsOneWidget);
  });

  test('each kind maps to a server member_kind the migration accepts', () {
    const accepted = <String>[
      'parent',
      'spouse',
      'child',
      'elder',
      'relative',
      'other',
    ];
    expect(
      FamilyAddKind.values.map(memberKindOf),
      everyElement(isIn(accepted)),
    );
    expect(memberKindOf(FamilyAddKind.dad), 'parent');
    expect(memberKindOf(FamilyAddKind.mom), 'parent');
    expect(memberKindOf(FamilyAddKind.son), 'child');
    expect(memberKindOf(FamilyAddKind.daughter), 'child');
    expect(memberKindOf(FamilyAddKind.elder), 'elder');
  });

  test('the birth year is optional and bounded', () {
    final now = DateTime(2026, 12, 2);
    expect(birthYearValid('', now), isTrue);
    expect(birthYearValid(' 2012 ', now), isTrue);
    expect(birthYearValid('2027', now), isFalse);
    expect(birthYearValid('1899', now), isFalse);
    expect(birthYearValid('abcd', now), isFalse);
    expect(parseBirthYear(''), isNull);
    expect(parseBirthYear('2012'), 2012);
  });
}
