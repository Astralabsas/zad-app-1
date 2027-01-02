// «أسبوعي مع زاد»: the share button hands the system a PNG of the card, named
// zad_week.png, with the card's title as its text.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/budget/presentation/week_card.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

final DateTime _now = DateTime.utc(2026, 9, 25, 10);

class _Txns extends TransactionsController {
  @override
  TransactionsView build() => TransactionsView(
    rows: <ZadTransaction>[
      // This week's spending, with a category; last week's is the comparison.
      ZadTransaction.fromJson(<String, dynamic>{
        'id': 'a',
        'user_id': 'u',
        'amount': 500,
        'title': 'سوبرماركت',
        'created_at': '2026-09-23T10:00:00Z',
        'txn_kind': 'expense',
        'is_expense': true,
        'category': 'البقالة',
      }),
      ZadTransaction.fromJson(<String, dynamic>{
        'id': 'b',
        'user_id': 'u',
        'amount': 250,
        'title': 'قهوة',
        'created_at': '2026-09-15T10:00:00Z',
        'txn_kind': 'expense',
        'is_expense': true,
        'category': 'مشروبات',
      }),
    ],
  );

  @override
  Future<void> refresh({bool force = false}) async {}
}

/// Real time for the picture to rasterise and the share to be staged.
Future<void> _waitFor(WidgetTester tester, bool Function() done) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 500 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  });
  await tester.pump();
}

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUpAll(() async {
    await initializeDateFormatting('ar');
    await loadZadFonts();
  });

  // Opened here, not inside testWidgets: a Hive write under the fake clock
  // never completes.
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_week_card_hive');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  testWidgets('share sends the card picture with its title', (tester) async {
    final l = lookupZadL10n(const Locale('ar'));
    final tmp = Directory.systemTemp.createTempSync('zad_week_card_test');
    addTearDown(() => tmp.deleteSync(recursive: true));

    final shared = <Map<Object?, Object?>>[];
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(share, (call) async {
        shared.add(call.arguments as Map<Object?, Object?>);
        return null;
      })
      ..setMockMethodCallHandler(
        paths,
        (call) async =>
            call.method == 'getTemporaryDirectory' ? tmp.path : null,
      );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(share, null)
        ..setMockMethodCallHandler(paths, null);
    });

    await pumpTapApp(
      tester,
      const Scaffold(body: WeekCard()),
      overrides: [
        ...quietHouseholdOverrides,
        localStoreProvider.overrideWithValue(store),
        nowProvider.overrideWithValue(() => _now),
        transactionsControllerProvider.overrideWith(_Txns.new),
      ],
    );
    expect(find.text(l.weekShare), findsOneWidget);

    // The picture is rasterised on the real event loop, so the tap runs there.
    await tester.runAsync(
      () => tester.tap(find.byKey(const ValueKey<String>('week-share'))),
    );
    await _waitFor(tester, () => shared.isNotEmpty);

    expect(shared, hasLength(1));
    final params = shared.single;
    expect(params['text'], l.weekCardTitle);
    final files = params['paths']! as List<Object?>;
    expect(files, hasLength(1));
    final path = files.single! as String;
    expect(path, endsWith('zad_week.png'));
    expect(params['mimeTypes'], <String>['image/png']);
    final bytes = File(path).readAsBytesSync();
    expect(bytes.sublist(1, 4), 'PNG'.codeUnits);
  });
}
