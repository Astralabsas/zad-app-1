// Owner 3/12: a refusal for want of attempts opens the ad sheet by itself; the
// ad plays on the tap only; once the server has granted, the same request goes
// again, once; a late, closed or missing ad sends nothing.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/scan/application/scan_controller.dart';
import 'package:zad/features/scan/presentation/receipt_scan_sheet.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/data/ad_reward_preview.dart';
import 'package:zad/shared/ads/data/rewarded_ads.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/application/out_of_attempts_signal.dart';
import 'package:zad/shared/quota/data/attempts_remote.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/domain/attempts_balance.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_host.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_sheet.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';

class _SignedIn extends SessionController {
  @override
  String? build() => 'user-1';
}

/// The ad, and the server behind it: an earned ad is granted only once the
/// test says the SSV callback landed.
class _Server implements RewardedAds, AdRewardPreviewRemote {
  RewardedOutcome outcome = RewardedOutcome.earned;
  final List<AdKind?> watched = <AdKind?>[];
  final List<AdKind?> asked = <AdKind?>[];
  int granted = 0;
  bool child = false;

  @override
  Future<void> preload() async {}

  @override
  Future<RewardedOutcome> watch({required String userId, AdKind? kind}) async {
    watched.add(kind);
    return outcome;
  }

  @override
  Future<AdRewardPreview?> preview({AdKind? kind}) async {
    asked.add(kind);
    return child
        ? const AdRewardPreview(available: false, reason: 'kids_no_ads')
        : AdRewardPreview(available: true, rewardImages: 1, adsToday: granted);
  }
}

class _Scanner implements ReceiptScanner {
  final List<Uint8List> read = <Uint8List>[];

  @override
  Future<ScannedReceipt> scan({
    required String userId,
    required Uint8List image,
    String mimeType = 'image/jpeg',
  }) async {
    read.add(image);
    // Out of attempts first; after the ad a plain server error, which ends
    // the sheet on a message without the empty-reading scene.
    throw FunctionException(
      status: read.length == 1 ? 402 : 500,
      details: const <String, dynamic>{'message': 'رصيدك خلص'},
    );
  }
}

const _sheet = ValueKey<String>('out-of-attempts-sheet');
const _watch = ValueKey<String>('watch-ad');

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Server server,
  Widget child, {
  bool ads = true,
  _Scanner? scanner,
}) async {
  tester.view
    ..physicalSize = const Size(400, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      sessionControllerProvider.overrideWith(_SignedIn.new),
      signedInUserIdProvider.overrideWithValue(() => 'user-1'),
      adsAllowedProvider.overrideWithValue(ads),
      kidsModeActiveProvider.overrideWithValue(false),
      rewardedAdsProvider.overrideWithValue(server),
      adRewardPreviewRemoteProvider.overrideWithValue(server),
      if (scanner != null) receiptScannerProvider.overrideWithValue(scanner),
      attemptsBalanceProvider.overrideWith(
        (ref) async => AttemptsBalance(
          tier: 'free',
          left: 0,
          perCycle: 20,
          nextRefillAt: null,
          adsEnabled: ads,
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Scaffold(body: child),
      ),
    ),
  );
  return container;
}

/// The sheet's own entrance and exit, without settling idle animations.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A host with one chat refusal raised; returns how often it was sent again.
Future<List<int>> _refused(
  WidgetTester tester,
  _Server server, {
  bool ads = true,
}) async {
  final resent = <int>[];
  final container = await _pump(
    tester,
    server,
    const OutOfAttemptsHost(child: SizedBox.expand()),
    ads: ads,
  );
  container
      .read(outOfAttemptsSignalProvider.notifier)
      .raise(AdKind.chat, () async => resent.add(1));
  await _frames(tester);
  return resent;
}

Future<void> _confirmWaits(WidgetTester tester) async {
  for (final d in rewardConfirmDelays) {
    await tester.pump(d);
    await tester.pump();
  }
}

void main() {
  test('the ad carries the customer and what ran out', () {
    expect(rewardCustomData('u1', AdKind.scan), 'u1:scan');
    expect(rewardCustomData('u1', null), 'u1');
  });

  testWidgets(
    'opens by itself, plays on the tap only, and sends once the server grants',
    (tester) async {
      final server = _Server();
      final resent = await _refused(tester, server);
      expect(find.byKey(_sheet), findsOneWidget);
      expect(find.text('شاهد إعلان وكمّل'), findsOneWidget);
      expect(find.text('اشترك بريميوم'), findsOneWidget);
      expect(find.byKey(const ValueKey('ad-sheet-close')), findsOneWidget);
      expect(server.watched, isEmpty);

      await tester.tap(find.byKey(_watch));
      await tester.pump();
      expect(server.watched, <AdKind?>[AdKind.chat]);
      // Watched, not granted yet: nothing is sent.
      await tester.pump(rewardConfirmDelays.first);
      await tester.pump();
      expect(resent, isEmpty);

      server.granted = 1;
      await tester.pump(rewardConfirmDelays[1]);
      await _frames(tester);
      expect(resent, hasLength(1));
      expect(find.byKey(_sheet), findsNothing);
      await tester.pump(const Duration(minutes: 1));
      expect(resent, hasLength(1));
      expect(server.asked.toSet(), <AdKind?>{AdKind.chat});
    },
  );

  testWidgets('a late reward is said, and sent after checking again', (
    tester,
  ) async {
    final server = _Server();
    final resent = await _refused(tester, server);
    await tester.tap(find.byKey(_watch));
    await tester.pump();
    await _confirmWaits(tester);
    expect(find.text('المكافأة لسه ما وصلتش لرصيدك.'), findsOneWidget);
    // Nothing repeats on its own.
    final looks = server.asked.length;
    await tester.pump(const Duration(minutes: 5));
    expect(server.asked.length, looks);
    expect(resent, isEmpty);

    server.granted = 1;
    await tester.tap(find.byKey(const ValueKey('ad-sheet-check')));
    await tester.pump();
    await tester.pump(rewardConfirmDelays.first);
    await _frames(tester);
    expect(resent, hasLength(1));
  });

  for (final (outcome, said) in <(RewardedOutcome, String)>[
    (RewardedOutcome.dismissed, 'الإعلان اتقفل قبل المكافأة.'),
    (RewardedOutcome.unavailable, 'مفيش إعلان دلوقتي. جرّب كمان شوية.'),
  ]) {
    testWidgets('$outcome: said in the sheet, nothing sent', (tester) async {
      final server = _Server()..outcome = outcome;
      final resent = await _refused(tester, server);
      await tester.tap(find.byKey(_watch));
      await _frames(tester);
      expect(find.text(said), findsOneWidget);
      expect(find.byKey(_sheet), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ad-sheet-close')));
      await _frames(tester);
      expect(find.byKey(_sheet), findsNothing);
      expect(resent, isEmpty);
    });
  }

  testWidgets('the plans button closes the sheet and opens them', (
    tester,
  ) async {
    var plans = 0;
    ZadScreens.showPaywallScreen = (_) async => plans++;
    final server = _Server();
    final resent = await _refused(tester, server);
    await tester.tap(find.byKey(const ValueKey('ad-sheet-subscribe')));
    await _frames(tester);
    expect(plans, 1);
    expect(find.byKey(_sheet), findsNothing);
    expect(server.watched, isEmpty);
    expect(resent, isEmpty);
  });

  testWidgets('a child account or ads off: no sheet', (tester) async {
    await _refused(tester, _Server()..child = true);
    expect(find.byKey(_sheet), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _refused(tester, _Server(), ads: false);
    expect(find.byKey(_sheet), findsNothing);
  });

  testWidgets('a refused receipt: the sheet, then the same picture again', (
    tester,
  ) async {
    final server = _Server();
    final scanner = _Scanner();
    final container = await _pump(
      tester,
      server,
      const SingleChildScrollView(child: ReceiptScanSheet()),
      scanner: scanner,
    );
    await tester.pump();
    final image = Uint8List.fromList(<int>[7, 7, 7]);
    unawaited(container.read(scanControllerProvider.notifier).scanImage(image));
    await _frames(tester);
    expect(find.byKey(_sheet), findsOneWidget);

    await tester.tap(find.byKey(_watch).last);
    await tester.pump();
    expect(server.watched, <AdKind?>[AdKind.scan]);
    server.granted = 1;
    await tester.pump(rewardConfirmDelays.first);
    await _frames(tester);
    expect(scanner.read, <Uint8List>[image, image]);
    expect(find.byKey(_sheet), findsNothing);
    expect(container.read(scanControllerProvider).stage, ScanStage.failed);
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('a finished photo call rereads attemptsBalanceProvider once', (
    tester,
  ) async {
    final remote = _CountingBalance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          attemptsRemoteProvider.overrideWithValue(remote),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        ],
        child: MaterialApp(
          home: OutOfAttemptsHost(
            child: Consumer(
              builder: (_, ref, _) {
                final left = ref
                    .watch(attemptsBalanceProvider)
                    .value
                    ?.imagesLeft;
                return Text('images:$left');
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(remote.fetches, 1);
    expect(find.text('images:1'), findsOneWidget);

    onPhotoCallFinished?.call();
    await tester.pump();
    await tester.pump();
    expect(remote.fetches, 2);
    expect(find.text('images:0'), findsOneWidget);
  });
}

class _CountingBalance implements AttemptsRemote {
  int fetches = 0;

  @override
  Future<AttemptsBalance?> fetch({required String timeZone}) async {
    fetches++;
    return AttemptsBalance(
      tier: 'free',
      left: 30,
      perCycle: 30,
      nextRefillAt: DateTime.utc(2026, 12, 29),
      adsEnabled: true,
      imagesLeft: fetches == 1 ? 1 : 0,
      imagesPerCycle: 2,
    );
  }
}
