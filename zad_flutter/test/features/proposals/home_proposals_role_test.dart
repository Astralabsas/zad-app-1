// «عمليات بنكية بانتظارك» on Home is for adults: a child account never sees it.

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
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/proposals/application/proposals_controller.dart';
import 'package:zad/shared/proposals/domain/transaction_proposal.dart';

import '../../support/quiet_household.dart';

class _Family extends FamilyController {
  new(this.role);
  final FamilyRole role;
  @override
  FamilyView build() => FamilyView(
    status: InFamily(
      Family(
        id: 'f',
        inviteCode: 'X',
        members: <FamilyMember>[
          FamilyMember(id: 'm', userId: 'me', role: role, alias: 'أنا'),
        ],
      ),
    ),
    userId: 'me',
  );
  @override
  Future<void> refresh() async {}
}

class _Proposals extends ProposalsController {
  @override
  ProposalsView build() => ProposalsView(
    rows: <TransactionProposal>[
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
}

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_home_proposals');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(WidgetTester tester, FamilyRole role) {
    final overrides = <Override>[
      familyControllerProvider.overrideWith(() => _Family(role)),
      proposalsControllerProvider.overrideWith(_Proposals.new),
      ...quietOrbOverrides,
      supabaseClientProvider.overrideWithValue(quietSupabase),
      localStoreProvider.overrideWithValue(store),
      kidsModeActiveProvider.overrideWithValue(false),
      nowProvider.overrideWithValue(() => DateTime.utc(2026, 9, 21)),
    ];
    return tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: const MaterialApp(
          locale: Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Scaffold(
            body: SingleChildScrollView(child: HomeProposalsSection()),
          ),
        ),
      ),
    );
  }

  testWidgets('an adult sees the bank section', (tester) async {
    await pump(tester, FamilyRole.member);
    expect(find.text('عمليات بنكية بانتظارك'), findsOneWidget);
  });

  testWidgets('a child sees nothing', (tester) async {
    await pump(tester, FamilyRole.child);
    expect(find.text('عمليات بنكية بانتظارك'), findsNothing);
  });
}
