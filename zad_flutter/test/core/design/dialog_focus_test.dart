// A dialog with a field keeps it when the keyboard opens: same state, same
// focus. A picture that left `AlertDialog.icon` null in the compact mode
// shifted a scrollable dialog's children and rebuilt the field without focus.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_hero_dialog.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_dialogs.dart';
import 'package:zad/features/modes/presentation/modes_cards.dart';
import 'package:zad/features/profile/data/consumption_pattern_remote.dart';
import 'package:zad/features/profile/domain/consumption_pattern.dart';
import 'package:zad/features/profile/presentation/consumption_pattern_screen.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

class _Modes extends ModesController {
  @override
  ModesView build() => const ModesView();

  @override
  Future<void> refresh() async {}
}

class _Transactions extends TransactionsController {
  @override
  TransactionsView build() => const TransactionsView();
}

const FamilyMember _me = FamilyMember(
  id: 'm1',
  userId: 'me',
  role: FamilyRole.admin,
  alias: 'بابا',
);

final ConsumptionPattern _pattern = consumptionPatternFromJson(
  <String, dynamic>{
    'item_cycles': <Object?>[
      <String, dynamic>{'item': 'زيت', 'cycle_days': 14, 'due_in_days': 9},
    ],
  },
)!;

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUpAll(tz_data.initializeTimeZones);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_dialog_focus');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(WidgetTester tester, Widget home) async {
    await loadZadFonts();
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...quietOrbOverrides,
          supabaseClientProvider.overrideWithValue(quietSupabase),
          localStoreProvider.overrideWithValue(store),
          nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 30, 12)),
          accountCountryProvider.overrideWithValue('EG'),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          budgetControllerProvider.overrideWith(_Budget.new),
          modesControllerProvider.overrideWith(_Modes.new),
          transactionsControllerProvider.overrideWith(_Transactions.new),
          consumptionPatternProvider.overrideWith((ref) async => _pattern),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The keyboard comes and goes over the open dialog's [index]th field.
  Future<void> keepsField(WidgetTester tester, {int index = 0}) async {
    expect(find.byType(AlertDialog), findsOneWidget);
    final hero = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(ZadHeroArt),
    );
    expect(hero, findsOneWidget);
    final field = find.byType(TextField).at(index);
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.tap(field);
    await tester.pumpAndSettle();
    EditableTextState state() =>
        tester.state<EditableTextState>(find.byType(EditableText).at(index));
    final before = state();
    expect(before.widget.focusNode.hasFocus, isTrue);
    for (final inset in <double>[300, 0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pumpAndSettle();
      expect(state(), same(before));
      expect(before.widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(hero, inset > 0 ? findsNothing : findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  }

  final familyDialogs =
      <String, Future<void> Function(BuildContext, WidgetRef)>{
        'quick task': (c, ref) =>
            showQuickTaskDialog(c, ref, const <FamilyMember>[_me], _me),
        'quick grocery': showQuickGroceryDialog,
        'purchase request': showPurchaseRequestDialog,
        'spend limit': (c, ref) => showSpendLimitDialog(c, ref, _me),
        'join family': showJoinFamilyDialog,
        'poll': showPollDialog,
      };

  for (final MapEntry(key: name, value: open) in familyDialogs.entries) {
    testWidgets('family: $name', (tester) async {
      await pump(
        tester,
        Scaffold(
          body: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => unawaited(open(context, ref)),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await keepsField(tester);
    });
  }

  testWidgets('the purchase cycle dialog', (tester) async {
    await tester.runAsync(
      () => store.inventory.put(
        'i1',
        '{"id":"i1","item_name":"زيت","quantity":1}',
      ),
    );
    await pump(tester, const ConsumptionPatternScreen());
    final row = find.text('زيت');
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    await keepsField(tester);
  });

  for (final button in <String>['فعّل وضع الطوارئ', 'ابدأ التحدي']) {
    testWidgets('modes: $button', (tester) async {
      await pump(
        tester,
        const Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: <Widget>[
                BrokeModeSlot(offerEntry: true),
                SavingsChallengeSlot(offerEntry: true),
              ],
            ),
          ),
        ),
      );
      final open = find.widgetWithText(OutlinedButton, button);
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
      await keepsField(tester);
    });
  }

  testWidgets('folded, the head leaves no empty room', (tester) async {
    // The title sits where it does in a dialog with no picture at all.
    Future<double> gap(Widget dialog) async {
      // No Scaffold: it would hide the keyboard's inset from the dialog.
      await pump(tester, dialog);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      return tester.getTopLeft(find.text('عنوان')).dy -
          tester
              .getTopLeft(
                find
                    .descendant(
                      of: find.byType(Dialog),
                      matching: find.byType(Material),
                    )
                    .first,
              )
              .dy;
    }

    const title = Text('عنوان');
    final plain = await gap(
      const AlertDialog(title: title, content: TextField(), scrollable: true),
    );
    final folded = await gap(
      const ZadHeroDialog(
        art: SizedBox.square(dimension: 64),
        title: title,
        content: TextField(),
        scrollable: true,
      ),
    );
    expect(folded, plain);
    expect(find.byType(ZadHeroArt), findsNothing);
  });
}
