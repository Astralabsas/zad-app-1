// End-to-end checks for taking a receipt photo when free daily photos are used
// up: keeping the photo across the ad, analysing the same photo without
// retaking, ad closed/unavailable handling, backgrounding during the ad,
// double-tap protection, no duplicate save on retry, and child/tap ad rules.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/scan/application/camera_actions.dart';
import 'package:zad/features/scan/application/receipt_purchase.dart';
import 'package:zad/features/scan/application/scan_controller.dart';
import 'package:zad/features/scan/presentation/camera_screen.dart';
import 'package:zad/features/scan/presentation/receipt_scan_sheet.dart';
import 'package:zad/shared/ads/data/ad_reward_preview.dart';
import 'package:zad/shared/ads/data/rewarded_ads.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/budget/data/budget_repository.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/purchases/data/purchases_repository.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/domain/attempts_balance.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_sheet.dart';
import 'package:zad/shared/scan/data/barcode_reader.dart';
import 'package:zad/shared/scan/data/receipt_bank_door.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/bank_twin.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';
import 'package:zad/shared/settings/data/settings_repository.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/transactions/data/transactions_remote.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';

import '../../support/fake_purchases.dart';
import '../../support/fake_receipt_bank_door.dart';
import '../../support/quiet_household.dart';

/// A real 1x1 PNG so `Image.memory` renders without error.
final Uint8List _samplePhoto = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

const String _userId = 'test-user-1';

FunctionException _outOfAttempts() => const FunctionException(
  status: 402,
  details: <String, dynamic>{
    'message': 'خلصت صورك المجانية النهاردة',
    'error': 'no_attempts',
  },
);

ScannedReceipt _sampleReceipt() => const ScannedReceipt(
  total: 45,
  category: 'البقالة',
  storeName: 'دكان السعادة',
  type: ReceiptType.grocery,
  items: <ScannedReceiptItem>[
    ScannedReceiptItem(
      name: 'خبز بلدي',
      price: 45,
      quantity: 2,
      unit: 'كيس',
      category: 'مخبوزات',
    ),
  ],
);

AttemptsBalance _zeroPhotosFree() => AttemptsBalance(
  tier: 'free',
  left: 10,
  perCycle: 20,
  nextRefillAt: DateTime.utc(2026, 12, 30),
  adsEnabled: true,
  imagesLeft: 0,
  imagesPerCycle: 2,
);

class _SignedIn extends SessionController {
  @override
  String? build() => _userId;
}

class _NoBarcodes implements BarcodeReader {
  @override
  Future<List<String>> read(Uint8List image) async => const <String>[];
}

class _FakeCamera implements ReceiptCamera {
  new({this.gate});

  final Completer<void>? gate;
  int calls = 0;

  @override
  Future<Uint8List?> capture(
    ReceiptImageSource source, {
    PhotoPurpose? purpose,
  }) async {
    calls++;
    if (gate != null) await gate!.future;
    return _samplePhoto;
  }
}

class _FakeReceiptScanner implements ReceiptScanner {
  new({this.refuseFirst = true});

  bool refuseFirst;
  int calls = 0;
  final List<Uint8List> seenImages = <Uint8List>[];

  @override
  Future<ScannedReceipt> scan({
    required String userId,
    required Uint8List image,
    String mimeType = 'image/jpeg',
  }) async {
    calls++;
    seenImages.add(image);
    if (refuseFirst && calls == 1) throw _outOfAttempts();
    return _sampleReceipt();
  }
}

class _FakePreview implements AdRewardPreviewRemote {
  int adsToday = 0;
  bool available = true;
  String? reason;

  @override
  Future<AdRewardPreview?> preview({AdKind? kind}) async => AdRewardPreview(
    available: available,
    adsToday: adsToday,
    rewardImages: 1,
    reason: reason,
  );
}

class _FakeRewardedAds implements RewardedAds {
  int watchCalls = 0;
  RewardedOutcome nextOutcome = RewardedOutcome.earned;
  Completer<RewardedOutcome>? pending;
  VoidCallback? onEarned;

  @override
  Future<void> preload() async {}

  @override
  Future<RewardedOutcome> watch({
    required String userId,
    AdKind? kind,
  }) async {
    watchCalls++;
    final outcome = pending != null ? await pending!.future : nextOutcome;
    if (outcome == RewardedOutcome.earned) onEarned?.call();
    return outcome;
  }
}

class _RecordingCameraActions extends CameraActions {
  int saveCalls = 0;
  Completer<void>? saveGate;

  @override
  Future<BankCandidate?> olderBankCharge(double amount) async => null;

  @override
  Future<String> saveReceipt(
    ScannedReceipt r, {
    bool separate = false,
    ReceiptSaveMode mode = ReceiptSaveMode.deductAndStock,
  }) async {
    saveCalls++;
    if (saveGate != null) await saveGate!.future;
    return 'تم الحفظ';
  }
}

class _OfflineTxns implements TransactionsRemote {
  @override
  Future<Map<String, dynamic>?> updateReturning(
    Map<String, dynamic> patch,
  ) async => null;

  @override
  Future<void> delete(String id) async {}

  @override
  Future<bool> exists(String id) async => false;

  @override
  Future<List<Map<String, dynamic>>> fetchPeriod({
    required String userId,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async => const <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>?> upsertReturning(
    Map<String, dynamic> row,
  ) async => row;
}

class _OfflineBudget implements BudgetRemote {
  @override
  Future<Map<String, dynamic>> fetch({
    required String userId,
    required String timeZone,
  }) async => const <String, dynamic>{};
}

class _OfflineSettings implements SettingsRemote {
  @override
  Future<Map<String, dynamic>?> fetch({required String userId}) async => null;

  @override
  Future<Map<String, dynamic>?> upsertReturning(
    Map<String, dynamic> row,
  ) async => row;
}

class _ThrowingTransactionsController extends TransactionsController {
  @override
  void reloadFromCache() => throw StateError('cache reload failed');
}

void main() {
  const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');
  late Directory hiveDir;
  late Box<String> txnsBox;
  late Box<String> outboxBox;
  late Box<String> docsBox;

  setUp(() async {
    hiveDir = await Directory.systemTemp.createTemp('zad_scan_ad_gate_');
    Hive.init(hiveDir.path);
    txnsBox = await Hive.openBox<String>('txns');
    outboxBox = await Hive.openBox<String>('outbox');
    docsBox = await Hive.openBox<String>('docs');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissions, (call) async {
          if (call.method == 'requestPermissions') return <int, int>{1: 1};
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissions, null);
    await Hive.close();
    if (hiveDir.existsSync()) hiveDir.deleteSync(recursive: true);
  });

  SettingsRepository fakeSettings() {
    final outbox = Outbox(box: outboxBox, send: (_) async {});
    return SettingsRepository(
      cache: docsBox,
      remote: _OfflineSettings(),
      outbox: () => outbox,
      signedInUserId: () => _userId,
      now: () => DateTime.utc(2026, 12, 29, 10),
    );
  }

  group('CameraScreen receipt ad-gate flow', () {
    Future<void> pumpCamera(
      WidgetTester tester, {
      required _FakeCamera camera,
      required _FakeReceiptScanner scanner,
      required _FakePreview preview,
      required _FakeRewardedAds ads,
      _RecordingCameraActions? actions,
      bool child = false,
      bool wrapInRoute = false,
    }) async {
      await tester.binding.setSurfaceSize(const Size(800, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const screen = Directionality(
        textDirection: TextDirection.rtl,
        child: CameraScreen(initialMode: CameraMode.receipt),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...quietOrbOverrides,
            signedInUserIdProvider.overrideWithValue(() => _userId),
            sessionControllerProvider.overrideWith(_SignedIn.new),
            isChildRoleProvider.overrideWithValue(child),
            kidsModeActiveProvider.overrideWithValue(false),
            attemptsBalanceProvider.overrideWith(
              (_) async => _zeroPhotosFree(),
            ),
            adRewardPreviewRemoteProvider.overrideWithValue(preview),
            adKindPreviewProvider.overrideWith(
              (ref, kind) => preview.preview(kind: kind),
            ),
            rewardedAdsProvider.overrideWithValue(ads),
            receiptCameraProvider.overrideWithValue(camera),
            receiptScannerProvider.overrideWithValue(scanner),
            barcodeReaderProvider.overrideWithValue(_NoBarcodes()),
            receiptBankDoorProvider.overrideWithValue(FakeReceiptBankDoor()),
            settingsRepositoryProvider.overrideWithValue(fakeSettings()),
            if (actions != null)
              cameraActionsProvider.overrideWith(() => actions),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            builder: (context, childWidget) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: childWidget!,
            ),
            home: wrapInRoute
                ? Builder(
                    builder: (context) => Scaffold(
                      body: TextButton(
                        onPressed: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(builder: (_) => screen),
                        ),
                        child: const Text('open'),
                      ),
                    ),
                  )
                : screen,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets(
      '1, 2, 7: photo kept during ad, same photo analysed after completed ad '
      'without retaking, and ad never auto-plays',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final camera = _FakeCamera();
        final scanner = _FakeReceiptScanner();
        final preview = _FakePreview();
        final ads = _FakeRewardedAds()..onEarned = () => preview.adsToday = 1;

        await pumpCamera(
          tester,
          camera: camera,
          scanner: scanner,
          preview: preview,
          ads: ads,
        );

        await tester.tap(find.text('   مسح الفاتورة'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));

        // 7: Out-of-attempts sheet opened, but ad NEVER played without a tap.
        expect(find.byType(OutOfAttemptsSheet), findsOneWidget);
        expect(ads.watchCalls, 0);
        // 1: Photo taken is still shown on screen behind the sheet.
        expect(find.byType(Image), findsOneWidget);
        expect(camera.calls, 1);
        expect(scanner.calls, 1);

        // Customer taps to watch the ad inside the sheet.
        final sheetWatch = find.descendant(
          of: find.byType(OutOfAttemptsSheet),
          matching: find.byKey(const ValueKey<String>('watch-ad')),
        );
        await tester.tap(sheetWatch);
        await tester.pump();
        // Wait for OutOfAttemptsSheet's first confirmation check (2s).
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();

        // 2: Same photo analysed without calling capture again.
        expect(ads.watchCalls, 1);
        expect(camera.calls, 1);
        expect(scanner.calls, 2);
        expect(scanner.seenImages[0], _samplePhoto);
        expect(scanner.seenImages[1], _samplePhoto);
        // Receipt confirm dialog opened with the analysed receipt.
        expect(find.textContaining('دكان السعادة'), findsWidgets);
      },
    );

    testWidgets(
      '3: ad closed early or unavailable shows clear message and keeps photo',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final camera = _FakeCamera();
        final scanner = _FakeReceiptScanner();
        final preview = _FakePreview();
        final ads = _FakeRewardedAds()..nextOutcome = RewardedOutcome.dismissed;

        await pumpCamera(
          tester,
          camera: camera,
          scanner: scanner,
          preview: preview,
          ads: ads,
        );

        await tester.tap(find.text('   مسح الفاتورة'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));

        final sheetWatch = find.descendant(
          of: find.byType(OutOfAttemptsSheet),
          matching: find.byKey(const ValueKey<String>('watch-ad')),
        );

        // Closed early: clear message, photo kept, scanner NOT called again.
        await tester.tap(sheetWatch);
        await tester.pump();
        expect(find.text('الإعلان اتقفل قبل المكافأة.'), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
        expect(scanner.calls, 1);

        // Unavailable / failed to load: clear message, photo still kept.
        ads.nextOutcome = RewardedOutcome.unavailable;
        await tester.tap(sheetWatch);
        await tester.pump();
        expect(
          find.text('مفيش إعلان دلوقتي. جرّب كمان شوية.'),
          findsOneWidget,
        );
        expect(find.byType(Image), findsOneWidget);
        expect(scanner.calls, 1);

        // Subsequent completed ad still analyses the SAME kept photo.
        ads
          ..nextOutcome = RewardedOutcome.earned
          ..onEarned = () => preview.adsToday = 1;
        await tester.tap(sheetWatch);
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();

        expect(camera.calls, 1);
        expect(scanner.calls, 2);
        expect(scanner.seenImages[1], _samplePhoto);
      },
    );

    testWidgets(
      '4: leaving the app during the ad and coming back does not lose photo',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final camera = _FakeCamera();
        final scanner = _FakeReceiptScanner();
        final preview = _FakePreview();
        final adCompleter = Completer<RewardedOutcome>();
        final ads = _FakeRewardedAds()
          ..pending = adCompleter
          ..onEarned = () => preview.adsToday = 1;

        await pumpCamera(
          tester,
          camera: camera,
          scanner: scanner,
          preview: preview,
          ads: ads,
        );

        await tester.tap(find.text('   مسح الفاتورة'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));

        final sheetWatch = find.descendant(
          of: find.byType(OutOfAttemptsSheet),
          matching: find.byKey(const ValueKey<String>('watch-ad')),
        );
        await tester.tap(sheetWatch);
        await tester.pump();

        // Simulate leaving the app during the ad and coming back.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        // Ad completes after return.
        adCompleter.complete(RewardedOutcome.earned);
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();

        expect(camera.calls, 1);
        expect(scanner.calls, 2);
        expect(scanner.seenImages[1], _samplePhoto);
      },
    );

    testWidgets(
      '5a: two quick taps on receipt shutter do not analyse twice',
      (tester) async {
        final captureGate = Completer<void>();
        final camera = _FakeCamera(gate: captureGate);
        final scanner = _FakeReceiptScanner(refuseFirst: false);
        final preview = _FakePreview();
        final ads = _FakeRewardedAds();

        await pumpCamera(
          tester,
          camera: camera,
          scanner: scanner,
          preview: preview,
          ads: ads,
        );

        // Two quick taps before the first capture returns.
        final shutter = find.text('   مسح الفاتورة');
        await tester.tap(shutter);
        await tester.tap(shutter);
        await tester.pump();

        captureGate.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));

        expect(camera.calls, 1);
        expect(scanner.calls, 1);
      },
    );

    testWidgets(
      '5b: two quick taps on receipt confirm dialog save once without popping '
      'CameraScreen',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final camera = _FakeCamera();
        final scanner = _FakeReceiptScanner(refuseFirst: false);
        final preview = _FakePreview();
        final ads = _FakeRewardedAds();
        final actions = _RecordingCameraActions();

        await pumpCamera(
          tester,
          camera: camera,
          scanner: scanner,
          preview: preview,
          ads: ads,
          actions: actions,
          wrapInRoute: true,
        );

        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('   مسح الفاتورة'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));

        // Two rapid taps on the dialog's register button before route exits.
        final saveBtn = find.text('   تسجيل الفاتورة');
        expect(saveBtn, findsOneWidget);
        await tester.tap(saveBtn);
        await tester.tap(saveBtn, warnIfMissed: false);
        await tester.pumpAndSettle();

        // CameraScreen must remain mounted and save must run exactly once.
        expect(find.byType(CameraScreen), findsOneWidget);
        expect(actions.saveCalls, 1);
      },
    );

    testWidgets(
      '7: child account never sees an ad sheet or watch-ad button and never '
      'plays an ad',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final camera = _FakeCamera();
        final scanner = _FakeReceiptScanner();
        final preview = _FakePreview();
        final ads = _FakeRewardedAds();

        await pumpCamera(
          tester,
          camera: camera,
          scanner: scanner,
          preview: preview,
          ads: ads,
          child: true,
        );

        await tester.tap(find.text('   مسح الفاتورة'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));

        expect(find.byType(OutOfAttemptsSheet), findsNothing);
        expect(find.byKey(const ValueKey<String>('watch-ad')), findsNothing);
        expect(ads.watchCalls, 0);
      },
    );
  });

  group('ReceiptScanSheet & ScanController ad-gate and retry safety', () {
    test(
      '6: after purchases.record saves, a retry does not add the receipt a '
      'second time (even if post-save refresh throws)',
      () async {
        final now = DateTime.utc(2026, 12, 29, 10);
        final remote = FakePurchasesRemote();
        var nextId = 0;
        late PurchasesRepository purchases;
        late Outbox outbox;
        final txns = TransactionsRepository(
          cache: txnsBox,
          remote: _OfflineTxns(),
          outbox: () => outbox,
          newId: () => 'txn-1',
          signedInUserId: () => _userId,
        );
        outbox = Outbox(
          box: outboxBox,
          send: (entry) => purchases.sendQueued(entry),
          clock: () => now,
        );
        purchases = PurchasesRepository(
          remote: remote,
          outbox: () => outbox,
          transactions: txns,
          flush: () async {
            await outbox.flush();
          },
          afterRecorded: (_) async {},
          newId: () => 'purchase-${++nextId}',
        );
        final settings = SettingsRepository(
          cache: docsBox,
          remote: _OfflineSettings(),
          outbox: () => outbox,
          signedInUserId: () => _userId,
          now: () => now,
        );

        final scanner = _FakeReceiptScanner(refuseFirst: false);
        final container = ProviderContainer(
          overrides: [
            signedInUserIdProvider.overrideWithValue(() => _userId),
            nowProvider.overrideWithValue(() => now),
            receiptCameraProvider.overrideWithValue(_FakeCamera()),
            receiptScannerProvider.overrideWithValue(scanner),
            receiptBankDoorProvider.overrideWithValue(FakeReceiptBankDoor()),
            purchasesRepositoryProvider.overrideWithValue(purchases),
            transactionsRepositoryProvider.overrideWithValue(txns),
            transactionsControllerProvider.overrideWith(
              _ThrowingTransactionsController.new,
            ),
            budgetRepositoryProvider.overrideWithValue(
              BudgetRepository(
                cache: docsBox,
                remote: _OfflineBudget(),
                signedInUserId: () => _userId,
              ),
            ),
            settingsRepositoryProvider.overrideWithValue(settings),
            outboxProvider.overrideWithValue(outbox),
          ],
        );
        addTearDown(container.dispose);

        final ctrl = container.read(scanControllerProvider.notifier);
        await ctrl.scan(ReceiptImageSource.camera);
        expect(container.read(scanControllerProvider).stage, ScanStage.ready);

        // Save once, then retry saving the same reading.
        final first = await ctrl.saveAsTransaction();
        final second = await ctrl.saveAsTransaction();

        expect(first, isTrue);
        expect(second, isFalse);
        expect(remote.sent, hasLength(1));
      },
    );

    testWidgets(
      '1-4, 7 (ReceiptScanSheet): photo kept across ad + background, same '
      'photo analysed, no auto-play',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final camera = _FakeCamera();
        final scanner = _FakeReceiptScanner();
        final preview = _FakePreview();
        final adCompleter = Completer<RewardedOutcome>();
        final ads = _FakeRewardedAds()
          ..pending = adCompleter
          ..onEarned = () => preview.adsToday = 1;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ...quietOrbOverrides,
              signedInUserIdProvider.overrideWithValue(() => _userId),
              sessionControllerProvider.overrideWith(_SignedIn.new),
              isChildRoleProvider.overrideWithValue(false),
              kidsModeActiveProvider.overrideWithValue(false),
              attemptsBalanceProvider.overrideWith(
                (_) async => _zeroPhotosFree(),
              ),
              adRewardPreviewRemoteProvider.overrideWithValue(preview),
              adKindPreviewProvider.overrideWith(
                (ref, kind) => preview.preview(kind: kind),
              ),
              rewardedAdsProvider.overrideWithValue(ads),
              receiptCameraProvider.overrideWithValue(camera),
              receiptScannerProvider.overrideWithValue(scanner),
              receiptBankDoorProvider.overrideWithValue(FakeReceiptBankDoor()),
            ],
            child: MaterialApp(
              theme: ZadTheme.light(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              ),
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(body: ReceiptScanSheet()),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        // Tap camera button to scan a receipt.
        await tester.tap(find.text('افتح الكاميرا'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Sheet opened, ad did NOT auto-play.
        expect(find.byType(OutOfAttemptsSheet), findsOneWidget);
        expect(ads.watchCalls, 0);

        // Tap WatchAdButton inside sheet, then leave & return to app during ad.
        final sheetWatch = find.descendant(
          of: find.byType(OutOfAttemptsSheet),
          matching: find.byKey(const ValueKey<String>('watch-ad')),
        );
        await tester.ensureVisible(sheetWatch);
        await tester.tap(sheetWatch);
        await tester.pump();
        expect(ads.watchCalls, 1);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        adCompleter.complete(RewardedOutcome.earned);
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();
        await tester.pump();

        expect(camera.calls, 1);
        expect(scanner.calls, 2);
        expect(scanner.seenImages[0], _samplePhoto);
        expect(scanner.seenImages[1], _samplePhoto);
        expect(find.text('دكان السعادة'), findsOneWidget);
      },
    );
  });
}
