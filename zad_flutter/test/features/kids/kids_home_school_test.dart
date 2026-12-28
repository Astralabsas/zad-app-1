// The child's home shows today's lessons exactly as `zad_view_kid_home`
// answered (U2): the screen draws, it does not decide.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/kids/presentation/kids_home.dart';
import 'package:zad/features/kids/presentation/kids_shell.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _KidFamily extends FamilyController {
  @override
  FamilyView build() => const FamilyView(
    status: InFamily(
      Family(
        id: 'f1',
        inviteCode: 'ZAD-AAAA',
        members: <FamilyMember>[
          FamilyMember(
            id: 'm-kid',
            userId: 'kid',
            role: FamilyRole.child,
            alias: 'يويو',
          ),
        ],
      ),
    ),
    userId: 'kid',
  );

  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  @override
  FamilyLifeView build() => const FamilyLifeView(
    isLoading: false,
    schoolToday: <SchoolSlot>[
      SchoolSlot(
        id: 's1',
        weekday: 1,
        startsAt: '08:00',
        endsAt: '08:45',
        subject: 'رياضيات',
        room: 'قاعة 3',
      ),
    ],
  );

  @override
  Future<void> refresh() async {}
}

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_kids_school');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  testWidgets('a child home lists the lessons of today', (tester) async {
    await tester.runAsync(loadZadFonts);
    await tester.binding.setSurfaceSize(const Size(412, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          familyControllerProvider.overrideWith(_KidFamily.new),
          familyLifeControllerProvider.overrideWith(_Life.new),
          affiliateProductsProvider.overrideWith(
            (ref) async => kDefaultAffiliateProducts,
          ),
        ],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: KidsHome(onOpenFamily: () {})),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('رياضيات · قاعة 3'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
  });

  testWidgets('open chat in kids shell opens family chat, not family tab', (
    tester,
  ) async {
    var openedChat = 0;
    ZadScreens.showFamilyChat = (_) async => openedChat++;
    ZadSlots.familyScreen = ({key, showFinancials = true, initialTab = 0}) =>
        const SizedBox(key: ValueKey<String>('kids-family-tab'));

    await tester.runAsync(loadZadFonts);
    await tester.binding.setSurfaceSize(const Size(412, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          familyControllerProvider.overrideWith(_KidFamily.new),
          familyLifeControllerProvider.overrideWith(_Life.new),
          affiliateProductsProvider.overrideWith(
            (ref) async => kDefaultAffiliateProducts,
          ),
        ],
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: KidsShell(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('فتح الشات'));
    await tester.pumpAndSettle();

    expect(openedChat, 1);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
  });
}
