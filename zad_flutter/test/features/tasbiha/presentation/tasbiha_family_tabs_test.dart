import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/tasbiha/presentation/tasbiha_family_tabs.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/tasbiha/application/tasbiha_controller.dart';

import '../../../support/fonts.dart';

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
            userId: 'mom',
            role: FamilyRole.admin,
            alias: 'ماما',
          ),
        ],
      ),
    ),
    userId: 'mom',
  );
}

class _Tasbiha extends TasbihaController {
  @override
  TasbihaView build() => const TasbihaView();
}

void main() {
  late ZadL10n l;
  setUpAll(() async {
    await loadZadFonts();
    l = await ZadL10n.delegate.load(const Locale('ar'));
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    ProviderScope(
      overrides: [
        familyControllerProvider.overrideWith(_Family.new),
        tasbihaControllerProvider.overrideWith(_Tasbiha.new),
      ],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: const Scaffold(
          body: SingleChildScrollView(child: TasbihaChallengesTab()),
        ),
      ),
    ),
  );

  testWidgets('the admin add button opens the new-challenge dialog', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byTooltip(l.tasNewChallenge));
    await tester.pumpAndSettle();
    expect(find.text(l.tasCancel), findsOneWidget);
  });

  testWidgets('cancel closes the new-challenge dialog', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip(l.tasNewChallenge));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.tasCancel));
    await tester.pumpAndSettle();
    expect(find.text(l.tasCancel), findsNothing);
    expect(find.byTooltip(l.tasNewChallenge), findsOneWidget);
  });
}
