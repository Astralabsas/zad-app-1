// ZadWorldScaffold's optional pinned bottomBar and showLinks, and that the
// defaults leave today's layout alone.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import '../../support/quiet_household.dart';

class _Quiet extends CustomPainter {
  new(this.loop) : super(repaint: loop);
  final Animation<double> loop;
  @override
  void paint(Canvas canvas, Size size) {}
  @override
  bool shouldRepaint(_Quiet old) => false;
}

Widget _app(Widget home, {List<Override> overrides = const []}) =>
    ProviderScope(
      overrides: [...quietOrbOverrides, ...overrides],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: home,
      ),
    );

Widget _world({Widget? bottomBar, bool? showLinks, int rows = 1}) => Material(
  child: ZadWorldScaffold(
    world: ZadWorld.inv,
    title: 'TITLE',
    showBack: false,
    scene: _Quiet.new,
    slivers: <Widget>[
      SliverList.builder(
        itemCount: rows,
        itemBuilder: (_, i) => SizedBox(height: 120, child: Text('ROW$i')),
      ),
    ],
    bottomBar: bottomBar,
    showLinks: showLinks ?? true,
  ),
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
  });
  setUp(() {
    ZadScreens.worldScreen = (w) => w == ZadWorld.chef ? (_) async {} : null;
  });
  tearDown(() => ZadScreens.worldScreen = (_) => null);

  void phone(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(800, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.resetViewInsets);
  }

  testWidgets('defaults: no bar, links shown', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(_world()));
    await tester.pump();
    expect(find.text('شيف زاد'), findsOneWidget);
    expect(find.byKey(const Key('bar')), findsNothing);
  });

  testWidgets('showLinks:false hides the links', (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(_world(showLinks: false)));
    await tester.pump();
    expect(find.text('شيف زاد'), findsNothing);
    expect(find.text('ROW0'), findsOneWidget);
  });

  testWidgets('bottomBar stays visible while the content scrolls', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(
      _app(
        _world(
          rows: 40,
          bottomBar: const SizedBox(key: Key('bar'), height: 60),
        ),
      ),
    );
    await tester.pump();
    final before = tester.getRect(find.byKey(const Key('bar')));
    expect(before.bottom, 1600);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await tester.pump();
    expect(find.text('ROW0'), findsNothing, reason: 'content scrolled');
    expect(tester.getRect(find.byKey(const Key('bar'))), before);
  });

  testWidgets('bottomBar rises above the keyboard', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      _app(_world(bottomBar: const TextField(key: Key('bar')))),
    );
    await tester.pump();
    final resting = tester.getRect(find.byKey(const Key('bar'))).bottom;
    expect(resting, 1600);
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    await tester.pump();
    expect(tester.getRect(find.byKey(const Key('bar'))).bottom, 1000);
  });
}
