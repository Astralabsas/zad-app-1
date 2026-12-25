// The savings page is a family world: its header (title) and both cards show.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/savings/presentation/family_savings_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';

import '../../support/ad_slot.dart';
import '../../support/quiet_household.dart';

class _InFamily extends FamilyController {
  @override
  FamilyView build() => const FamilyView(
    status: InFamily(
      Family(id: 'f1', inviteCode: 'X', members: <FamilyMember>[]),
    ),
    userId: 'u1',
  );

  @override
  Future<void> refresh() async {}
}

void main() {
  late Directory dir;
  late Box<String> box;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_savings_world');
    Hive.init(dir.path);
    box = await Hive.openBox<String>('b');
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  for (final allowed in <bool>[true, false]) {
    testWidgets('header, cards, one ad slot (ads: $allowed)', (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...quietOrbOverrides,
            adsAllowedProvider.overrideWithValue(allowed),
            supabaseClientProvider.overrideWithValue(quietSupabase),
            familyControllerProvider.overrideWith(_InFamily.new),
            localStoreProvider.overrideWithValue(
              ZadLocalStore(
                outbox: box,
                transactions: box,
                documents: box,
                chat: box,
                inventory: box,
                shopping: box,
                pharmacy: box,
                subscriptions: box,
                device: box,
              ),
            ),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            locale: const Locale('ar'),
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            home: const FamilySavingsScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(ZadWorldScaffold), findsOneWidget);
      expect(find.text('صناديق التجميع'), findsOneWidget);
      expect(find.byType(SinkingFundsCard), findsOneWidget);
      expect(find.byType(FinancialChallengesCard), findsOneWidget);
      expectOneAdSlot(allowed: allowed);
    });
  }
}
