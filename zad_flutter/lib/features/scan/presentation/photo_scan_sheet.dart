/// Photographing a pantry shelf or a medicine box — Kotlin's two other camera
/// modes, beside the receipt.
///
/// A shelf's items are listed with a tick each and go into the pantry on one
/// tap. A box's reading is not saved here at all: the sheet hands it back and
/// the pharmacy opens its add form filled in, so the customer checks the name,
/// the count and the times in the same form they would have typed them into.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/design/components/zad_art_loading.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/foundation/squircle.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/scan/application/photo_scan_controller.dart';
import 'package:zad/features/scan/application/scan_controller.dart';
import 'package:zad/features/scan/presentation/document_scan_sheet.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/inventory/application/pantry_intake.dart';
import 'package:zad/shared/inventory/presentation/quantity_text.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/quota/application/retry_after_ad.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/domain/server_refusal.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';
import 'package:zad/shared/quota/presentation/empty_photos_offer.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_sheet.dart';
import 'package:zad/shared/quota/presentation/photo_fallback.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/data/vision_scanner.dart';
import 'package:zad/shared/scan/domain/scanned_document.dart';
import 'package:zad/shared/worlds/art/art.dart';

/// Opens the pantry photo.
Future<void> showPantryPhotoSheet(BuildContext context) =>
    _open<void>(context, PhotoKind.pantry);

/// Opens the medicine photo, and returns the reading once there is one — null
/// when the customer closed the sheet first.
Future<ScannedMedicine?> showMedicinePhotoSheet(BuildContext context) =>
    _open<ScannedMedicine>(context, PhotoKind.medicine);

Future<T?> _open<T>(BuildContext context, PhotoKind kind) {
  // A sheet left from a previous photo would show that reading again. The
  // customer tapped a photo button, so the camera opens at once; backing out
  // of it leaves the sheet's other ways in.
  final controller = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(photoScanControllerProvider.notifier)..reset();
  unawaited(controller.scan(kind, ReceiptImageSource.camera));

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: ZadColors.surface,
    shape: zadSquircle(ZadRadii.sheet),
    builder: (_) => PhotoScanSheet(kind: kind),
  );
}

/// The sheet.
class PhotoScanSheet extends ConsumerWidget {
  /// Creates the sheet for [kind].
  const new({required this.kind, super.key});

  /// What is being photographed.
  final PhotoKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(photoScanControllerProvider);
    ref.listen(photoScanControllerProvider.select((v) => v.medicine), (
      _,
      medicine,
    ) {
      if (kind == PhotoKind.medicine && medicine != null) {
        Navigator.of(context).pop(medicine);
      }
    });

    final isPantry = kind == PhotoKind.pantry;
    // Out of attempts: the ad sheet opens by itself, and the same picture is
    // read again once the reward is in.
    ref.listen(photoScanControllerProvider.select((v) => v.error), (_, error) {
      final controller = ref.read(photoScanControllerProvider.notifier);
      if (controller.retriedAfterAd) return;
      if (!(serverRefusal(error)?.outOfAttempts ?? false)) return;
      unawaited(
        offerAdThenRetry(context, AdKind.scan, controller.retryRefused),
      );
    });
    // The balance or the pace, said as the server said it (meter.ts).
    final refusal = serverRefusal(view.error);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ZadSpacing.xl),
        child: switch (view.stage) {
          ScanStage.idle => _Pick(kind: kind),
          ScanStage.working => const _Working(),
          // A medicine reading leaves the sheet the moment it lands.
          ScanStage.ready when !isPantry => const _Working(),
          ScanStage.unreadable => _Retry(
            kind: kind,
            title: isPantry
                ? context.l10n.photoScanNoItems
                : context.l10n.photoScanBoxUnreadable,
            message: isPantry
                ? context.l10n.photoScanNoItemsHint
                : context.l10n.photoScanBoxHint,
            tone: ZadEmptyTone.waiting,
          ),
          ScanStage.failed => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _Retry(
                kind: kind,
                title: refusal == null
                    ? context.l10n.photoScanNoServer
                    : refusalTitle(context.l10n, refusal),
                message: refusal != null
                    ? refusalMessage(context.l10n, refusal)
                    : isServerUnavailable(view.error)
                    ? context.l10n.edgeServerUnavailable
                    : context.l10n.photoScanNoServerHint,
                tone: refusal != null
                    ? ZadEmptyTone.waiting
                    : ZadEmptyTone.problem,
              ),
              if (offersPhotoFallback(refusal)) const PhotoFallbackActions(),
              // The balance ran out: an ad can bring an attempt (٨ب.٢).
              if (refusal?.outOfAttempts ?? false) ...<Widget>[
                const SizedBox(height: ZadSpacing.md),
                AdOrPremiumActions(
                  kind: AdKind.scan,
                  onEarned: () {
                    final controller = ref.read(
                      photoScanControllerProvider.notifier,
                    );
                    final container = ProviderScope.containerOf(
                      context,
                      listen: false,
                    );
                    unawaited(
                      retryStateAfterAd(
                        run: controller.retryRefused,
                        error: () =>
                            container.read(photoScanControllerProvider).error,
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
          ScanStage.ready => _PantryReading(view: view),
        },
      ),
    );
  }
}

class _Pick extends ConsumerWidget {
  const new({required this.kind});

  final PhotoKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(photoScanControllerProvider.notifier);
    final isPantry = kind == PhotoKind.pantry;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Center(
          child: ZadSheetHero(
            art: ZadArt.icon(
              isPantry ? ZadIconArt.pantry : ZadIconArt.pill,
              size: 64,
            ),
            title: isPantry
                ? context.l10n.photoScanPantryTitle
                : context.l10n.photoScanBoxTitle,
            line: isPantry
                ? context.l10n.photoScanPantryLine
                : context.l10n.photoScanBoxLine,
          ),
        ),
        const SizedBox(height: ZadSpacing.xl),
        const EmptyPhotosOffer(margin: EdgeInsets.only(bottom: ZadSpacing.md)),
        FilledButton.icon(
          onPressed: () => controller.scan(kind, ReceiptImageSource.camera),
          icon: const Icon(ZadIcons.scan),
          label: Text(context.l10n.scanOpenCamera),
        ),
        const SizedBox(height: ZadSpacing.md),
        OutlinedButton.icon(
          onPressed: () => controller.scan(kind, ReceiptImageSource.gallery),
          icon: const Icon(ZadIcons.inventory),
          label: Text(context.l10n.scanFromGallery),
        ),
        // Every medicine photo starts here: a whole prescription, or a box
        // to be told about and not added.
        if (!isPantry) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: TextButton(
                  key: const ValueKey<String>('medicine-photo-prescription'),
                  onPressed: () => _instead(
                    context,
                    (c) => showDocumentScanSheet(c, DocumentKind.prescription),
                  ),
                  child: Text(context.l10n.camSheetPrescription),
                ),
              ),
              Expanded(
                child: TextButton(
                  key: const ValueKey<String>('medicine-photo-identify'),
                  onPressed: () =>
                      _instead(context, ZadScreens.showMedicineScanHome),
                  child: Text(context.l10n.msHomeTitle),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Closes this sheet and opens [other] over the page it stood on.
void _instead(BuildContext context, OpenScreen other) {
  final navigator = Navigator.of(context);
  final page = navigator.context;
  navigator.pop();
  unawaited(other(page));
}

class _Working extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      ZadArtLoading(art: ZadArt.icon(ZadIconArt.camera, size: 64)),
      Text(
        context.l10n.photoScanReading,
        style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
      ),
      const SizedBox(height: ZadSpacing.lg),
      // One ad with every reading (owner 2026-12-06); nothing to tap here.
      const ZadAiWaitAd(),
      const SizedBox(height: ZadSpacing.lg),
    ],
  );
}

class _Retry extends ConsumerWidget {
  const new({
    required this.kind,
    required this.title,
    required this.message,
    required this.tone,
  });

  final PhotoKind kind;
  final String title;
  final String message;
  final ZadEmptyTone tone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = tone == ZadEmptyTone.problem
        ? ZadColors.terracottaRust
        : ZadColors.mustardOchre;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Center(
          child: ZadSheetHero(
            art: ZadArt.icon(
              kind == PhotoKind.pantry ? ZadIconArt.pantry : ZadIconArt.pill,
              size: 64,
            ),
            title: title,
            line: message,
            tint: accent,
          ),
        ),
        const SizedBox(height: ZadSpacing.xl),
        FilledButton(
          onPressed: () => ref
              .read(photoScanControllerProvider.notifier)
              .scan(kind, ReceiptImageSource.camera),
          child: Text(context.l10n.scanAgain),
        ),
        const SizedBox(height: ZadSpacing.sm),
        TextButton(
          onPressed: ref.read(photoScanControllerProvider.notifier).reset,
          child: Text(context.l10n.scanOtherPhoto),
        ),
      ],
    );
  }
}

/// The items a pantry photo showed, each with a tick.
class _PantryReading extends ConsumerWidget {
  const new({required this.view});

  final PhotoScanView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(photoScanControllerProvider.notifier);
    final busy = view.isSaving;
    final count = view.ticked.length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Center(
          child: ZadSheetHero(
            art: ZadArt.icon(ZadIconArt.pantry, size: 64),
            title: context.l10n.photoScanFound(view.items.length),
            line: context.l10n.photoScanFoundLine,
          ),
        ),
        const SizedBox(height: ZadSpacing.md),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: SingleChildScrollView(
            child: Column(
              children: <Widget>[
                for (final (i, item) in view.items.indexed)
                  CheckboxListTile(
                    value: !view.excluded.contains(i),
                    onChanged: busy ? null : (_) => controller.toggleItem(i),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    dense: true,
                    title: Text(item.name, style: ZadType.bodyMedium),
                    subtitle: Text(
                      <String>[
                        '${item.quantity} ${unitText(context.l10n, item.unit)}',
                        if (item.category case final c? when c.isNotEmpty) c,
                      ].join('  •  '),
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ),
                // Inside the scrolling list, after the answer, never beside
                // the save button.
                const ZadInlineAd(),
              ],
            ),
          ),
        ),
        const SizedBox(height: ZadSpacing.xl),
        FilledButton(
          onPressed: busy || count == 0
              ? null
              : () => _save(context, controller.savePantry),
          child: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.l10n.photoScanSave(count)),
        ),
        const SizedBox(height: ZadSpacing.sm),
        TextButton(
          onPressed: busy ? null : controller.reset,
          child: Text(context.l10n.scanAgain),
        ),
      ],
    );
  }

  Future<void> _save(BuildContext context, Future<bool> Function() save) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final saved = await save();
    // Said on the screen underneath, which outlives this sheet.
    final said = pantryPhotoMessage(
      l,
      container.read(photoScanControllerProvider).lastIntake,
    );
    if (said != null) messenger?.showSnackBar(SnackBar(content: Text(said)));
    if (saved) await HapticFeedback.mediumImpact();
    if (navigator.mounted) navigator.pop();
  }
}

/// What a pantry photo did, in one line.
String? pantryPhotoMessage(ZadL10n l, PantryIntakeResult? intake) {
  if (intake == null) return null;
  if (intake.failed) {
    return l.photoScanPartial;
  }
  final parts = <String>[
    if (intake.added > 0) l.photoScanAdded(intake.added),
    if (intake.toppedUp > 0) l.photoScanTopped(intake.toppedUp),
    if (intake.ticked > 0) l.photoScanTicked(intake.ticked),
  ];
  if (parts.isEmpty) return null;
  return l.photoScanDone(parts.join(l.listSeparator));
}
