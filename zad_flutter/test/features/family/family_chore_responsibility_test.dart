// E27c: the chat card of a handed-over chore and the member sheet's assign,
// «اقتراح زاد» and traits. Every decision is the server's; the widgets only
// ask and show, so the fake controller records what they ask.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_chore_card.dart';
import 'package:zad/features/family/presentation/member_responsibility.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';

class _Family extends FamilyController {
  new(this.family);
  final Family family;
  @override
  FamilyView build() => FamilyView(status: InFamily(family), userId: 'ua');
  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  new(this.chores, this.calls);
  final List<Chore> chores;
  final List<String> calls;

  @override
  FamilyLifeView build() => FamilyLifeView(isLoading: false, chores: chores);

  @override
  Future<void> refresh() async {}

  @override
  Future<bool> respondToChore(
    Chore chore, {
    required bool accept,
    String? reason,
  }) async {
    calls.add('respond:$accept:${reason ?? ''}');
    return true;
  }

  @override
  Future<bool> undoChoreAssign(Chore chore) async {
    calls.add('undo:${chore.id}');
    return true;
  }

  @override
  Future<List<ChoreSuggestion>?> suggestForChore(
    String title, {
    int? minutes,
  }) async {
    calls.add('suggest:$title');
    return const <ChoreSuggestion>[
      ChoreSuggestion(
        memberId: 'b',
        alias: 'سارة',
        reason: 'مفيش عليها حاجة دلوقتي',
      ),
    ];
  }

  @override
  Future<bool> setMemberTraits(
    FamilyMember member, {
    String? kind,
    int? birthYear,
    bool clearKind = false,
    bool clearBirthYear = false,
  }) async {
    calls.add(
      'traits:${kind ?? ''}:${birthYear ?? ''}:$clearKind:$clearBirthYear',
    );
    return true;
  }

  @override
  Future<bool> assignChore({
    required FamilyMember assignee,
    required String title,
    String? due,
    int? minutes,
  }) async {
    calls.add('assign:${assignee.id}:$title');
    return true;
  }
}

const FamilyMember _dad = FamilyMember(
  id: 'a',
  userId: 'ua',
  role: FamilyRole.admin,
  alias: 'بابا',
);
const FamilyMember _sara = FamilyMember(
  id: 'b',
  userId: 'ub',
  role: FamilyRole.member,
  alias: 'سارة',
  invitedBy: 'ua',
);

Chore _chore(ChoreResponse r, {String? reason}) => Chore(
  id: 'c1',
  assignedTo: 'b',
  assignedBy: 'a',
  title: 'كنس الصالة',
  minutes: 20,
  response: r,
  responseReason: reason,
);

Future<List<String>> _pump(
  WidgetTester tester, {
  required Widget Function(Family family) body,
  required List<Chore> chores,
}) async {
  final calls = <String>[];
  const family = Family(
    id: 'f',
    inviteCode: 'ZAD-1A2B3C4D5E',
    members: <FamilyMember>[_dad, _sara],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        familyControllerProvider.overrideWith(() => _Family(family)),
        familyLifeControllerProvider.overrideWith(() => _Life(chores, calls)),
      ],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Scaffold(body: SingleChildScrollView(child: body(family))),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

FamilyMessage get _message => const FamilyMessage(
  id: 'm',
  senderId: 'a',
  message: 'بابا كلّف سارة بمهمة',
  type: FamilyMessageType.choreAssign,
  metadata: '{"chore_id":"c1"}',
);

void main() {
  testWidgets('«غير محدد» and an empty year clear the stored values', (
    t,
  ) async {
    final life = await _pump(
      t,
      chores: const <Chore>[],
      body: (f) => const MemberResponsibilitySection(
        member: FamilyMember(
          id: 'b',
          userId: 'ub',
          role: FamilyRole.member,
          alias: 'سارة',
          invitedBy: 'ua',
          memberKind: 'child',
          birthYear: 2014,
        ),
        viewerIsAdmin: true,
        viewerIsAdult: true,
        viewerUserId: 'ua',
      ),
    );
    await t.tap(find.textContaining('بيانات الفرد'));
    await t.pumpAndSettle();
    await t.tap(find.text('ابن أو بنت').last);
    await t.pumpAndSettle();
    await t.tap(find.text('غير محدد').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '');
    await t.tap(find.text('حفظ'));
    await t.pumpAndSettle();
    expect(life, <String>['traits:::true:true']);
  });
  testWidgets('the assignee sees accept and decline, 44dp tall', (t) async {
    final life = await _pump(
      t,
      chores: <Chore>[_chore(ChoreResponse.pending)],
      body: (f) =>
          ChoreAssignCard(message: _message, me: _sara, members: f.members),
    );
    expect(find.text('كنس الصالة'), findsOneWidget);
    expect(find.text('مستني الرد'), findsOneWidget);
    expect(
      t.getSize(find.widgetWithText(FilledButton, 'أقبل')).height,
      greaterThanOrEqualTo(44),
    );
    await t.tap(find.text('أقبل'));
    await t.pumpAndSettle();
    expect(life, <String>['respond:true:']);
  });

  testWidgets('declining asks for an optional reason', (t) async {
    final life = await _pump(
      t,
      chores: <Chore>[_chore(ChoreResponse.pending)],
      body: (f) =>
          ChoreAssignCard(message: _message, me: _sara, members: f.members),
    );
    await t.tap(find.text('أرفض'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'عندي امتحان');
    await t.tap(find.text('ارفض المهمة'));
    await t.pumpAndSettle();
    expect(life, <String>['respond:false:عندي امتحان']);
  });

  testWidgets('the assigner sees the status and may take it back', (t) async {
    final life = await _pump(
      t,
      chores: <Chore>[_chore(ChoreResponse.pending)],
      body: (f) =>
          ChoreAssignCard(message: _message, me: _dad, members: f.members),
    );
    expect(find.text('أقبل'), findsNothing);
    await t.tap(find.text('ارجع في التكليف'));
    await t.pumpAndSettle();
    expect(life, <String>['undo:c1']);
  });

  testWidgets('a declined chore shows its reason; no buttons', (t) async {
    await _pump(
      t,
      chores: <Chore>[_chore(ChoreResponse.rejected, reason: 'عندي امتحان')],
      body: (f) =>
          ChoreAssignCard(message: _message, me: _dad, members: f.members),
    );
    expect(find.text('اترفضت'), findsOneWidget);
    expect(find.text('السبب: عندي امتحان'), findsOneWidget);
    expect(find.text('ارجع في التكليف'), findsNothing);
  });

  testWidgets('a chore that is gone reads as cancelled', (t) async {
    await _pump(
      t,
      chores: const <Chore>[],
      body: (f) =>
          ChoreAssignCard(message: _message, me: _dad, members: f.members),
    );
    expect(find.text('المهمة دي اتلغت.'), findsOneWidget);
  });

  testWidgets('an admin assigns with the server suggestion shown', (t) async {
    final life = await _pump(
      t,
      chores: const <Chore>[],
      body: (f) => const MemberResponsibilitySection(
        member: _sara,
        viewerIsAdmin: true,
        viewerIsAdult: true,
        viewerUserId: 'ua',
      ),
    );
    await t.tap(find.text('كلّف سارة بمهمة'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'كنس الصالة');
    await t.pump();
    await t.tap(find.text('اقتراح زاد'));
    await t.pumpAndSettle();
    expect(find.text('مفيش عليها حاجة دلوقتي'), findsOneWidget);
    await t.ensureVisible(find.text('كلّفه'));
    await t.pumpAndSettle();
    await t.tap(find.text('كلّفه'));
    await t.pumpAndSettle();
    expect(life, <String>['suggest:كنس الصالة', 'assign:b:كنس الصالة']);
  });

  testWidgets('a child, or an adult who is not responsible, sees nothing', (
    t,
  ) async {
    await _pump(
      t,
      chores: const <Chore>[],
      body: (f) => const MemberResponsibilitySection(
        member: _sara,
        viewerIsAdmin: false,
        viewerIsAdult: false,
        viewerUserId: 'ua',
      ),
    );
    expect(find.text('كلّف سارة بمهمة'), findsNothing);
    await _pump(
      t,
      chores: const <Chore>[],
      body: (f) => const MemberResponsibilitySection(
        member: _sara,
        viewerIsAdmin: false,
        viewerIsAdult: true,
        viewerUserId: 'someone-else',
      ),
    );
    expect(find.text('كلّف سارة بمهمة'), findsNothing);
  });
}
