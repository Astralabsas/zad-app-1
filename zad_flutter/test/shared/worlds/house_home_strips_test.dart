// The home and household strips render what zad_view_home / zad_view_house
// say, and nothing when the RPC fails.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/shortage.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/presentation/house_home_strips.dart';

import '../../support/quiet_household.dart';

Future<void> _pump(
  WidgetTester t,
  Widget child,
  WorldRpc rpc, {
  PantryView pantry = const PantryView(),
}) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        worldRpcProvider.overrideWithValue(rpc),
        nowProvider.overrideWithValue(DateTime.now),
        pantryControllerProvider.overrideWith(() => QuietPantry(pantry)),
      ],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Scaffold(body: child),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Map<String, Object?> _n(num v) => <String, Object?>{'value': v, 'source': 's'};

void main() {
  testWidgets('home strip shows the server threat and next appointment', (
    t,
  ) async {
    await _pump(t, const HomeViewStrip(), (fn, _) async {
      expect(fn, 'zad_view_home');
      return <String, Object?>{
        'ok': true,
        'numbers': <String, Object?>{'available': _n(10)},
        'threat': <String, Object?>{'value': 'الفلوس مش هتكفي', 'source': 's'},
        'next_appointment': <String, Object?>{
          'title': 'دكتور',
          'starts_at': '2026-12-01T10:00:00Z',
        },
        'available_actions': <Object?>[],
      };
    });
    expect(find.text('الفلوس مش هتكفي'), findsOneWidget);
    expect(find.textContaining('دكتور'), findsOneWidget);
  });

  testWidgets('house strip shows pantry low stock and numbered expiry', (
    t,
  ) async {
    await _pump(
      t,
      const HouseViewStrip(),
      (fn, _) async {
        expect(fn, 'zad_view_house');
        return <String, Object?>{
          'ok': true,
          'numbers': <String, Object?>{
            'low_stock': _n(15),
            'expiring_7d': _n(1),
          },
          'available_actions': <Object?>[],
        };
      },
      pantry: PantryView(
        shortages: <Shortage>[
          for (var i = 0; i < 3; i++)
            Shortage(
              item: InventoryItem(
                id: 'i$i',
                userId: 'u',
                itemName: 'صنف $i',
                quantity: 1,
              ),
              reason: ShortageReason.runningLow,
            ),
        ],
      ),
    );
    expect(find.byKey(const Key('house-view-strip')), findsOneWidget);
    expect(find.textContaining('3'), findsWidgets);
    expect(find.textContaining('15'), findsNothing);
    expect(find.text('1 حاجة قربت صلاحيتها الأسبوع ده'), findsOneWidget);
  });

  testWidgets('house strip hides low stock when pantry runningLow is zero', (
    t,
  ) async {
    await _pump(t, const HouseViewStrip(), (fn, _) async {
      return <String, Object?>{
        'ok': true,
        'numbers': <String, Object?>{
          'low_stock': _n(15),
          'expiring_7d': _n(2),
        },
        'available_actions': <Object?>[],
      };
    });
    expect(find.textContaining('قربت تخلص'), findsNothing);
    expect(find.text('2 حاجتين قربت صلاحيتهم الأسبوع ده'), findsOneWidget);
  });

  testWidgets('both strips render nothing when the RPC fails', (t) async {
    await _pump(
      t,
      const Column(children: <Widget>[HomeViewStrip(), HouseViewStrip()]),
      (fn, _) async => throw StateError('down'),
    );
    expect(find.byType(Chip), findsNothing);
  });
}
