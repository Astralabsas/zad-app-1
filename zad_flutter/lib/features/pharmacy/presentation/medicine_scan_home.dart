/// «اعرف الدوا»: the way in to the box and prescription photos.
///
/// Health data, so nothing is read before an explicit consent screen, a child
/// account never gets past it, and the photo only lives in memory for the
/// read. The scan keeps the pharmacy scan row's rules: the wait ad while the
/// AI reads, and an ad (or premium) pays for a photo the server refused for
/// want of attempts.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/medicine_disclaimer.dart';
import 'package:zad/features/pharmacy/presentation/medicine_result_page.dart';
import 'package:zad/features/pharmacy/presentation/medicine_share_switch.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_form_openers.dart';
import 'package:zad/features/pharmacy/presentation/prescription_result_page.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/pharmacy/data/medicine_scan_remote.dart';
import 'package:zad/shared/quota/application/retry_after_ad.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/domain/server_refusal.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_sheet.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';

/// Opens the screen.
Future<void> showMedicineScanHome(BuildContext context) => Navigator.of(
  context,
).push<void>(MaterialPageRoute<void>(builder: (_) => const MedicineScanHome()));

/// The screen.
class MedicineScanHome extends ConsumerStatefulWidget {
  /// Creates it.
  const new({this.photo, super.key});

  /// A photo already taken, read on opening: of a box, or of a prescription.
  final ({Uint8List image, bool box})? photo;

  @override
  ConsumerState<MedicineScanHome> createState() => _HomeState();
}

class _HomeState extends ConsumerState<MedicineScanHome> {
  MedicineScanState? _state;
  bool _failed = false;
  bool _picking = false;
  bool _consenting = false;
  bool _scanning = false;

  /// The photo the server refused for want of attempts, kept so an ad can pay
  /// for it without a second shot.
  Uint8List? _refusedImage;
  bool _refusedIsBox = true;
  String? _refusedMessage;

  /// When all vision lanes failed cleanly (HTTP 200 `{ ok: false }`) or
  /// hit a rate/daily cap, kept so the user sees a fallback with retry/manual.
  Uint8List? _unavailableImage;
  bool _unavailableIsBox = true;
  String? _unavailableMessage;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    if (widget.photo case final photo?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_read(photo.image, box: photo.box, afterAd: false));
        }
      });
    }
  }

  Future<void> _load() async {
    if (mounted && _failed) setState(() => _failed = false);
    try {
      final s = await ref.read(medicineScanRemoteProvider).state();
      if (mounted) {
        setState(() {
          _state = s;
          _failed = false;
        });
      }
    } on Object catch (e) {
      debugPrint('[medicine] state not read: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _consent({required bool on}) async {
    if (_consenting) return;
    final failed = context.l10n.msFailed;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _consenting = true);
    try {
      final kept = await ref
          .read(medicineScanRemoteProvider)
          .setConsent(on: on);
      if (!mounted) return;
      if (on && !kept) {
        await _load();
        return;
      }
      setState(
        () => _state = (
          allowed: _state?.allowed ?? true,
          consented: kept,
          crowdShare: false,
        ),
      );
    } on Object catch (e) {
      debugPrint('[medicine] consent not stored: $e');
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _consenting = false);
    }
  }

  Future<void> _scan({required bool box}) async {
    if (_scanning || _picking || _consenting) return;
    final failed = context.l10n.msFailed;
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _picking = true);
    Uint8List? image;
    try {
      image = await ref
          .read(receiptCameraProvider)
          .capture(
            ReceiptImageSource.camera,
            purpose: box
                ? PhotoPurpose.medicineLookup
                : PhotoPurpose.prescriptionPrices,
          );
    } on Object catch (e) {
      debugPrint('[medicine] camera capture failed: $e');
      if (mounted) messenger?.showSnackBar(SnackBar(content: Text(failed)));
      return;
    } finally {
      if (mounted) setState(() => _picking = false);
    }
    if (image == null || image.isEmpty || !mounted) return;
    await _read(image, box: box, afterAd: false);
  }

  Future<void> _retryRefused({List<Duration> delays = adRetryDelays}) async {
    final image = _refusedImage;
    if (image == null || _scanning) return;
    await _read(image, box: _refusedIsBox, afterAd: true, delays: delays);
  }

  Future<void> _retryUnavailable() async {
    final image = _unavailableImage;
    if (image == null || _scanning) return;
    await _read(image, box: _unavailableIsBox, afterAd: false);
  }

  Future<void> _read(
    Uint8List image, {
    required bool box,
    required bool afterAd,
    List<Duration> delays = adRetryDelays,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    final l = context.l10n;
    final remote = ref.read(medicineScanRemoteProvider);
    setState(() {
      _scanning = true;
      _refusedImage = null;
      _refusedMessage = null;
      _unavailableImage = null;
      _unavailableMessage = null;
    });
    Future<Object?> read() async =>
        box ? await remote.identify(image) : await remote.prescription(image);
    try {
      final result = await (afterAd
          ? retryAfterAd<Object?>(delays: delays, run: read)
          : read());
      if (!mounted) return;
      if (result is IdentifiedMedicine) {
        await navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => MedicineResultPage(medicine: result),
          ),
        );
      } else if (result is List<PrescriptionLine> && result.isNotEmpty) {
        await navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PrescriptionResultPage(lines: result),
          ),
        );
      } else {
        messenger?.showSnackBar(SnackBar(content: Text(l.msUnclear)));
      }
    } on MedicineConsentRequiredException {
      if (!mounted) return;
      setState(() => _state = null);
      await _load();
      if (mounted) {
        messenger?.showSnackBar(SnackBar(content: Text(l.msConsentTitle)));
      }
    } on MedicineScanUnavailableException catch (e) {
      if (!mounted) return;
      setState(() {
        _unavailableImage = image;
        _unavailableIsBox = box;
        _unavailableMessage = e.message ?? l.msFailed;
      });
    } on Object catch (error) {
      if (!mounted) return;
      final refusal = serverRefusal(error);
      if (refusal != null && refusal.outOfAttempts) {
        setState(() {
          _refusedImage = image;
          _refusedIsBox = box;
          _refusedMessage = refusal.message;
        });
        if (!afterAd) {
          unawaited(
            offerAdThenRetry(
              context,
              AdKind.scan,
              () => _retryRefused(delays: const <Duration>[Duration.zero]),
            ),
          );
        }
      } else if (refusal != null) {
        setState(() {
          _unavailableImage = null;
          _unavailableIsBox = box;
          _unavailableMessage = refusal.message;
        });
        messenger?.showSnackBar(SnackBar(content: Text(refusal.message)));
      } else {
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              isServerUnavailable(error) ? l.edgeServerUnavailable : l.msFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = _state;
    const gap = SizedBox(height: ZadSpacing.md);
    return Scaffold(
      appBar: AppBar(title: Text(l.msHomeTitle)),
      body: ListView(
        padding: const EdgeInsets.all(ZadSpacing.gutter),
        children: <Widget>[
          if (s == null && !_failed)
            const Center(child: CircularProgressIndicator())
          else if (s == null) ...<Widget>[
            Text(l.msFailed, style: ZadType.bodyMedium),
            gap,
            FilledButton(
              key: const ValueKey<String>('medicineStateRetry'),
              onPressed: () => unawaited(_load()),
              child: Text(l.commonRetry),
            ),
          ] else if (!s.allowed)
            Text(l.msChildBlocked, style: ZadType.bodyMedium)
          else if (!s.consented)
            ZadCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(l.msConsentTitle, style: ZadType.titleSmall),
                  gap,
                  Text(l.msConsentBody, style: ZadType.bodyMedium),
                  gap,
                  FilledButton(
                    key: const ValueKey<String>('medicineConsentAgree'),
                    onPressed: _consenting
                        ? null
                        : () => unawaited(_consent(on: true)),
                    child: Text(l.msConsentAgree),
                  ),
                ],
              ),
            )
          else ...<Widget>[
            Text(l.msHomeIntro, style: ZadType.bodySmall),
            gap,
            FilledButton.icon(
              key: const ValueKey<String>('medicineScanBox'),
              onPressed: (_scanning || _picking || _consenting)
                  ? null
                  : () => unawaited(_scan(box: true)),
              icon: const Icon(Icons.medication_outlined),
              label: Text(l.msEntryBox),
            ),
            gap,
            OutlinedButton.icon(
              key: const ValueKey<String>('medicineScanRx'),
              onPressed: (_scanning || _picking || _consenting)
                  ? null
                  : () => unawaited(_scan(box: false)),
              icon: const Icon(Icons.description_outlined),
              label: Text(l.msEntryRx),
            ),
            if (_scanning) ...<Widget>[
              gap,
              Center(child: Text(l.msReading, style: ZadType.labelMedium)),
              const SizedBox(height: ZadSpacing.lg),
              const ZadAiWaitAd(),
            ],
            if (_unavailableMessage != null) ...<Widget>[
              gap,
              ZadCard(
                key: const ValueKey<String>('medicineUnavailableCard'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(_unavailableMessage!, style: ZadType.bodyMedium),
                    gap,
                    if (_unavailableImage != null)
                      FilledButton(
                        key: const ValueKey<String>('medicineUnavailableRetry'),
                        onPressed: _scanning
                            ? null
                            : () => unawaited(_retryUnavailable()),
                        child: Text(l.commonRetry),
                      ),
                    if (_unavailableIsBox)
                      TextButton(
                        key: const ValueKey<String>('medicineManualEntry'),
                        onPressed: () =>
                            unawaited(showAddMedicineSheet(context)),
                        child: Text(l.phAddTitle),
                      ),
                  ],
                ),
              ),
            ],
            if (_refusedImage != null) ...<Widget>[
              gap,
              if (_refusedMessage != null)
                Text(
                  _refusedMessage!,
                  textAlign: TextAlign.center,
                  style: ZadType.bodySmall,
                ),
              const SizedBox(height: ZadSpacing.sm),
              AdOrPremiumActions(
                kind: AdKind.scan,
                onEarned: () => unawaited(_retryRefused()),
              ),
            ],
            gap,
            const MedicineShareSwitch(),
            TextButton(
              onPressed: _consenting
                  ? null
                  : () => unawaited(_consent(on: false)),
              child: Text(l.msConsentWithdraw),
            ),
          ],
          gap,
          const MedicineDisclaimer(),
        ],
      ),
    );
  }
}
