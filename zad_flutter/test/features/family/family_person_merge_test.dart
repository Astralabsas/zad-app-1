// 2.2: the admin sees "same person?" suggestions and answers them; a member
// sees nothing.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_person_merge_card.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/data/person_merge_remote.dart';
import 'package:zad/shared/family/domain/family.dart';

FamilyView _view(FamilyRole role) => FamilyView(
  status: InFamily(
    Family(
      id: 'f1',
      inviteCode: 'ZAD-AAAA',
      members: <FamilyMember>[
        FamilyMember(id: 'm1', userId: 'u1', role: role, alias: 'أنا'),
      ],
    ),
  ),
  userId: 'u1',
);

class _Family extends FamilyController {
  new(this.role);
  final FamilyRole role;

  @override
  FamilyView build() => _view(role);
}

class _Remote implements PersonMergeRemote {
  final List<PersonMergeSuggestion> items = <PersonMergeSuggestion>[
    const PersonMergeSuggestion(id: 's1', nameA: 'تيتا', nameB: 'جدتي'),
  ];
  final List<String> calls = <String>[];

  @override
  Future<List<PersonMergeSuggestion>> open() async => List.of(items);

  @override
  Future<void> resolve(String id, {required bool accept}) async {
    calls.add('$id $accept');
    items.removeWhere((s) => s.id == id);
  }
}

void main() {
  Future<_Remote> pump(WidgetTester tester, FamilyRole role) async {
    final remote = _Remote();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          familyControllerProvider.overrideWith(() => _Family(role)),
          personMergeRemoteProvider.overrideWithValue(remote),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('en'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(body: FamilyPersonMergeCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return remote;
  }

  testWidgets('admin merges and the row goes away', (tester) async {
    final remote = await pump(tester, FamilyRole.admin);
    expect(find.text('Same person? “تيتا” and “جدتي”'), findsOneWidget);
    await tester.tap(find.text('Merge'));
    await tester.pumpAndSettle();
    expect(remote.calls, <String>['s1 true']);
    expect(find.text('Merge'), findsNothing);
  });

  testWidgets('admin keeps them apart', (tester) async {
    final remote = await pump(tester, FamilyRole.admin);
    await tester.tap(find.text('Not the same'));
    await tester.pumpAndSettle();
    expect(remote.calls, <String>['s1 false']);
  });

  testWidgets('a member sees nothing', (tester) async {
    await pump(tester, FamilyRole.member);
    expect(find.text('Merge'), findsNothing);
  });
}
