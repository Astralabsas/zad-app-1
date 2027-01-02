import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/tasbiha/presentation/tasbiha_my_garden.dart';
import 'package:zad/shared/tasbiha/domain/tasbiha.dart';

GardenTree _tree(String id, int score) =>
    GardenTree(id: id, familyId: 'f1', userId: 'u1', score: score);

void main() {
  Future<void> pumpBody(WidgetTester tester, Widget body) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: body)),
      ),
    );
  }

  testWidgets('each dhikr chip picks that dhikr', (tester) async {
    final picked = <String>[];
    await pumpBody(
      tester,
      SizedBox(
        width: 400,
        child: TasbihaDhikrChips(current: null, onPick: picked.add),
      ),
    );
    await tester.tap(find.text(kQuickDhikrs[0]));
    await tester.pump();
    await tester.tap(find.text(kQuickDhikrs[1]));
    await tester.pump();
    expect(picked, [kQuickDhikrs[0], kQuickDhikrs[1]]);
  });

  testWidgets('the pencil on the selected tree asks to rename it', (
    tester,
  ) async {
    var renames = 0;
    await pumpBody(
      tester,
      TasbihaTreeCard(
        tree: _tree('t1', 12),
        sessionTaps: 0,
        onRename: () => renames++,
      ),
    );
    await tester.tap(find.byIcon(ZadIcons.edit));
    await tester.pump();
    expect(renames, 1);
  });

  testWidgets('the new-tree button and each tree chip report their action', (
    tester,
  ) async {
    var created = 0;
    final selected = <GardenTree>[];
    final trees = <GardenTree>[_tree('t1', 41), _tree('t2', 7)];
    await pumpBody(
      tester,
      TasbihaMyTrees(
        trees: trees,
        selectedId: 't1',
        onSelect: selected.add,
        onNew: () => created++,
      ),
    );
    await tester.tap(find.byIcon(ZadIcons.add));
    await tester.pump();
    expect(created, 1);

    await tester.tap(find.text('7'));
    await tester.pump();
    expect(selected.map((t) => t.id), ['t2']);
  });
}
