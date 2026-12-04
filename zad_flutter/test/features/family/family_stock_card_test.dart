// E26d: the father's stock card and the far member's card draw only what the
// server sent: real empty state, locked parts say «needs consent» (never
// «none»), nothing for a minor, and both fit 360x640 with large text.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/data/family_shares_remote.dart';
import 'package:zad/shared/family/domain/family_share.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/presentation/family_stock_card.dart';

import '../../support/fonts.dart';

final DateTime _now = DateTime.utc(2026, 12, 2, 12);

final Map<String, Object?> _roster = <String, Object?>{
  'ok': true,
  'members': <Object?>[
    <String, Object?>{
      'id': 'm1',
      'user_id': 'u1',
      'name': 'بابا',
      'is_me': true,
    },
    <String, Object?>{'id': 'm2', 'user_id': 'u2', 'name': 'سارة'},
  ],
};

Map<String, Object?> _stock({int items = 12}) => <String, Object?>{
  'ok': true,
  'view': 'family_stock',
  'items': items,
  'low': items == 0 ? 0 : 3,
  'out': items == 0 ? 0 : 1,
  'expiring_7d': items == 0 ? 0 : 2,
  'low_items': items == 0
      ? <Object?>[]
      : <Object?>[
          <String, Object?>{'name': 'رز', 'quantity': 1, 'owner_id': 'u1'},
        ],
  'members': items == 0
      ? <Object?>[]
      : <Object?>[
          <String, Object?>{
            'user_id': 'u1',
            'is_me': true,
            'items': 7,
            'low': 2,
          },
          <String, Object?>{
            'user_id': 'u2',
            'is_me': false,
            'items': 5,
            'low': 1,
          },
        ],
};

Map<String, Object?> _remote({
  List<String> sections = const <String>['stock', 'medicines', 'spending'],
  List<String> locked = const <String>[],
  List<String> askable = const <String>[],
  List<String> pending = const <String>[],
  String kind = 'adult',
  bool remote = true,
  int items = 4,
}) => <String, Object?>{
  'ok': true,
  'view': 'remote_member',
  'kind': kind,
  'remote': remote,
  'askable': askable,
  'pending': pending,
  'sections': sections,
  'locked': locked,
  'currency': 'CAD',
  'stock': <String, Object?>{
    'items': items,
    'low': 1,
    'low_items': <Object?>[
      <String, Object?>{'name': 'لبن', 'quantity': 0},
    ],
  },
  'medicines': sections.contains('medicines')
      ? <String, Object?>{'active': 2, 'low': 1, 'missed_7d': 3}
      : null,
  'spending': sections.contains('spending')
      ? <String, Object?>{
          'spent_30d': 1500,
          'top': <Object?>[
            <String, Object?>{'category': 'أكل', 'amount': 900},
          ],
        }
      : null,
};

class _FakeShares implements FamilySharesRemote {
  final List<Set<FamilyShareScope>> asked = <Set<FamilyShareScope>>[];
  final List<String> owners = <String>[];

  @override
  Future<({int requested, String? status})> request(
    String ownerId,
    Set<FamilyShareScope> scopes,
  ) async {
    owners.add(ownerId);
    asked.add(scopes);
    return (requested: scopes.length, status: 'pending');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  final shares = _FakeShares();
  Future<void> pump(
    WidgetTester tester,
    Widget card,
    Map<String, Object?> Function(String fn) answer,
  ) async {
    await loadZadFonts();
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          nowProvider.overrideWithValue(() => _now),
          worldRpcProvider.overrideWithValue((fn, p) async => answer(fn)),
          familySharesRemoteProvider.overrideWithValue(shares),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: const TextScaler.linear(1.3),
            ),
            child: app!,
          ),
          home: Scaffold(body: SingleChildScrollView(child: card)),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('stock card: the home as one — counts and low items, no split', (
    t,
  ) async {
    await pump(
      t,
      const FamilyStockCard(),
      (fn) => fn == 'zad_view_family_stock' ? _stock() : _roster,
    );
    expect(find.byKey(const ValueKey<String>('family-stock')), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('رز: باقي 1'), findsOneWidget);
    expect(find.text('سارة'), findsNothing);
    expect(find.text('عند مين'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('stock card: a real empty state', (t) async {
    await pump(
      t,
      const FamilyStockCard(),
      (fn) => fn == 'zad_view_family_stock' ? _stock(items: 0) : _roster,
    );
    expect(
      find.byKey(const ValueKey<String>('family-stock-empty')),
      findsOneWidget,
    );
  });

  testWidgets('stock card: nothing for a minor (ok false)', (t) async {
    await pump(
      t,
      const FamilyStockCard(),
      (_) => <String, Object?>{'ok': false, 'reason': 'minor_no_access'},
    );
    expect(find.byKey(const ValueKey<String>('family-stock')), findsNothing);
  });

  testWidgets('remote card: all three parts', (t) async {
    await pump(t, const RemoteMemberCard(userId: 'u2'), (_) => _remote());
    expect(find.byKey(const ValueKey<String>('remote-member')), findsOneWidget);
    expect(find.textContaining('1,500 CAD'), findsOneWidget);
    expect(find.textContaining('3 جرعة'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('remote card: locked parts say they wait, not «none»', (t) async {
    await pump(
      t,
      const RemoteMemberCard(userId: 'u2'),
      (_) => _remote(
        sections: <String>['stock'],
        locked: <String>['medicines', 'spending'],
      ),
    );
    expect(find.textContaining('موافقته'), findsNWidgets(2));
    expect(find.textContaining('CAD'), findsNothing);
  });

  testWidgets('remote card: empty stock and no answer', (t) async {
    await pump(
      t,
      const RemoteMemberCard(userId: 'u2'),
      (_) => _remote(items: 0),
    );
    expect(find.text('مفيش أصناف مسجلة عنده لسه.'), findsOneWidget);
    await pump(
      t,
      const RemoteMemberCard(userId: 'u2'),
      (_) => <String, Object?>{'ok': false},
    );
    expect(find.byKey(const ValueKey<String>('remote-member')), findsNothing);
  });

  testWidgets('remote card: the away tag, and nothing for a member not away', (
    t,
  ) async {
    await pump(t, const RemoteMemberCard(userId: 'u2'), (_) => _remote());
    expect(find.byKey(const ValueKey<String>('remote-badge')), findsOneWidget);
    expect(find.text('بعيد'), findsOneWidget);
    await pump(
      t,
      const RemoteMemberCard(userId: 'u2'),
      (_) => _remote(remote: false),
    );
    expect(find.byKey(const ValueKey<String>('remote-member')), findsNothing);
  });

  testWidgets('remote card: ask permission sends the locked parts', (t) async {
    shares.asked.clear();
    await pump(
      t,
      const RemoteMemberCard(userId: 'u2'),
      (_) => _remote(
        sections: <String>['stock'],
        locked: <String>['medicines', 'spending'],
        askable: <String>['medicines', 'spending'],
      ),
    );
    final ask = find.byKey(const ValueKey<String>('remote-ask'));
    expect(ask, findsOneWidget);
    expect(t.getSize(ask).height, greaterThanOrEqualTo(44));
    await t.ensureVisible(ask);
    await t.tap(ask);
    await t.pump();
    expect(shares.owners, <String>['u2']);
    expect(shares.asked.single, <FamilyShareScope>{
      FamilyShareScope.medicines,
      FamilyShareScope.spending,
    });
    expect(t.takeException(), isNull);
  });

  testWidgets('remote card: pending says so, a child has no ask button', (
    t,
  ) async {
    await pump(
      t,
      const RemoteMemberCard(userId: 'u2'),
      (_) => _remote(
        sections: <String>['stock'],
        locked: <String>['spending'],
        pending: <String>['spending'],
      ),
    );
    expect(
      find.byKey(const ValueKey<String>('remote-ask-pending')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('remote-ask')), findsNothing);
    await pump(
      t,
      const RemoteMemberCard(userId: 'u2'),
      (_) => _remote(
        kind: 'child',
        sections: <String>['stock'],
        locked: <String>['medicines'],
      ),
    );
    expect(find.byKey(const ValueKey<String>('remote-ask')), findsNothing);
  });
}
