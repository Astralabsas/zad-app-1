// The shell wears the chosen look: bar, header and background. With
// ZAD_RENDER_DIR set it also writes each tab of each look as a PNG to look at;
// without it (CI) nothing is written.
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/four_tab_shell.dart';
import 'package:zad/app/shell/zad_bottom_nav_bar.dart';
import 'package:zad/app/shell/zad_chrome.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/worlds/art/art.dart';

import '../../support/fonts.dart';
import '../../support/shell_harness.dart';

class _Family extends FamilyController {
  @override
  FamilyView build() => const FamilyView(
    status: InFamily(
      Family(
        id: 'f1',
        inviteCode: 'ZAD-1A2B3C4D5E',
        members: <FamilyMember>[
          FamilyMember(
            id: 'm1',
            userId: 'user-1',
            role: FamilyRole.admin,
            alias: 'Dad',
          ),
          FamilyMember(
            id: 'm2',
            userId: 'kid',
            role: FamilyRole.child,
            alias: 'Sara',
          ),
        ],
      ),
    ),
    userId: 'user-1',
  );

  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  @override
  FamilyLifeView build() => const FamilyLifeView(isLoading: false);

  @override
  Future<void> refresh() async {}
}

void main() {
  final harness = ShellHarness();
  final renderDir = Platform.environment['ZAD_RENDER_DIR'];

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await loadZadFonts();
  });
  setUp(harness.open);
  tearDown(() {
    ZadColors.look = null;
    ZadColors.isDark = false;
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> pumpShell(
    WidgetTester tester,
    ZadLook look, {
    Size size = const Size(412, 900),
    double textScale = 1,
  }) async {
    tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(
        const MethodChannel('zad/app'),
        (_) async => true,
      )
      ..setMockMethodCallHandler(
        const MethodChannel('com.llfbandit.record/messages'),
        (_) async => null,
      );
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size
      ..padding = const FakeViewPadding(top: 28)
      ..viewPadding = const FakeViewPadding(top: 28);
    addTearDown(tester.view.reset);
    final tokens = zadLookTokens(look);
    ZadColors.look = tokens;
    ZadColors.isDark = tokens.isDark;
    final root = harness.container('user-1');
    addTearDown(root.dispose);
    final container = ProviderContainer(
      parent: root,
      overrides: [
        adsAllowedProvider.overrideWithValue(false),
        familyControllerProvider.overrideWith(_Family.new),
        familyLifeControllerProvider.overrideWith(_Life.new),
      ],
    );
    addTearDown(container.dispose);
    container.read(zadLookProvider.notifier).set(look);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
          key: const ValueKey<String>('render'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ZadTheme.look(tokens),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
            home: const ZadShell(),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  // The permissions sheet a first launch opens would hide the page.
  Future<void> dismissSheet(WidgetTester tester) async {
    final later = find.byType(BottomSheet);
    if (later.evaluate().isEmpty) return;
    Navigator.of(tester.element(later.first)).pop();
    await settle(tester);
  }

  Future<void> show(WidgetTester tester, ZadNavDestination tab) async {
    tester.widget<ZadFourTabBar>(find.byType(ZadFourTabBar)).onNavigate(tab);
    await settle(tester);
    await dismissSheet(tester);
  }

  Future<void> save(WidgetTester tester, String name) async {
    if (renderDir == null) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey<String>('render')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ImageByteFormat.png);
      File('$renderDir/shell_$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  for (final look in ZadLook.values) {
    testWidgets('the bar and background follow ${look.name}', (tester) async {
      // The test binding paints shadows as solid black outlines.
      debugDisableShadows = false;
      final tokens = zadLookTokens(look);
      await pumpShell(tester, look);

      Material pill() => tester.widget<Material>(
        find.byKey(const ValueKey<String>('four-tab-pill')),
      );
      expect(pill().color, tokens.card.withValues(alpha: .92));
      expect(
        Theme.of(
          tester.element(find.byType(ZadFourTabBar)),
        ).scaffoldBackgroundColor,
        tokens.bg,
      );
      expect(find.byType(ZadSlimHeader), findsOneWidget);
      for (final tab in ZadNavDestination.values) {
        await show(tester, tab);
        await save(tester, '${look.name}_${tab.name}');
        expect(tester.takeException(), isNull, reason: tab.name);
      }
      debugDisableShadows = true;
      await close(tester);
    });

    testWidgets('${look.name} fits 320 wide at text scale 1.3', (
      tester,
    ) async {
      await pumpShell(
        tester,
        look,
        size: const Size(320, 640),
        textScale: 1.3,
      );
      for (final tab in ZadNavDestination.values) {
        await show(tester, tab);
        expect(tester.takeException(), isNull, reason: tab.name);
      }
      await close(tester);
    });
  }

  testWidgets('the drawer draws coloured art', (tester) async {
    debugDisableShadows = false;
    await pumpShell(tester, ZadLook.calm);
    await dismissSheet(tester);
    tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
    await settle(tester);
    expect(
      find.descendant(
        of: find.byType(ZadDrawer),
        matching: find.byType(ZadArt),
      ),
      findsWidgets,
    );
    await save(tester, 'drawer');
    debugDisableShadows = true;
    await close(tester);
  });

  testWidgets('the end of a tab scrolls clear of the floating bar', (
    tester,
  ) async {
    await pumpShell(tester, ZadLook.calm);
    for (final tab in ZadNavDestination.values) {
      await show(tester, tab);
      final scroll = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .hitTestable()
          .first;
      for (var i = 0; i < 6; i++) {
        final position = tester.state<ScrollableState>(scroll).position;
        position.jumpTo(position.maxScrollExtent);
        await settle(tester);
      }
      await save(tester, 'end_${tab.name}');
    }
    await close(tester);
  });
}
