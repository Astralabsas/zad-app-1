// The member's action chips: a tap runs the action the server named for that
// member (here «أضف مصروف» opens the quick expense sheet once).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/generated/zad_views.g.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_roster_widgets.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/world_view.dart';

void main() {
  testWidgets('an action chip runs the sheet the server named', (tester) async {
    final original = ZadScreens.showQuickExpenseSheet;
    addTearDown(() => ZadScreens.showQuickExpenseSheet = original);
    var opened = 0;
    ZadScreens.showQuickExpenseSheet = (context) async => opened++;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memberViewProvider.overrideWith(
            (ref, id) async => const WorldView(
              actions: <ViewAction>[
                ViewAction(id: ZadViewAction.addExpense, label: 'أضف مصروف'),
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: MemberViewSections(memberId: 'm1'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(opened, 0);

    await tester.tap(find.widgetWithText(ActionChip, 'أضف مصروف'));
    await tester.pump();
    expect(opened, 1);
  });
}
