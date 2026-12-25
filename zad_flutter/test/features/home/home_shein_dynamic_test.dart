// SHEIN picks for this customer (item 34): the server's own list first, the RPC
// when that is missing, one search per run, links of the two allowed shapes
// only, and the one disclosure line under the bar.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/home/presentation/home_shein_strip.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

import '../../support/quiet_household.dart';

const String _dashboard = 'https://onelink.shein.com/60/67x9gydalfpz';
const String _page =
    'https://m.shein.com/us/Floral-Dress-p-12345-cat-1727.html';
// A made-up id: the test never sees the real one.
const String _product = '$_page?ad_type=KOC&campaign=goods&koc_id=1234567890';

Map<String, Object?> _item(String id, {String link = _dashboard}) =>
    <String, Object?>{
      'id': id,
      'title': 'فستان $id',
      'image_url': 'https://img.ltwebstatic.com/$id.jpg',
      'price': '99',
      'currency': 'SAR',
      'reason': 'needed',
      'web_url': link,
      'app_url': link,
    };

void main() {
  group('the two link shapes', () {
    test('a product page takes exactly the three parameters', () {
      expect(isSheinProductCommissionLink(_product), isTrue);
      for (final bad in <String>[
        _page,
        '$_page?ad_type=KOC&campaign=goods',
        '$_product&x=1',
        '$_product&koc_id=1234567891',
        '$_product#top',
        '$_page?ad_type=KOC&campaign=goods&koc_id=abc',
        '$_page?ad_type=OTHER&campaign=goods&koc_id=1234567890',
        _product.replaceFirst('https://', 'http://'),
        _product.replaceFirst('m.shein.com', 'm.shein.com.evil.example'),
        _product.replaceFirst('https://', 'https://u:p@'),
        _product.replaceFirst('m.shein.com', 'm.shein.com:8443'),
      ]) {
        expect(isSheinProductCommissionLink(bad), isFalse, reason: bad);
      }
    });

    test('a pick may carry the dashboard link or that product link only', () {
      expect(SheinPick.fromJson(_item('1')), isNotNull);
      expect(SheinPick.fromJson(_item('1', link: _product)), isNotNull);
      expect(SheinPick.fromJson(_item('1', link: _page)), isNull);
    });

    test(
      'the product link opens as a normal link, never a made-up scheme',
      () async {
        final pick = SheinPick.fromJson(_item('1', link: _product))!;
        final seen = <String>[];
        final modes = <LaunchMode>[];
        await openSheinPick(
          pick,
          openApp: (_) async => false,
          launch: (u, m) async {
            seen.add('$u');
            modes.add(m);
            return true;
          },
        );
        expect(seen, <String>[_product]);
        expect(modes, <LaunchMode>[LaunchMode.externalApplication]);
        expect(seen.single, startsWith('https://'));
      },
    );
  });

  group('the picks list', () {
    late List<bool> asked;

    ProviderContainer container({required SheinPicksCall call, Object? rpc}) {
      final c = ProviderContainer(
        overrides: [
          sheinPicksCallProvider.overrideWithValue(call),
          worldRpcProvider.overrideWithValue((fn, p) async => rpc),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    setUp(() => asked = <bool>[]);

    test("the server's list is used, with the photo ones first", () async {
      final c = container(
        call: ({required refresh}) async {
          asked.add(refresh);
          return <String, Object?>{
            'ok': true,
            'due': false,
            'items': <Object?>[
              <String, Object?>{..._item('1'), 'image_url': ''},
              _item('2'),
            ],
          };
        },
        rpc: const <String, Object?>{'ok': true, 'items': <Object?>[]},
      );
      final picks = await c.read(sheinPicksProvider.future);
      expect(picks.map((p) => p.id), <String>['2', '1']);
      expect(asked, <bool>[false]);
    });

    test('a failed call falls back to the RPC', () async {
      final c = container(
        call: ({required refresh}) async => null,
        rpc: <String, Object?>{
          'ok': true,
          'items': <Object?>[_item('9')],
        },
      );
      expect(
        (await c.read(sheinPicksProvider.future)).map((p) => p.id),
        <String>['9'],
      );
    });

    test(
      'a list that is due asks for a search once, and shows what it finds',
      () async {
        var fresh = false;
        final c = container(
          call: ({required refresh}) async {
            asked.add(refresh);
            if (refresh) {
              fresh = true;
              return <String, Object?>{'ok': true, 'refreshed': true};
            }
            return <String, Object?>{
              'ok': true,
              'due': !fresh,
              'items': <Object?>[_item(fresh ? '2' : '1')],
            };
          },
        )..listen(sheinPicksProvider, (_, _) {});
        expect((await c.read(sheinPicksProvider.future)).single.id, '1');
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        expect((await c.read(sheinPicksProvider.future)).single.id, '2');
        expect(asked.where((r) => r), hasLength(1));
      },
    );

    test(
      'the search is asked for once per run, not on every rebuild',
      () async {
        final c = container(
          call: ({required refresh}) async {
            asked.add(refresh);
            return <String, Object?>{
              'ok': true,
              'due': true,
              'items': <Object?>[_item('1')],
            };
          },
        )..listen(sheinPicksProvider, (_, _) {});
        await c.read(sheinPicksProvider.future);
        await Future<void>.delayed(Duration.zero);
        c.invalidate(sheinPicksProvider);
        await c.read(sheinPicksProvider.future);
        expect(asked.where((r) => r), hasLength(1));
      },
    );
  });

  testWidgets('a Pexels stand-in photo is credited', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modesControllerProvider.overrideWith(QuietModes.new),
          sheinPicksCallProvider.overrideWithValue(
            ({required refresh}) async => <String, Object?>{
              'ok': true,
              'items': <Object?>[
                <String, Object?>{
                  ..._item('1'),
                  'image_url': 'https://images.pexels.com/photos/1/a.jpeg',
                },
              ],
            },
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Scaffold(body: HomeSheinStrip()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('صور توضيحية من Pexels، مش صورة المنتج نفسه'),
      findsOneWidget,
    );
    expect(find.textContaining('Unsplash'), findsNothing);
  });

  testWidgets('the bar carries the one disclosure line', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modesControllerProvider.overrideWith(QuietModes.new),
          sheinPicksCallProvider.overrideWithValue(
            ({required refresh}) async => <String, Object?>{
              'ok': true,
              'items': <Object?>[_item('1')],
            },
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: HomeSheinStrip()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('فستان 1'), findsOneWidget);
    expect(
      find.text('رابط شراء أفلييت — عمولة لزاد بدون أي زيادة عليك'),
      findsOneWidget,
    );
  });

  testWidgets('a section names the store and shows no price; a product card '
      'is as before', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modesControllerProvider.overrideWith(QuietModes.new),
          sheinPicksCallProvider.overrideWithValue(
            ({required refresh}) async => <String, Object?>{
              'ok': true,
              'items': <Object?>[
                <String, Object?>{..._item('1'), 'section': true},
                _item('2'),
              ],
            },
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Scaffold(body: HomeSheinStrip()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // One of each: the chip and its button, then the price, reason and button.
    for (final t in <String>['قسم', 'افتح شي إن', 'تحتاجه', 'شوف في شي إن']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.textContaining('99'), findsOneWidget);
    expect(find.bySemanticsLabel('افتح متجر شي إن'), findsOneWidget);
  });
}
