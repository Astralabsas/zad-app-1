// «نظرة سريعة» (5.13): the head sees three rows with the right dot colours;
// anyone else sees nothing.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/home_glance_card.dart';
import 'package:zad/shared/worlds/application/family_stock_views.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/domain/family_stock.dart';

Color _dot(WidgetTester t, String id) {
  final box = t.widget<Container>(
    find.byKey(ValueKey<String>('glance-dot-$id')),
  );
  return (box.decoration! as BoxDecoration).color!;
}

void main() {
  Future<void> pump(WidgetTester t, {required bool parent}) async {
    final overrides = <Override>[
      homeIsParentProvider.overrideWithValue(parent),
      familyMoneyViewProvider.overrideWith(
        (ref) async =>
            (available: -50.0, balance: -40.0, reserved: 10.0, currency: 'ج.م'),
      ),
      familyRosterProvider.overrideWith(
        (ref) async => const FamilyRoster(<RosterMember>[
          RosterMember(
            id: 'a',
            userId: 'u',
            name: 'x',
            isMe: true,
            kind: 'adult',
            role: 'admin',
            missedDoses: 0,
          ),
        ]),
      ),
      familyStockProvider.overrideWith(
        (ref) async => const FamilyStock(
          items: 20,
          low: 2,
          out: 0,
          expiring: 0,
          lowItems: <StockLowItem>[],
          members: <StockMemberShare>[],
        ),
      ),
    ];
    await t.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(body: HomeGlanceCard()),
        ),
      ),
    );
    await t.pump();
    await t.pump();
  }

  testWidgets('the head sees red money, green health, yellow house', (t) async {
    await pump(t, parent: true);
    expect(_dot(t, 'money'), ZadColors.terracottaRust);
    expect(_dot(t, 'health'), ZadColors.green600);
    expect(_dot(t, 'house'), ZadColors.mustardOchre);
  });

  testWidgets('a child or member sees no card', (t) async {
    await pump(t, parent: false);
    expect(find.byKey(const ValueKey<String>('home-glance')), findsNothing);
  });
}
