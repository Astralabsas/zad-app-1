// WorldStatusCard draws what it is given; the per-world cards read the
// server's answer and render nothing when there is none.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/shortage.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart' as pc;
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/presentation/world_status_card.dart';
import 'package:zad/shared/worlds/presentation/world_status_cards.dart';

import '../../support/quiet_household.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  WorldRpc? rpc,
  PantryView pantry = const PantryView(),
  pc.PharmacyView pharmacy = const pc.PharmacyView(),
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (rpc != null) worldRpcProvider.overrideWithValue(rpc),
        nowProvider.overrideWithValue(DateTime.now),
        pantryControllerProvider.overrideWith(() => QuietPantry(pantry)),
        pc.pharmacyControllerProvider.overrideWith(
          () => QuietPharmacy(pharmacy),
        ),
      ],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the headline, at most 3 rows and 3 actions', (t) async {
    var tapped = 0;
    await _pump(
      t,
      WorldStatusCard(
        accent: Colors.teal,
        headline: '7',
        label: 'قربت تخلص',
        subtitle: 'تحت',
        rows: <WorldStatusRow>[
          for (var i = 0; i < 5; i++)
            WorldStatusRow(title: 'صف $i', trailing: 'يوم'),
        ],
        actions: <WorldStatusAction>[
          for (var i = 0; i < 5; i++)
            WorldStatusAction(label: 'زر $i', onTap: () => tapped++),
        ],
      ),
    );
    expect(find.text('7'), findsOneWidget);
    expect(find.text('تحت'), findsOneWidget);
    expect(find.textContaining('صف '), findsNWidgets(3));
    expect(find.textContaining('زر '), findsNWidgets(3));
    await t.tap(find.text('زر 0'));
    expect(tapped, 1);
  });

  testWidgets('pantry card: server numbers and rows; unknown actions dropped', (
    t,
  ) async {
    var opened = 0;
    ZadScreens.showAddPantrySheet = (_) async => opened++;
    await _pump(
      t,
      const PantryStatusCard(),
      // The headline is the pantry controller's count (the server's 4 is
      // only the gate): one source with the pantry headline and Home.
      pantry: PantryView(
        shortages: <Shortage>[
          for (var i = 0; i < 2; i++)
            Shortage(
              item: InventoryItem(
                id: 'i$i',
                userId: 'u',
                itemName: 'صنف $i',
                quantity: 1,
              ),
              reason: ShortageReason.runningLow,
            ),
          const Shortage(
            item: InventoryItem(
              id: 'x',
              userId: 'u',
              itemName: 'قديم',
              quantity: 1,
            ),
            reason: ShortageReason.expired,
          ),
        ],
      ),
      rpc: (fn, p) async => <String, dynamic>{
        'ok': true,
        'numbers': <String, dynamic>{
          'low_stock': <String, dynamic>{'value': 4, 'source': 's'},
          'runs_out_48h': <String, dynamic>{'value': 2, 'source': 's'},
        },
        'promise_48h': <dynamic>[
          <String, dynamic>{'id': 'a', 'name': 'حليب', 'days_left': 1},
        ],
        'items': <dynamic>[],
        'available_actions': <dynamic>[
          <String, dynamic>{'id': 'add_pantry_item', 'label': 'ضيف صنف'},
          <String, dynamic>{'id': 'from_the_future', 'label': 'مجهول'},
        ],
      },
    );
    expect(find.text('2'), findsOneWidget);
    expect(find.text('4'), findsNothing);
    expect(find.text('حليب'), findsOneWidget);
    expect(find.text('مجهول'), findsNothing);
    await t.tap(find.text('ضيف صنف'));
    expect(opened, 1);
  });

  testWidgets('pharmacy card renders nothing for a minor', (t) async {
    await _pump(
      t,
      const PharmacyStatusCard(),
      rpc: (fn, p) async => <String, dynamic>{
        'ok': false,
        'reason': 'minor_no_pharmacy',
      },
    );
    expect(find.byType(WorldStatusCard), findsNothing);
  });

  testWidgets('a failing RPC renders nothing and does not throw', (t) async {
    await _pump(
      t,
      const MoneyStatusCard(currency: 'ج.م'),
      rpc: (fn, p) async => throw Exception('boom'),
    );
    expect(find.byType(WorldStatusCard), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('money card leads with the money in hand and per-day', (t) async {
    await _pump(
      t,
      const MoneyStatusCard(currency: 'ج.م'),
      rpc: (fn, p) async => <String, dynamic>{
        'ok': true,
        'numbers': <String, dynamic>{
          'balance': <String, dynamic>{'value': 1500, 'source': 's'},
          'available': <String, dynamic>{'value': 900, 'source': 's'},
          'daily_allowance_left': <String, dynamic>{'value': 50, 'source': 's'},
        },
      },
    );
    expect(find.text('1,500 ج.م'), findsOneWidget);
    expect(find.textContaining('50'), findsWidgets);
  });

  testWidgets('money card says the budget state in words, not its code', (
    t,
  ) async {
    for (final (code, words) in <(String, String?)>[
      ('OVER', 'عدّيت الميزانية! حاول تقلل المصاريف'),
      ('DANGER', 'الصرف أسرع من الأيام'),
      ('SAFE', null),
    ]) {
      await _pump(
        t,
        MoneyStatusCard(key: ValueKey<String>(code), currency: 'ج.م'),
        rpc: (fn, p) async => <String, dynamic>{
          'ok': true,
          'numbers': <String, dynamic>{
            'balance': <String, dynamic>{'value': 10, 'source': 's'},
          },
          'threat': <String, dynamic>{'value': code, 'source': 's'},
        },
      );
      expect(find.byType(WorldStatusCard), findsOneWidget);
      expect(find.text(code), findsNothing);
      if (words != null) expect(find.text(words), findsOneWidget);
    }
  });

  testWidgets(
    'pharmacy card matches active local medicines over server total',
    (t) async {
      await _pump(
        t,
        const PharmacyStatusCard(),
        pharmacy: pc.PharmacyView(
          medicines: <Medicine>[
            for (var i = 0; i < 6; i++)
              Medicine(
                id: 'a$i',
                userId: 'u',
                name: 'دوا $i',
                remainingQuantity: 5,
              ),
            const Medicine(
              id: 'done1',
              userId: 'u',
              name: 'كورس خلص',
              remainingQuantity: 0,
              isRecurring: false,
            ),
          ],
        ),
        rpc: (fn, p) async => <String, dynamic>{
          'ok': true,
          'numbers': <String, dynamic>{
            'medicines_active': <String, dynamic>{'value': 8, 'source': 's'},
          },
        },
      );
      expect(find.text('6'), findsOneWidget);
      expect(find.text('8'), findsNothing);
    },
  );
}
