import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/family/presentation/family_join_requests_card.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';

import '../../../support/quiet_household.dart';

class _Family extends QuietFamily {
  new(this.view, this.decided);

  final FamilyView view;
  final List<(String, bool, String?)> decided;

  @override
  FamilyView build() => view;

  @override
  Future<bool> decideJoin(
    JoinRequest request, {
    required bool approve,
    String? kind,
  }) async {
    decided.add((request.id, approve, kind));
    return true;
  }
}

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  const family = Family(
    id: 'f1',
    inviteCode: 'ABC',
    members: <FamilyMember>[
      FamilyMember(
        id: 'm1',
        userId: 'u1',
        role: FamilyRole.admin,
        alias: 'Admin',
      ),
    ],
  );

  Future<List<(String, bool, String?)>> pump(WidgetTester tester) async {
    final decided = <(String, bool, String?)>[];
    const view = FamilyView(
      status: InFamily(family),
      userId: 'u1',
      requests: <JoinRequest>[
        JoinRequest(id: 'r1', userId: 'x1', alias: 'Sara'),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          familyControllerProvider.overrideWith(() => _Family(view, decided)),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(body: FamilyJoinRequestsCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sara'), findsOneWidget);
    return decided;
  }

  testWidgets('approve as an adult accepts the request without a kind', (
    tester,
  ) async {
    final decided = await pump(tester);
    await tester.tap(find.text(l.familyJoinReqApproveAdult));
    await tester.pumpAndSettle();
    expect(decided, <(String, bool, String?)>[('r1', true, null)]);
  });

  testWidgets('approve as a child accepts the request as a child', (
    tester,
  ) async {
    final decided = await pump(tester);
    await tester.tap(find.text(l.familyJoinReqApproveChild));
    await tester.pumpAndSettle();
    expect(decided, <(String, bool, String?)>[('r1', true, 'child')]);
  });

  testWidgets('reject declines the request', (tester) async {
    final decided = await pump(tester);
    await tester.tap(find.text(l.familyJoinReqReject));
    await tester.pumpAndSettle();
    expect(decided, <(String, bool, String?)>[('r1', false, null)]);
  });
}
