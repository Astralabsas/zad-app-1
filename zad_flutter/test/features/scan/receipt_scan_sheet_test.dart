// The sheet says what saving will do: for groceries, which lines go into the
// pantry, with a switch to keep them out; for anything else, the lines are for
// checking only.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/core/l10n/generated/zad_l10n_ar.dart';
import 'package:zad/features/scan/application/scan_controller.dart';
import 'package:zad/features/scan/presentation/receipt_mismatch.dart';
import 'package:zad/features/scan/presentation/receipt_scan_sheet.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/data/ad_reward_preview.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/pharmacy/domain/pharmacy_intake.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/domain/attempts_balance.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

import '../../support/quiet_household.dart';

class _MockClient extends Mock implements SupabaseClient;

class _MockFunctions extends Mock implements FunctionsClient;

class _Scan extends ScanController {
  new(this.initial);

  final ScanView initial;
  final List<String> calls = <String>[];

  @override
  ScanView build() => initial;

  @override
  void toggleItem(int index) {
    calls.add('toggle:$index');
    super.toggleItem(index);
  }

  @override
  void correct({
    double? total,
    String? category,
    ReceiptType? type,
    Wallet? paidWith,
  }) {
    if (paidWith != null) calls.add('paid:${paidWith.wireName}');
    super.correct(
      total: total,
      category: category,
      type: type,
      paidWith: paidWith,
    );
  }
}

ScannedReceipt _receipt(ReceiptType type) => ScannedReceipt(
  total: 80,
  category: 'البقالة',
  storeName: 'كازيون',
  type: type,
  items: const <ScannedReceiptItem>[
    ScannedReceiptItem(
      name: 'لبن',
      price: 30,
      quantity: 2,
      unit: 'لتر',
      category: 'ألبان',
    ),
    ScannedReceiptItem(
      name: 'عيش',
      price: 10,
      quantity: 1,
      unit: 'قطعة',
      category: 'مخبوزات',
    ),
  ],
);

void main() {
  late _Scan fake;

  testWidgets('a 503 from the reader says the server is not available', (
    tester,
  ) async {
    registerFallbackValue(HttpMethod.post);
    final client = _MockClient();
    final functions = _MockFunctions();
    when(() => client.functions).thenReturn(functions);
    when(
      () => functions.invoke(
        any(),
        body: any(named: 'body'),
        headers: any(named: 'headers'),
        method: any(named: 'method'),
      ),
    ).thenThrow(const FunctionException(status: 503, details: 'down'));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          signedInUserIdProvider.overrideWithValue(() => 'u'),
          receiptScannerProvider.overrideWithValue(
            SupabaseReceiptScanner(client),
          ),
          adsAllowedProvider.overrideWithValue(false),
          kidsModeActiveProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: const Scaffold(
            body: SingleChildScrollView(child: ReceiptScanSheet()),
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ReceiptScanSheet)),
    );
    await container
        .read(scanControllerProvider.notifier)
        .scanImage(Uint8List(1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(ZadL10nAr().edgeServerUnavailable), findsOneWidget);
    expect(find.text(ZadL10nAr().rscOfflineBody), findsNothing);
  });

  Future<void> pump(
    WidgetTester tester,
    ReceiptType type, {
    List<RestockProposal> pharmacy = const <RestockProposal>[],
    bool ads = false,
  }) async {
    fake = _Scan(
      ScanView(
        stage: ScanStage.ready,
        receipt: _receipt(type),
        pharmacy: pharmacy,
      ),
    );
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          scanControllerProvider.overrideWith(() => fake),
          // The sheet carries a native ad slot now; none here.
          adsAllowedProvider.overrideWithValue(ads),
          kidsModeActiveProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(child: ReceiptScanSheet()),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('the ad sits below every action, with clear space', (
    tester,
  ) async {
    await pump(tester, ReceiptType.grocery, ads: true);
    // This receipt's lines do not add up: the mismatch card asks which figure
    // is right, and the sheet's one retake button is the last action.
    expect(find.text('صوّر تاني'), findsOneWidget);
    expect(find.byType(ReceiptMismatchCard), findsOneWidget);
    final last = tester.getBottomLeft(
      find.widgetWithText(TextButton, 'صوّر تاني'),
    );
    final ad = find.byType(ZadNativeAd);
    expect(ad, findsOneWidget);
    expect(tester.getTopLeft(ad).dy, greaterThanOrEqualTo(last.dy));
    expect(tester.widget<ZadNativeAd>(ad).gap, greaterThanOrEqualTo(32));
  });

  testWidgets('a grocery receipt offers its lines to the pantry', (
    tester,
  ) async {
    await pump(tester, ReceiptType.grocery);

    expect(find.text('ضيف الأصناف للمخزن (2)'), findsOneWidget);
    expect(find.byType(Checkbox), findsNWidgets(2));
    expect(find.text('احفظ وضيف للمخزن'), findsOneWidget);

    // Below the category and the payment chips on a small phone.
    await tester.ensureVisible(find.byType(Checkbox).first);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(fake.calls, <String>['toggle:0']);
    expect(find.text('ضيف الأصناف للمخزن (1)'), findsOneWidget);
  });

  testWidgets('switching the pantry off says the save is money only', (
    tester,
  ) async {
    await pump(tester, ReceiptType.grocery);

    // Two switches: «اخصم المبلغ» first, the pantry's second.
    await tester.ensureVisible(find.byType(Switch).last);
    await tester.tap(find.byType(Switch).last);
    await tester.pump();
    expect(find.text('احفظ كمصروف'), findsOneWidget);
  });

  testWidgets('switching the deduction off says the save is stock only', (
    tester,
  ) async {
    await pump(tester, ReceiptType.grocery);

    await tester.ensureVisible(find.byType(Switch).first);
    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    expect(find.text('ضيف للمخزن بس'), findsOneWidget);
  });

  testWidgets('the sheet asks how it was paid when the receipt does not say', (
    tester,
  ) async {
    await pump(tester, ReceiptType.grocery);

    expect(find.text('اتدفعت إزاي؟ (الفاتورة مش مكتوب عليها)'), findsOneWidget);
    for (final (_, label) in receiptWallets(ZadL10nAr(), null)) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.ensureVisible(find.text('كاش'));
    await tester.tap(find.text('كاش'));
    await tester.pump();
    expect(fake.calls, contains('paid:cash'));
  });

  testWidgets('any other receipt shows its lines for checking only', (
    tester,
  ) async {
    await pump(tester, ReceiptType.general);

    expect(find.byType(Checkbox), findsNothing);
    expect(find.textContaining('للمراجعة بس'), findsOneWidget);
    expect(find.text('احفظ كمصروف'), findsOneWidget);
  });

  testWidgets('a pharmacy receipt says where each line goes, and how many', (
    tester,
  ) async {
    const concor = Medicine(id: 'm1', userId: 'u', name: 'كونكور 5');
    await pump(
      tester,
      ReceiptType.pharmacy,
      pharmacy: const <RestockProposal>[
        RestockProposal(
          line: PharmacyLine(name: 'كونكور 5 مجم 30 قرص', packs: 2),
          medicine: concor,
          count: 60,
          unit: 'قرص',
        ),
        RestockProposal(
          line: PharmacyLine(name: 'فيتامين د3', packs: 1),
          unit: 'قرص',
        ),
      ],
    );

    expect(find.text('ضيف الأدوية للصيدلية (2)'), findsOneWidget);
    expect(find.text('يزيد: كونكور 5'), findsOneWidget);
    expect(find.text('جديد في الصيدلية'), findsOneWidget);
    expect(find.text('+60 قرص'), findsOneWidget);
    // Not guessed: asked.
    expect(find.text('كام قرص؟'), findsOneWidget);
    expect(find.text('احفظ وضيف للصيدلية'), findsOneWidget);
    expect(find.textContaining('للمراجعة بس'), findsNothing);
  });

  testWidgets('out of attempts: the ad button under the server words', (
    tester,
  ) async {
    Future<void> failWith(int status) async {
      fake = _Scan(
        ScanView(
          stage: ScanStage.failed,
          error: FunctionsHttpException(
            status: status,
            details: const <String, dynamic>{'message': 'رصيدك خلص'},
          ),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            scanControllerProvider.overrideWith(() => fake),
            adsAllowedProvider.overrideWithValue(true),
            adKindPreviewProvider.overrideWith(
              (ref, kind) async =>
                  const AdRewardPreview(available: true, boxBonus: 1),
            ),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(child: ReceiptScanSheet()),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await failWith(402);
    expect(find.text('رصيدك خلص'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('watch-ad')), findsOneWidget);

    // Too fast (429): an ad does not help, so no button.
    await failWith(429);
    expect(find.text('رصيدك خلص'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('watch-ad')), findsNothing);
  });

  group('idle sheet empty free photos offer', () {
    Future<void> pumpIdle(
      WidgetTester tester, {
      required AttemptsBalance? balance,
      bool child = false,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            scanControllerProvider.overrideWith(() => _Scan(const ScanView())),
            sessionControllerProvider.overrideWith(_SignedInUser.new),
            isChildRoleProvider.overrideWithValue(child),
            kidsModeActiveProvider.overrideWithValue(false),
            attemptsBalanceProvider.overrideWith((_) async => balance),
            adKindPreviewProvider.overrideWith(
              (ref, kind) async =>
                  const AdRewardPreview(available: true, rewardImages: 1),
            ),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(child: ReceiptScanSheet()),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    AttemptsBalance free({required int imagesLeft}) => AttemptsBalance(
      tier: 'free',
      left: 20,
      perCycle: 30,
      nextRefillAt: DateTime.utc(2026, 12, 29),
      adsEnabled: true,
      imagesLeft: imagesLeft,
      imagesPerCycle: 2,
    );

    testWidgets('zero photos shows offer and keeps pick buttons usable', (
      tester,
    ) async {
      await pumpIdle(tester, balance: free(imagesLeft: 0));
      expect(
        find.byKey(const ValueKey<String>('empty-photos-offer')),
        findsOneWidget,
      );
      expect(find.byType(AdOrPremiumActions), findsOneWidget);
      final cam = tester.widget<FilledButton>(find.byType(FilledButton).first);
      expect(cam.onPressed, isNotNull);
    });

    testWidgets('one photo left, subscriber, and child account hide offer', (
      tester,
    ) async {
      await pumpIdle(tester, balance: free(imagesLeft: 1));
      expect(
        find.byKey(const ValueKey<String>('empty-photos-offer')),
        findsNothing,
      );

      await pumpIdle(
        tester,
        balance: AttemptsBalance(
          tier: 'plus',
          left: 500,
          perCycle: 6000,
          nextRefillAt: DateTime.utc(2027, 2, 15),
          adsEnabled: false,
        ),
      );
      expect(
        find.byKey(const ValueKey<String>('empty-photos-offer')),
        findsNothing,
      );

      await pumpIdle(tester, balance: free(imagesLeft: 0), child: true);
      expect(
        find.byKey(const ValueKey<String>('empty-photos-offer')),
        findsNothing,
      );
    });
  });
}

class _SignedInUser extends SessionController {
  @override
  String? build() => 'user-1';
}
