// One ad with every photo scan (owner, 15/11): while the AI reads the
// photograph on the camera screen there is one inline ad under the status;
// before the photo and once the reading is back there is no wait ad, only the
// idle one under the buttons (owner 2/12, never on the medicine scanner).

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/scan/presentation/camera_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/data/ad_reward_preview.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/domain/attempts_balance.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/data/vision_scanner.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';

import '../../support/quiet_household.dart';

/// A real 1x1 picture: the screen shows the photo it took.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

class _SignedIn extends SessionController {
  @override
  String? build() => 'user-1';
}

class _Preview implements AdRewardPreviewRemote {
  @override
  Future<AdRewardPreview?> preview({AdKind? kind}) async => null;
}

class _Camera implements ReceiptCamera {
  @override
  Future<Uint8List?> capture(
    ReceiptImageSource source, {
    PhotoPurpose? purpose,
  }) async => _png;
}

FunctionException _refusal() => const FunctionException(
  status: 402,
  details: <String, dynamic>{'message': 'رصيدك خلص', 'error': 'no_attempts'},
);

class _Slow implements VisionScanner {
  final gate = Completer<void>();

  /// Throws the server's «out of attempts» once the gate opens.
  bool refuse = false;

  @override
  Future<List<ScannedPantryItem>> pantry({
    required String userId,
    required Uint8List image,
  }) async {
    await gate.future;
    if (refuse) throw _refusal();
    return const <ScannedPantryItem>[];
  }

  @override
  Future<ScannedMedicine?> medicine({
    required String userId,
    required Uint8List image,
  }) async {
    await gate.future;
    return null;
  }
}

void main() {
  const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');

  setUp(() {
    // The camera permission is granted: 1 is the permission, 1 is «granted».
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissions, (call) async {
          if (call.method == 'requestPermissions') {
            return <int, int>{1: 1};
          }
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissions, null);
  });

  Future<_Slow> open(
    WidgetTester tester,
    CameraMode mode, {
    Uint8List? image,
    bool shoot = false,
  }) async {
    final scanner = _Slow();
    await tester.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          signedInUserIdProvider.overrideWithValue(() => 'u'),
          receiptCameraProvider.overrideWithValue(_Camera()),
          visionScannerProvider.overrideWithValue(scanner),
          adsAllowedProvider.overrideWithValue(false),
          ...quietOrbOverrides,
          // What the ad-or-premium choice reads when the balance runs out.
          sessionControllerProvider.overrideWith(_SignedIn.new),
          kidsModeActiveProvider.overrideWithValue(false),
          adRewardPreviewRemoteProvider.overrideWithValue(_Preview()),
          attemptsBalanceProvider.overrideWith(
            (ref) async => const AttemptsBalance(
              tier: 'free',
              left: 0,
              perCycle: 20,
              nextRefillAt: null,
              adsEnabled: false,
            ),
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: CameraScreen(
                initialMode: mode,
                initialImage: image,
                shoot: shoot,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return scanner;
  }

  testWidgets('a photo handed to the screen is read in its mode', (
    tester,
  ) async {
    final scanner = await open(tester, CameraMode.inventory, image: _png);
    await tester.pump();
    expect(find.textContaining('جاري تحليل الصورة'), findsOneWidget);

    scanner.gate.complete();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('لم يتعرف AI'), findsOneWidget);
  });

  testWidgets('opened from a photo button, the camera starts by itself', (
    tester,
  ) async {
    final scanner = await open(tester, CameraMode.inventory, shoot: true);
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('جاري تحليل الصورة'), findsOneWidget);
    scanner.gate.complete();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a pantry photo being read carries one ad, none after', (
    tester,
  ) async {
    final scanner = await open(tester, CameraMode.inventory);
    expect(find.byType(ZadAiWaitAd), findsNothing);

    await tester.tap(find.text('   مسح المخزون'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('جاري تحليل الصورة'), findsOneWidget);
    expect(find.byType(ZadAiWaitAd), findsOneWidget);

    scanner.gate.complete();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('لم يتعرف AI'), findsOneWidget);
    expect(find.byType(ZadAiWaitAd), findsNothing);
  });

  testWidgets('a medicine photo being read carries one ad', (tester) async {
    final scanner = await open(tester, CameraMode.pharmacy);
    expect(find.byType(ZadAiWaitAd), findsNothing);

    await tester.tap(find.text('   مسح علبة دواء'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(ZadAiWaitAd), findsOneWidget);

    scanner.gate.complete();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ZadAiWaitAd), findsNothing);
  });

  testWidgets('one ad under the buttons while idle, none while reading', (
    tester,
  ) async {
    final scanner = await open(tester, CameraMode.inventory);
    expect(find.byType(ZadInlineAd), findsOneWidget);

    await tester.tap(find.text('   مسح المخزون'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(ZadInlineAd), findsNothing);

    scanner.gate.complete();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ZadInlineAd), findsOneWidget);
  });

  testWidgets('the medicine scanner has no idle ad', (tester) async {
    await open(tester, CameraMode.pharmacy);
    expect(find.byType(ZadInlineAd), findsNothing);
  });

  testWidgets('mounts under the world scaffold with the capture bar docked', (
    tester,
  ) async {
    await open(tester, CameraMode.inventory);
    expect(find.byType(ZadWorldScaffold), findsOneWidget);
    expect(find.text('   مسح المخزون'), findsOneWidget);
    expect(find.text('   مسح الفاتورة'), findsOneWidget);
    expect(find.text('   إضافة منتجات يدوياً'), findsOneWidget);
    // Docked: the bar sits under the scroll, at the bottom of the screen.
    final bottom = tester.getBottomLeft(find.text('   إضافة منتجات يدوياً'));
    expect(bottom.dy, greaterThan(1500));
  });

  testWidgets('the docked buttons rise above the keyboard', (tester) async {
    await open(tester, CameraMode.inventory);
    final dpr = tester.view.devicePixelRatio;
    tester.view.viewInsets = FakeViewPadding(bottom: 600 * dpr);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    final y = tester.getBottomLeft(find.text('   إضافة منتجات يدوياً')).dy;
    // The surface is 1800 logical tall at dpr 1: 600 of it is the keyboard.
    expect(y, lessThanOrEqualTo(1200));
  });

  testWidgets('out of attempts shows the ad-or-premium choice', (tester) async {
    final scanner = await open(tester, CameraMode.inventory);
    scanner.refuse = true;
    expect(find.byType(AdOrPremiumActions), findsNothing);
    await tester.tap(find.text('   مسح المخزون'));
    await tester.pump();
    await tester.pump();
    scanner.gate.complete();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('رصيدك خلص'), findsOneWidget);
    expect(find.byType(AdOrPremiumActions), findsOneWidget);
  });
}
