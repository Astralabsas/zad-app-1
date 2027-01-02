// «عرّفني بنفسك» on home: the button opens the profile sheet pre-filled with
// the sign-up name and saves what the sheet returns; «لاحقاً» hides the card
// for good on this device.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/who_are_you_card.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/data/memory_repository.dart';
import 'package:zad/shared/brain/domain/customer_profile.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/profile/application/profile_controller.dart';

import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

final ZadL10n _l = lookupZadL10n(const Locale('ar'));

/// Records what the card saves; no profile yet, so the card shows.
class _Memory extends MemoryController {
  final List<CustomerProfile> saved = <CustomerProfile>[];

  @override
  MemoryView build() =>
      const MemoryView(snapshot: MemorySnapshot(), hasFetched: true);

  @override
  Future<MemoryWriteFailure?> saveProfile(CustomerProfile profile) async {
    saved.add(profile);
    return null;
  }
}

class _Profile extends ProfileController {
  @override
  ProfileView build() => const ProfileView(name: 'سارة');
}

void main() {
  late Box<String> device;
  late _Memory memory;
  late ZadLocalStore store;
  late List<Override> overrides;

  setUp(() async {
    Hive.init('unused');
    Future<Box<String>> open(String name) =>
        Hive.openBox<String>(name, bytes: Uint8List(0));
    device = await open('device');
    store = ZadLocalStore(
      outbox: await open('outbox'),
      transactions: await open('transactions'),
      documents: await open('documents'),
      chat: await open('chat'),
      inventory: await open('inventory'),
      shopping: await open('shopping'),
      pharmacy: await open('pharmacy'),
      subscriptions: await open('subscriptions'),
      device: device,
    );
    overrides = <Override>[
      localStoreProvider.overrideWithValue(store),
      supabaseClientProvider.overrideWithValue(quietSupabase),
      memoryControllerProvider.overrideWith(() => memory = _Memory()),
      profileControllerProvider.overrideWith(_Profile.new),
    ];
  });

  tearDown(() async {
    ZadScreens.showProfileSheet = (_, _) async => null;
    await Hive.close();
  });

  testWidgets('عرّفني opens the sheet with the sign-up name and saves its '
      'result', (tester) async {
    CustomerProfile? offered;
    ZadScreens.showProfileSheet = (_, current) async {
      offered = current;
      return const CustomerProfile(preferredName: 'نور', gender: 'female');
    };
    await pumpTapApp(
      tester,
      const Scaffold(body: WhoAreYouCard()),
      overrides: overrides,
    );
    await tester.tap(find.widgetWithText(FilledButton, _l.whoGo));
    await tester.pumpAndSettle();

    expect(offered?.preferredName, 'سارة');
    expect(memory.saved.single.preferredName, 'نور');
  });

  testWidgets('closing the sheet without a result saves nothing', (
    tester,
  ) async {
    ZadScreens.showProfileSheet = (_, _) async => null;
    await pumpTapApp(
      tester,
      const Scaffold(body: WhoAreYouCard()),
      overrides: overrides,
    );
    await tester.tap(find.widgetWithText(FilledButton, _l.whoGo));
    await tester.pumpAndSettle();

    expect(memory.saved, isEmpty);
    expect(find.text(_l.whoTitle), findsOneWidget);
  });

  testWidgets('لاحقاً hides the card and keeps it hidden after a restart', (
    tester,
  ) async {
    await pumpTapApp(
      tester,
      const Scaffold(body: WhoAreYouCard()),
      overrides: overrides,
    );
    await tester.tap(find.widgetWithText(TextButton, _l.commonLater));
    await tester.pumpAndSettle();

    expect(find.text(_l.whoTitle), findsNothing);
    expect(device.get('who_are_you_card_dismissed'), 'true');

    await tester.pumpWidget(const SizedBox());
    await pumpTapApp(
      tester,
      const Scaffold(body: WhoAreYouCard()),
      overrides: overrides,
    );
    expect(find.text(_l.whoTitle), findsNothing);
    expect(memory.saved, isEmpty);
  });
}
