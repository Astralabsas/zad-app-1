// «اشتري اللي ناقصك» (E19) and SHEIN's own bar under it: needs and shops
// near you in one picture-led block, the picks on their own. Fakes only:
// pantry, the picks RPC, the nearby snapshot, the item photos and the openers.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/home/presentation/home_amazon_strip.dart';
import 'package:zad/features/home/presentation/home_shein_strip.dart';
import 'package:zad/features/home/presentation/home_shop_block.dart';
import 'package:zad/features/nearby/data/nearby_repository.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/data/item_images.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

import '../../support/quiet_household.dart';

class _Nearby implements NearbyRepository {
  new(this.snapshot);
  final NearbySnapshot? snapshot;
  @override
  NearbySnapshot? cached() => snapshot;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Images extends ItemImages {
  new([this.known = const <String, String?>{}]);
  final Map<String, String?> known;
  @override
  Map<String, String?> build() => known;
  @override
  void want(String name) {}
}

const GeoPoint _home = GeoPoint(30.0444, 31.2357);

NearbySnapshot _shops() => NearbySnapshot(
  center: _home,
  fetchedAt: DateTime.utc(2026, 11, 30),
  supermarkets: const <NearbyStore>[
    NearbyStore(
      name: 'خير زمان',
      at: GeoPoint(30.0464, 31.2357),
      kind: StoreKind.supermarket,
    ),
  ],
  pharmacies: const <NearbyStore>[
    NearbyStore(
      name: 'العزبي',
      at: GeoPoint(30.0484, 31.2357),
      kind: StoreKind.pharmacy,
    ),
  ],
);

Map<String, Object?> _pick(String id, String reason) => <String, Object?>{
  'id': id,
  'title': 'فستان $id',
  'image_url': 'https://img.shein.com/$id.jpg',
  'price': '99',
  'currency': 'EGP',
  'reason': reason,
  'web_url': 'https://onelink.shein.com/1/$id',
  'app_url': 'https://onelink.shein.com/1/$id',
};

const List<InventoryItem> _short = <InventoryItem>[
  InventoryItem(
    id: 'e',
    userId: 'u',
    itemName: 'بيض',
    quantity: 0,
    lowStockThreshold: 2,
  ),
  InventoryItem(
    id: 'r',
    userId: 'u',
    itemName: 'رز',
    quantity: 1,
    lowStockThreshold: 2,
  ),
];

void main() {
  final amazon = <String>[];
  final clicks = <String>[];
  final shein = <String>[];
  var added = 0;

  setUp(() {
    amazon.clear();
    clicks.clear();
    shein.clear();
    added = 0;
    ZadScreens.showAddShoppingSheet = (_) async => added++;
  });

  Future<void> pump(
    WidgetTester tester, {
    List<InventoryItem> pantry = const <InventoryItem>[],
    List<Object?> picks = const <Object?>[],
    NearbySnapshot? nearby,
    bool reduceMotion = false,
    Object? hints,
    Map<String, String?> photos = const <String, String?>{},
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietHouseholdOverrides.skip(1),
          pantryControllerProvider.overrideWith(
            () => QuietPantry(PantryView(items: pantry)),
          ),
          accountCountryProvider.overrideWithValue('EG'),
          itemImagesProvider.overrideWith(() => _Images(photos)),
          amazonHintsCallProvider.overrideWithValue(() async => hints),
          nearbyRepositoryProvider.overrideWithValue(_Nearby(nearby)),
          worldRpcProvider.overrideWithValue(
            (f, p) async => <String, Object?>{
              'ok': true,
              'country': 'EG',
              'items': picks,
            },
          ),
          amazonOpenerProvider.overrideWithValue(
            (uri) async => amazon.add('$uri'),
          ),
          amazonClickLoggerProvider.overrideWithValue(
            (s) async => clicks.add(s),
          ),
          sheinOpenerProvider.overrideWithValue(
            (p) async => shein.add(p.webUrl),
          ),
        ],
        child: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: MaterialApp(
            theme: ZadTheme.light(),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: <Widget>[HomeSheinStrip(), HomeShopBlock()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('needs and shops sit in one block, SHEIN in its own bar', (
    tester,
  ) async {
    await pump(
      tester,
      pantry: _short,
      picks: <Object?>[_pick('1', 'trending')],
      nearby: _shops(),
    );
    expect(find.text('اشتري اللي ناقصك'), findsOneWidget);
    // Needs, most urgent first, with their reason chips.
    expect(find.text('بيض'), findsOneWidget);
    expect(find.text('رز'), findsOneWidget);
    expect(find.text('خلص'), findsOneWidget);
    expect(find.text('قرب يخلص'), findsOneWidget);
    // The SHEIN pick with its price, in its own bar, not at the end of the
    // needs row.
    for (final t in <String>['فستان 1', '99 ج.م']) {
      expect(
        find.descendant(
          of: find.byType(HomeSheinStrip),
          matching: find.text(t),
        ),
        findsOneWidget,
      );
    }
    // Shops near you, as cards.
    expect(find.text('جنبك'), findsOneWidget);
    expect(find.text('خير زمان'), findsOneWidget);
    expect(find.text('العزبي'), findsOneWidget);
    expect(find.text('ماركت'), findsOneWidget);
    expect(find.text('صيدلية'), findsOneWidget);
    expect(find.text('تسوق من أمازون'), findsNothing);
    expect(find.text('تسوق من SHEIN'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a need opens our tagged Amazon search and records the click', (
    tester,
  ) async {
    await pump(tester, pantry: _short);
    await tester.tap(find.text('بيض'));
    await tester.pump();
    expect(amazon, hasLength(1));
    expect(amazon.single, startsWith('https://www.amazon.eg/s?k='));
    expect(amazon.single, endsWith('&tag=zad04-21'));
    expect(clicks, <String>[kShopBlockSource]);
  });

  testWidgets('the cards follow this customer: what runs out soon is added, '
      'what they do not want is not, and it still opens our tag', (
    tester,
  ) async {
    await pump(
      tester,
      pantry: _short,
      hints: <String, Object?>{
        'items': <Object?>[
          <String, Object?>{'name': 'لبن', 'kind': 'soon'},
          <String, Object?>{'name': 'سمك', 'kind': 'regular'},
        ],
        'avoid': <Object?>['رز'],
        'liked': <Object?>[],
      },
    );
    expect(find.text('بيض'), findsOneWidget);
    expect(find.text('لبن'), findsOneWidget);
    expect(find.text('رز'), findsNothing);
    expect(find.text('سمك'), findsNothing);
    await tester.tap(find.text('لبن'));
    await tester.pump();
    expect(amazon.single, startsWith('https://www.amazon.eg/s?k='));
    expect(amazon.single, endsWith('&tag=zad04-21'));
  });

  testWidgets('item photos carry the Pexels credit; no photo, no credit', (
    tester,
  ) async {
    await pump(tester, pantry: _short);
    expect(find.text('الصور من Pexels'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await pump(
      tester,
      pantry: _short,
      photos: <String, String?>{'بيض': 'https://images.pexels.com/p.jpg'},
      reduceMotion: true,
    );
    expect(find.text('الصور من Pexels'), findsOneWidget);
  });

  testWidgets('a SHEIN card opens the affiliate link the server returned', (
    tester,
  ) async {
    await pump(tester, picks: <Object?>[_pick('7', 'needed')]);
    await tester.tap(find.text('شوف في شي إن'));
    await tester.pump();
    expect(shein, <String>['https://onelink.shein.com/1/7']);
    expect(amazon, isEmpty);
    expect(clicks, <String>[kSheinBarSource]);
  });

  testWidgets('a pick with no photo is drawn, never dropped, and the ones '
      'with a photo lead', (tester) async {
    await pump(
      tester,
      picks: <Object?>[
        _pick('bare', 'needed')..['image_url'] = null,
        _pick('shot', 'trending'),
      ],
    );
    expect(find.text('فستان bare'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('shein-pick-art')), findsWidgets);
    // Right to left: the first card is the rightmost one.
    expect(
      tester.getCenter(find.text('فستان shot')).dx,
      greaterThan(tester.getCenter(find.text('فستان bare')).dx),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the SHEIN bar fits 360x640 at 1.3 text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(
      tester,
      picks: <Object?>[
        _pick('1', 'needed')..['image_url'] = '',
        _pick('2', 'trending'),
      ],
    );
    expect(find.text('شوف في شي إن'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('cards are at least 44dp and show a drawing, not a blank', (
    tester,
  ) async {
    await pump(tester, pantry: _short, picks: <Object?>[_pick('1', 'needed')]);
    for (final t in <String>['بيض', 'فستان 1']) {
      final card = find.ancestor(
        of: find.text(t),
        matching: find.byType(DecoratedBox),
      );
      expect(tester.getSize(card.last).height, greaterThanOrEqualTo(44));
    }
    // No photo yet for «بيض»: the art-kit drawing stands in its place.
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('nothing to buy: a designed empty state, buttons still work', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('مفيش ناقص دلوقتي'), findsOneWidget);
    expect(
      find.text('ضيف اللي ناقصك في قايمة التسوق وهيظهر هنا بصورته'),
      findsOneWidget,
    );
    // The shops row has its own designed line when none are kept.
    expect(
      find.text('اعرف الماركتات والصيدليات اللي جنبك — اضغط وحدّد مكانك'),
      findsOneWidget,
    );
    await tester.tap(find.text('إضافة'));
    await tester.pump();
    expect(added, 1);
    await tester.tap(find.text('العروض'));
    await tester.pump();
    expect(amazon.single, startsWith('https://www.amazon.eg/deals?tag='));
  });

  testWidgets('no picks: no SHEIN bar, the needs stay', (tester) async {
    await pump(tester, pantry: _short);
    expect(find.text('بيض'), findsOneWidget);
    expect(find.text('تسوق من SHEIN'), findsNothing);
  });

  testWidgets('with reduced motion everything is in place at once', (
    tester,
  ) async {
    await pump(
      tester,
      pantry: _short,
      picks: <Object?>[_pick('1', 'needed')],
      nearby: _shops(),
      reduceMotion: true,
    );
    expect(find.text('بيض'), findsOneWidget);
    expect(find.text('ماركت'), findsOneWidget);
  });
}
