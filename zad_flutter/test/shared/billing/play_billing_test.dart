import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/billing/data/play_billing.dart';

/// Minimal InAppPurchase fake: any unoverridden method (such as
/// `getPlatformAddition`) throws [UnimplementedError], proving iOS never
/// invokes the Android platform addition.
class _FakeIap extends Fake implements InAppPurchase {
  final List<String> completed = <String>[];

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase.productID);
  }
}

/// Play, scripted: what restore reports, and what the billing did with it.
class _FakeStore implements PlayStore {
  final StreamController<List<PurchaseDetails>> stream =
      StreamController<List<PurchaseDetails>>.broadcast();
  List<PurchaseDetails> owned = <PurchaseDetails>[];
  bool available = true;
  Set<String> onPlay = <String>{'zad_sub_plus_monthly'};
  final Set<String> pending = <String>{};
  final Map<String, String> accounts = <String, String>{};
  final List<String> completed = <String>[];
  final List<String> consumed = <String>[];
  final List<String?> boughtFor = <String?>[];

  /// Base plans per product, in Play's order; empty = one product, no plan.
  List<(String, String)> basePlans = <(String, String)>[];
  final Map<ProductDetails, String> _planOf = <ProductDetails, String>{};
  final List<String?> boughtPlans = <String?>[];

  @override
  Stream<List<PurchaseDetails>> get purchases => stream.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> restore() async => stream.add(owned);

  ProductDetails _details(String id, String price) => ProductDetails(
    id: id,
    title: id,
    description: '',
    price: price,
    rawPrice: 0,
    currencyCode: 'USD',
  );

  @override
  Future<List<ProductDetails>> products(Set<String> ids) async {
    if (basePlans.isEmpty) {
      return <ProductDetails>[
        for (final id in ids.where(onPlay.contains)) _details(id, r'US$13.99'),
      ];
    }
    final found = <ProductDetails>[];
    for (final id in ids.where(onPlay.contains)) {
      for (final (plan, price) in basePlans) {
        final product = _details(id, price);
        _planOf[product] = plan;
        found.add(product);
      }
    }
    return found;
  }

  @override
  String? basePlanOf(ProductDetails product) => _planOf[product];

  @override
  Future<bool> buy(ProductDetails product, {required String? accountId}) async {
    boughtFor.add(accountId);
    boughtPlans.add(_planOf[product]);
    return true;
  }

  @override
  Future<void> complete(PurchaseDetails purchase) async =>
      completed.add(purchase.productID);

  @override
  Future<void> consume(PurchaseDetails purchase) async =>
      consumed.add(purchase.productID);

  @override
  bool isPending(PurchaseDetails purchase) =>
      pending.contains(purchase.verificationData.serverVerificationData);

  @override
  String? accountOf(PurchaseDetails purchase) =>
      accounts[purchase.verificationData.serverVerificationData];
}

PurchaseDetails _purchase(
  String product, {
  required String token,
  PurchaseStatus status = PurchaseStatus.restored,
  bool unfinished = true,
}) => PurchaseDetails(
  purchaseID: 'GPA.$token',
  productID: product,
  verificationData: PurchaseVerificationData(
    localVerificationData: '',
    serverVerificationData: token,
    source: 'google_play',
  ),
  transactionDate: '0',
  status: status,
)..pendingCompletePurchase = unfinished;

/// The billing over [store], with the server answering [answer] and the
/// signed-in account [me]. Records what was sent to `verify-purchase`.
({
  PlayBilling billing,
  List<Map<String, dynamic>> sent,
  List<BillingResult> results,
})
_billing(
  _FakeStore store, {
  Object? Function(Map<String, dynamic> body)? answer,
  String? me = 'user-a',
}) {
  final sent = <Map<String, dynamic>>[];
  final results = <BillingResult>[];
  final billing = PlayBilling(
    l10n: () => zadL10nArabic,
    store: store,
    verify: (body) async {
      sent.add(body);
      return (answer ??
          (_) => <String, dynamic>{'valid': true, 'tier': 'plus'})(body);
    },
    currentUser: () => me,
  );
  billing.results.listen(results.add);
  return (billing: billing, sent: sent, results: results);
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('each period shows and buys its own base plan', () async {
    // Yearly listed first: taking Play's first would charge a year.
    final store = _FakeStore()
      ..basePlans = <(String, String)>[
        ('yearly', r'US$139.99'),
        ('monthly', r'US$13.99'),
      ];
    final (:billing, sent: _, results: _) = _billing(store);
    const id = 'zad_sub_plus_monthly';

    expect(await billing.prices(<String>{id}), {id: r'US$13.99'});
    expect(await billing.prices(<String>{id}, period: BillingPeriod.yearly), {
      id: r'US$139.99',
    });
    await billing.buy(id);
    await billing.buy(id, period: BillingPeriod.yearly);
    expect(store.boughtPlans, <String>['monthly', 'yearly']);
  });

  test(
    'on start, a plan paid in an earlier session is granted and acknowledged',
    () async {
      final store = _FakeStore()
        ..owned = <PurchaseDetails>[
          _purchase('zad_sub_plus_monthly', token: 't1'),
        ];
      final b = _billing(store);

      await b.billing.start();
      await _settle();

      expect(b.sent.single['purchaseToken'], 't1');
      expect(store.completed, <String>['zad_sub_plus_monthly']);
      expect(b.results.single.granted, isTrue);
      expect(b.results.single.earlier, isTrue);
    },
  );

  test(
    'a finished plan is left alone — no call to the server on every start',
    () async {
      final store = _FakeStore()
        ..owned = <PurchaseDetails>[
          _purchase('zad_sub_plus_monthly', token: 't1', unfinished: false),
        ];
      final b = _billing(store);

      await b.billing.start();
      await _settle();

      expect(b.sent, isEmpty);
      expect(store.completed, isEmpty);
    },
  );

  test(
    'a seed pack granted, not consumed: verified again, then consumed',
    () async {
      final store = _FakeStore()
        ..owned = <PurchaseDetails>[
          _purchase('zad_pet_seeds_2000', token: 's1', unfinished: false),
        ];
      final b = _billing(
        store,
        answer: (_) => <String, dynamic>{'valid': true, 'kind': 'companion'},
      );

      await b.billing.start();
      await _settle();

      expect(b.sent.single['productId'], 'zad_pet_seeds_2000');
      expect(store.consumed, <String>['zad_pet_seeds_2000']);
      expect(store.completed, isEmpty, reason: 'consuming acknowledges it');
    },
  );

  test(
    'a payment Play is still waiting for is not sent to the server',
    () async {
      final store = _FakeStore()
        ..owned = <PurchaseDetails>[
          _purchase('zad_sub_plus_monthly', token: 'p1'),
        ]
        ..pending.add('p1');
      final b = _billing(store);

      await b.billing.start();
      await _settle();

      expect(b.sent, isEmpty);
    },
  );

  test(
    "another Zad account's unfinished purchase is never granted to this one",
    () async {
      final store = _FakeStore()
        ..owned = <PurchaseDetails>[
          _purchase('zad_sub_plus_monthly', token: 'mine'),
          _purchase('zad_sub_basic_monthly', token: 'theirs'),
          _purchase('zad_pet_fella', token: 'before-binding'),
        ]
        ..accounts.addAll(<String, String>{
          'mine': 'user-a',
          'theirs': 'user-b',
        });
      final b = _billing(store);

      await b.billing.start();
      await _settle();

      expect(
        b.sent.map((s) => s['purchaseToken']),
        unorderedEquals(<String>['mine', 'before-binding']),
      );
      // Said, not dropped in silence; and once, though restore runs again.
      await b.billing.restore();
      await _settle();
      final refused = b.results.where((r) => !r.granted).toList();
      expect(refused.single.message, contains('حساب زاد تاني'));
      expect(refused.single.earlier, isTrue);
    },
  );

  test(
    'a seed pack the server refused is neither consumed nor acknowledged',
    () async {
      final store = _FakeStore();
      final b = _billing(
        store,
        answer: (_) => <String, dynamic>{'valid': false, 'reason': 'pending'},
      );
      await b.billing.start();

      store.stream.add(<PurchaseDetails>[
        _purchase(
          'zad_pet_seeds_500',
          token: 's2',
          status: PurchaseStatus.purchased,
        ),
      ]);
      await _settle();

      expect(store.consumed, isEmpty);
      expect(store.completed, isEmpty);
      expect(b.results.single.granted, isFalse);
      expect(b.results.single.earlier, isFalse);
    },
  );

  test(
    'a verify that fails is not acknowledged, so the next start finds it',
    () async {
      final store = _FakeStore();
      final b = _billing(store, answer: (_) => throw StateError('offline'));
      await b.billing.start();

      store.stream.add(<PurchaseDetails>[
        _purchase(
          'zad_sub_plus_monthly',
          token: 't9',
          status: PurchaseStatus.purchased,
        ),
      ]);
      await _settle();

      expect(store.completed, isEmpty);
      expect(b.results.single.message, contains('هنحاول تاني'));
    },
  );

  test('Play reporting the same purchase twice sends it once', () async {
    final store = _FakeStore();
    final gate = Completer<Object?>();
    var calls = 0;
    final billing = PlayBilling(
      l10n: () => zadL10nArabic,
      store: store,
      verify: (_) {
        calls++;
        return gate.future;
      },
      currentUser: () => 'user-a',
    );
    await billing.start();

    final p = _purchase(
      'zad_sub_plus_monthly',
      token: 'dup',
      status: PurchaseStatus.purchased,
    );
    store.stream
      ..add(<PurchaseDetails>[p])
      ..add(<PurchaseDetails>[p]);
    await _settle();
    gate.complete(<String, dynamic>{'valid': true});
    await _settle();

    expect(calls, 1);
    expect(store.completed, <String>['zad_sub_plus_monthly']);
  });

  test('a purchase is tied to the Zad account that made it', () async {
    final store = _FakeStore();
    final b = _billing(store);

    expect(await b.billing.buy('zad_sub_plus_monthly'), BillingOutcome.started);
    expect(store.boughtFor, <String?>['user-a']);
    expect(
      await b.billing.buy('zad_sub_ultra_monthly'),
      BillingOutcome.notOnPlay,
    );
    store.available = false;
    expect(
      await b.billing.buy('zad_sub_plus_monthly'),
      BillingOutcome.unavailable,
    );
  });

  test('no Play on the phone: start is quiet and nothing is sent', () async {
    final store = _FakeStore()
      ..available = false
      ..owned = <PurchaseDetails>[
        _purchase('zad_sub_plus_monthly', token: 't1'),
      ];
    final b = _billing(store);

    await b.billing.start();
    await _settle();

    expect(b.sent, isEmpty);
  });

  test(
    'each owned purchase is verified and finished as its own product only',
    () async {
      final store = _FakeStore()
        ..owned = <PurchaseDetails>[
          _purchase('zad_pet_sunglasses', token: 'g1'),
          _purchase('zad_pet_bg_night', token: 'b1'),
        ];
      final b = _billing(
        store,
        answer: (body) => <String, dynamic>{
          'valid': true,
          'kind': 'companion',
          'product': body['productId'],
        },
      );

      await b.billing.start();
      await _settle();

      // Two purchases, two verifications, each carrying only its own product:
      // a restore never widens one product into another.
      expect(b.sent.map((m) => m['productId']).toList(), <String>[
        'zad_pet_sunglasses',
        'zad_pet_bg_night',
      ]);
      expect(b.sent.map((m) => m['purchaseToken']).toList(), <String>[
        'g1',
        'b1',
      ]);
      expect(store.completed, <String>[
        'zad_pet_sunglasses',
        'zad_pet_bg_night',
      ]);
    },
  );

  test('buying one item asks Play for exactly that product', () async {
    final store = _FakeStore()..onPlay = <String>{'zad_pet_sunglasses'};
    final b = _billing(store);

    final outcome = await b.billing.buy(
      ZadPlayProducts.companionItem('sunglasses'),
    );

    expect(outcome, BillingOutcome.started);
    expect(store.boughtFor, hasLength(1));
  });

  group('one Play product is one catalog item (58a)', () {
    // The catalog rows in the wardrobe migrations: id, then its Play product.
    final rows = RegExp(
      r"\('(\w+)',\s*'(?:persona|outfit|background)',[^\n]*?,\s*(null|'zad_pet_\w+'),\s*(?:null|[0-9.]+),\s*\d+\)",
    );
    final first = File('../supabase/migrations/20261012030000_companion.sql')
        .readAsStringSync();
    final second = File(
      '../supabase/migrations/20261231000000_companion_store.sql',
    ).readAsStringSync();
    final catalog = <String, String?>{
      for (final m in [...rows.allMatches(first), ...rows.allMatches(second)])
        m.group(1)!: m.group(2) == 'null'
            ? null
            : m.group(2)!.replaceAll("'", ''),
    };

    test('the migrations were parsed', () {
      expect(catalog.length, greaterThanOrEqualTo(29));
    });

    test('the app asks Play for the product the server maps to the item', () {
      catalog.forEach((id, product) {
        if (product == null) return;
        expect(ZadPlayProducts.companionItem(id), product, reason: id);
      });
    });

    test('no two items share a Play product, and none is zad_pet_all', () {
      final products = catalog.values.whereType<String>().toList();
      expect(products.toSet().length, products.length);
      expect(products, isNot(contains(ZadPlayProducts.allCharacters)));
    });

    test('seeds-only items have no Play product to buy', () {
      for (final id in <String>[
        'tamra', 'rumman', 'ghayma', 'round_glasses', 'bow_tie', 'headphones',
        'crown', 'sea', 'desert', 'space', //
      ]) {
        expect(catalog[id], isNull, reason: id);
      }
    });
  });

  group('PluginPlayStore is iOS-safe (5.4)', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('consume on iOS avoids Android platform addition', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final iap = _FakeIap();
      final store = PluginPlayStore(iap: iap);

      final pending = _purchase('zad_pet_seeds_500', token: 'ios-1');
      await store.consume(pending);
      expect(iap.completed, <String>['zad_pet_seeds_500']);

      final done = _purchase(
        'zad_pet_seeds_2000',
        token: 'ios-2',
        unfinished: false,
      );
      await store.consume(done);
      expect(iap.completed, <String>['zad_pet_seeds_500']);
    });

    test('Android-only helpers return safe defaults on iOS', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final store = PluginPlayStore(iap: _FakeIap());
      final purchase = _purchase('zad_sub_plus_monthly', token: 'ios-3');
      final product = ProductDetails(
        id: 'zad_sub_plus_monthly',
        title: 'Plus',
        description: '',
        price: r'$13.99',
        rawPrice: 13.99,
        currencyCode: 'USD',
      );

      expect(store.basePlanOf(product), isNull);
      expect(store.isPending(purchase), isFalse);
      expect(store.accountOf(purchase), isNull);
    });
  });
}
