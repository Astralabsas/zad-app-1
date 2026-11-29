// «متجري» on home: category chips that open the tagged store search.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/home/presentation/home_store_chips.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

import '../../support/quiet_household.dart';

void main() {
  Future<List<String>> pump(
    WidgetTester tester, {
    bool kids = false,
    bool openOk = true,
  }) async {
    final opened = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietHouseholdOverrides.skip(1),
          accountCountryProvider.overrideWithValue('EG'),
          kidsModeActiveProvider.overrideWithValue(kids),
          storeLinkOpenerProvider.overrideWithValue((url) async {
            opened.add(url);
            return openOk;
          }),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: HomeStoreChips()),
          ),
        ),
      ),
    );
    return opened;
  }

  testWidgets('shows title, chips and the disclosure', (tester) async {
    await pump(tester);
    expect(find.text('متجري'), findsOneWidget);
    expect(find.text('ملابس'), findsOneWidget);
    expect(find.text('أدوات بيت'), findsOneWidget);
    expect(find.textContaining('روابط تابعة'), findsOneWidget);
  });

  testWidgets('a chip opens the tagged search in the account store', (
    tester,
  ) async {
    final opened = await pump(tester);
    await tester.tap(find.text('ملابس'));
    await tester.pump();
    expect(opened, hasLength(1));
    expect(opened.single, startsWith('https://www.amazon.eg/s?k='));
    expect(opened.single, endsWith('&tag=zad04-21'));
  });

  testWidgets('a chip is at least 44dp tall', (tester) async {
    await pump(tester);
    final size = tester.getSize(find.byType(ActionChip).first);
    expect(size.height, greaterThanOrEqualTo(44));
  });

  testWidgets('offline: a failed open says so instead of failing silently', (
    tester,
  ) async {
    await pump(tester, openOk: false);
    await tester.tap(find.text('ملابس'));
    await tester.pump();
    expect(find.textContaining('مقدرناش نفتح'), findsOneWidget);
  });

  testWidgets('hidden in kids mode', (tester) async {
    await pump(tester, kids: true);
    expect(find.text('متجري'), findsNothing);
    expect(find.byType(ActionChip), findsNothing);
  });
}
