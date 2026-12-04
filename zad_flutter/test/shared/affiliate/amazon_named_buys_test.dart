// «من أمازون» beside lines that name several missing things: one chip per
// name, none for fresh food or a child, and the tap goes out tagged.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/buy_item.dart';
import 'package:zad/shared/affiliate/presentation/amazon_buy_chip.dart';
import 'package:zad/shared/affiliate/presentation/amazon_named_buys.dart';
import 'package:zad/shared/brain/domain/daily_brief.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

const List<BuyItem> _items = <BuyItem>[
  (name: 'رز', category: null),
  (name: 'طماطم', category: null),
  (name: 'رز', category: null),
  (name: 'صابون', category: null),
];

void main() {
  final opened = <Uri>[];
  final logged = <String>[];

  Future<void> pump(WidgetTester tester, {bool allowed = true}) async {
    opened.clear();
    logged.clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          amazonChipsAllowedProvider.overrideWithValue(allowed),
          accountCountryProvider.overrideWithValue('EG'),
          amazonOpenerProvider.overrideWithValue((u) async => opened.add(u)),
          amazonClickLoggerProvider.overrideWithValue(
            (screen) async => logged.add(screen),
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(
            body: AmazonNamedBuys(items: _items, sourceScreen: 'home_critical'),
          ),
        ),
      ),
    );
  }

  testWidgets('one tagged chip per name, none for fresh food', (tester) async {
    await pump(tester);
    expect(find.byType(AmazonBuyChip), findsNWidgets(2));
    expect(find.text('طماطم'), findsNothing);
    expect(find.byType(AmazonChipsNote), findsOneWidget);

    await tester.tap(find.byType(AmazonBuyChip).first);
    await tester.pump();
    expect(opened.single.queryParameters['k'], 'رز');
    expect(opened.single.queryParameters['tag'], 'zad04-21');
    expect(logged, <String>['home_critical']);
  });

  testWidgets('nothing when chips are not allowed', (tester) async {
    await pump(tester, allowed: false);
    expect(find.text('رز'), findsNothing);
    expect(find.byType(AmazonBuyChip), findsNothing);
  });

  test('the brief names what its shortage line can buy', () {
    final lines = dailyBrief(
      pantry: const <InventoryItem>[
        InventoryItem(id: '1', userId: 'u', itemName: 'صابون', quantity: 0),
      ],
      doses: const [],
      subscriptions: const [],
      today: DateTime.utc(2026, 12, 3),
      now: DateTime.utc(2026, 12, 3, 12),
    );
    expect(lines.single.kind, BriefKind.shortage);
    expect(lines.single.buy.single.name, 'صابون');
  });
}
