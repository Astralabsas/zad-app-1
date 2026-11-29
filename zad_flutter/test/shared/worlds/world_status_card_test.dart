// WorldStatusCard draws what it is given; the per-world cards read the
// server's answer and render nothing when there is none.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/presentation/world_status_card.dart';
import 'package:zad/shared/worlds/presentation/world_status_cards.dart';

Future<void> _pump(WidgetTester tester, Widget child, {WorldRpc? rpc}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (rpc != null) worldRpcProvider.overrideWithValue(rpc),
        nowProvider.overrideWithValue(DateTime.now),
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
    expect(find.text('4'), findsOneWidget);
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

  testWidgets('money card shows the server available and per-day', (t) async {
    await _pump(
      t,
      const MoneyStatusCard(currency: 'ج.م'),
      rpc: (fn, p) async => <String, dynamic>{
        'ok': true,
        'numbers': <String, dynamic>{
          'available': <String, dynamic>{'value': 1500, 'source': 's'},
          'daily_allowance_left': <String, dynamic>{'value': 50, 'source': 's'},
        },
      },
    );
    expect(find.text('1,500 ج.م'), findsOneWidget);
    expect(find.textContaining('50'), findsWidgets);
  });

  testWidgets('home card: server numbers, threat, next appointment', (t) async {
    await _pump(
      t,
      const HomeStatusCard(),
      rpc: (fn, p) async {
        expect(fn, 'zad_view_home');
        return <String, dynamic>{
          'ok': true,
          'numbers': <String, dynamic>{
            'low_stock': <String, dynamic>{'value': 3, 'source': 's'},
            'goals_active': <String, dynamic>{'value': 2, 'source': 's'},
          },
          'threat': <String, dynamic>{
            'value': 'الميزانية قربت تخلص',
            'source': 's',
          },
          'next_appointment': <String, dynamic>{
            'title': 'دكتور',
            'starts_at': '2026-12-01T10:00:00Z',
          },
          'available_actions': <dynamic>[],
        };
      },
    );
    expect(find.text('3'), findsOneWidget);
    expect(find.text('الميزانية قربت تخلص'), findsOneWidget);
    expect(find.textContaining('دكتور'), findsOneWidget);
  });

  testWidgets('house card: inventory headline; failing RPC renders nothing', (
    t,
  ) async {
    await _pump(
      t,
      const HouseStatusCard(),
      rpc: (fn, p) async => <String, dynamic>{
        'ok': true,
        'numbers': <String, dynamic>{
          'inventory_items': <String, dynamic>{'value': 12, 'source': 's'},
          'medicines_active': <String, dynamic>{'value': 2, 'source': 's'},
        },
      },
    );
    expect(find.text('12'), findsOneWidget);
    await _pump(
      t,
      const HouseStatusCard(),
      rpc: (fn, p) async => throw Exception('boom'),
    );
    expect(find.byType(WorldStatusCard), findsNothing);
  });
}
