// The proposals page is a notifications world: header, content, and the
// pull-to-refresh still reaches the controller.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/proposals/presentation/proposals_screen.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/proposals/application/proposals_controller.dart';
import 'package:zad/shared/proposals/domain/transaction_proposal.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';

import '../../support/quiet_household.dart';

int _refreshes = 0;
bool _empty = false;

class _Proposals extends ProposalsController {
  @override
  ProposalsView build() => ProposalsView(
    rows: _empty
        ? const <TransactionProposal>[]
        : <TransactionProposal>[
            TransactionProposal.fromJson(<String, dynamic>{
              'id': 'p1',
              'amount': 125.5,
              'title': 'مشتريات',
              'status': 'awaiting_confirmation',
              'created_at': '2026-09-20T09:00:00Z',
              'expires_at': '2026-09-27T09:00:00Z',
              'txn_kind': 'expense',
            }),
          ],
  );

  @override
  Future<void> refresh({bool force = false}) async {
    _refreshes++;
  }
}

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUp(() async {
    _refreshes = 0;
    _empty = false;
    dir = await Directory.systemTemp.createTemp('zad_proposals_world');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final overrides = <Override>[
      proposalsControllerProvider.overrideWith(_Proposals.new),
      ...quietOrbOverrides,
      supabaseClientProvider.overrideWithValue(quietSupabase),
      localStoreProvider.overrideWithValue(store),
      kidsModeActiveProvider.overrideWithValue(false),
      nowProvider.overrideWithValue(() => DateTime.utc(2026, 9, 21)),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: const MaterialApp(
          locale: Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Scaffold(body: ProposalsScreen()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('shows the world header and the proposal card', (tester) async {
    await pump(tester);
    expect(find.byType(ZadWorldScaffold), findsOneWidget);
    expect(find.text('محتاجة تأكيدك'), findsOneWidget);
    expect(find.byType(ProposalCard), findsOneWidget);
  });

  testWidgets('pull to refresh still reaches the controller', (tester) async {
    await pump(tester);
    final before = _refreshes;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(_refreshes, greaterThan(before));
  });

  testWidgets('empty list still pulls to refresh', (tester) async {
    _empty = true;
    await pump(tester);
    expect(find.byType(ZadWorldScaffold), findsOneWidget);
    final before = _refreshes;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(_refreshes, greaterThan(before));
  });
}
