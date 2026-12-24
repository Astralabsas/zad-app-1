// Promo camera: the real shopping list and pantry in Saudi Arabic, 360x800 at 3x.
// flutter test test/visual/shop_shots_test.dart --run-skipped --dart-define=ZAD_SA=true
@Tags(['screens-png'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/wiring/screens_wiring.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/household/presentation/household_screen.dart';
import 'package:zad/features/inventory/data/shopping_allergy.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/inventory/application/household_shopping_flag.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';
import 'package:zad/shared/navigation/destinations.dart';

import '../support/fonts.dart';
import '../support/quiet_household.dart';
import '../support/shell_harness.dart';

const Family _family = Family(
  id: 'f1',
  inviteCode: 'ZAD-1A2B3C4D5E',
  members: <FamilyMember>[
    FamilyMember(id: 'm1', userId: 'user-1', role: FamilyRole.admin, alias: 'أبو فهد'),
    FamilyMember(id: 'm2', userId: 'um', role: FamilyRole.admin, alias: 'أم فهد'),
    FamilyMember(id: 'm3', userId: 'fahd', role: FamilyRole.child, alias: 'فهد'),
  ],
);

class _Family extends FamilyController {
  @override
  FamilyView build() =>
      const FamilyView(status: InFamily(_family), userId: 'user-1');
  @override
  Future<void> refresh() async {}
}

class _Pantry extends PantryController {
  @override
  PantryView build() => const PantryView(
    items: <InventoryItem>[
      InventoryItem(id: 'p1', userId: 'user-1', itemName: 'رز', quantity: 2, lowStockThreshold: 1),
      InventoryItem(id: 'p2', userId: 'user-1', itemName: 'خبز', quantity: 3, lowStockThreshold: 1),
      InventoryItem(id: 'p3', userId: 'user-1', itemName: 'حليب', quantity: 4, lowStockThreshold: 1),
      InventoryItem(id: 'p4', userId: 'user-1', itemName: 'بيض', quantity: 12, lowStockThreshold: 3),
    ],
  );
  @override
  Future<void> refresh({bool force = false}) async {}
}

ShoppingItem _line(String id, String name, [String user = 'user-1']) =>
    ShoppingItem(id: id, userId: user, itemName: name);

class _List extends QuietShopping {
  @override
  ShoppingView build() => ShoppingView(
    items: <ShoppingItem>[
      _line('1', 'رز', 'fahd'),
      _line('2', 'خبز', 'um'),
      _line('3', 'حليب'),
      _line('4', 'طماطم', 'um'),
    ],
  );
  @override
  Future<void> toggle(String id, {required bool purchased}) async {
    state = ShoppingView(
      items: <ShoppingItem>[
        for (final i in state.items)
          if (i.id == id) i.copyWith(isPurchased: purchased) else i,
      ],
    );
  }

  @override
  Future<void> buy(List<String> ids) async {
    for (final id in ids) {
      await toggle(id, purchased: true);
    }
  }
}

class _Allergy implements ShoppingAllergyRemote {
  @override
  Future<Map<String, String>> fetch() async => const <String, String>{};
}

void main() {
  final harness = ShellHarness();
  final out = Platform.environment['SHOTS_OUT'] ?? 'test/visual/out';

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await harness.open();
  });

  testWidgets('promo shots', (tester) async {
    await loadZadFonts();
    debugDisableShadows = false;
    wireScreens();
    wireSlots();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (call) async => null,
        );
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final q = quietHouseholdOverrides;
    final container = harness.container(
      'user-1',
      household: [
        q[1], q[3], ...q.sublist(5),
        pantryControllerProvider.overrideWith(_Pantry.new),
        shoppingControllerProvider.overrideWith(_List.new),
        familyControllerProvider.overrideWith(_Family.new),
        householdShoppingFlagProvider.overrideWith((_) async => true),
        shoppingAllergyRemoteProvider.overrideWithValue(_Allergy()),
        adsAllowedProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);

    Widget app(HouseholdSection section) => UncontrolledProviderScope(
      container: container,
      child: RepaintBoundary(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ZadTheme.light(),
          locale: const Locale('ar', 'SA'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          // A still phone: scene loops at rest.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: HouseholdScreen(key: ValueKey(section), initialSection: section),
        ),
      ),
    );

    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    void boxes(String shot) {
      for (final e in find.byType(Text).evaluate()) {
        final t = (e.widget as Text).data ?? '';
        if (!RegExp('رز|خبز|في البيت|حليب|بيض|طماطم|اشتر').hasMatch(t)) continue;
        final b = e.renderObject! as RenderBox;
        final r = b.localToGlobal(Offset.zero) & b.size;
        debugPrint('BOX $shot "$t" ${(r.left * 3).round()},${(r.top * 3).round()},${(r.right * 3).round()},${(r.bottom * 3).round()}');
      }
    }

    Future<void> shot(String name) async {
      await settle();
      expect(tester.takeException(), isNull);
      boxes(name);
      await tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).first,
        );
        final image = await boundary.toImage(pixelRatio: 3);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        debugPrint('SIZE $name ${image.width}x${image.height}');
        File('$out/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    // A real scroll of the real page: the list starts below the fold.
    Future<void> scrollTo(String text, double alignment) async {
      await Scrollable.ensureVisible(
        tester.element(find.text(text, skipOffstage: false).first),
        alignment: alignment,
      );
      await settle();
    }

    await tester.pumpWidget(app(HouseholdSection.shopping));
    await settle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -350));
    await settle();
    await scrollTo('رز', 0.12);
    await shot('shop_rice');
    await tester.tap(find.text('خبز'));
    // Let the «bought» snackbar leave.
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
    // The bought section sits under the list's cards.
    for (var i = 0; i < 20 && find.text('خبز').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await settle();
    }
    await scrollTo('خبز', 0.55);
    await shot('shop_bread_bought');

    await tester.pumpWidget(app(HouseholdSection.pantry));
    // رز to بيض on one screen: scroll past the scene.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await settle();
    await scrollTo('رز', 0.2);
    await shot('pantry');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    debugDisableShadows = true;
  });
}
