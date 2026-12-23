/// The camera sheet Home's camera button opens: everything زاد reads from a
/// photo, two in a row. Part of the scan feature.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/worlds/art/art.dart';

/// What the camera sheet was asked for.
enum ZadCameraChoice {
  /// مسح مخزون.
  inventory,

  /// مسح فاتورة.
  receipt,

  /// روشتة (الشريحة ٢١).
  prescription,

  /// جدول حصص (الشريحة ٢١).
  timetable,

  /// علبة دوا: the pharmacy's own «صوّر الدوا».
  medicine,

  /// جهاز السكر.
  meter,
}

/// Asks which photo; null when it was closed.
Future<ZadCameraChoice?> showZadCameraSheet(BuildContext context) =>
    showModalBottomSheet<ZadCameraChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: ZadColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _CameraSheet(),
    );

class _CameraSheet extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final choices = <(ZadCameraChoice, String, ZadIconArt)>[
      (ZadCameraChoice.receipt, l.txScanReceipt, ZadIconArt.receipt),
      (ZadCameraChoice.inventory, l.pantryPhoto, ZadIconArt.pantry),
      (ZadCameraChoice.medicine, l.phPhoto, ZadIconArt.pill),
      (ZadCameraChoice.meter, l.glPhotoSugar, ZadIconArt.blood),
      (
        ZadCameraChoice.prescription,
        l.camSheetPrescription,
        ZadIconArt.prescription,
      ),
      (ZadCameraChoice.timetable, l.camSheetTimetable, ZadIconArt.school),
    ];
    Widget button(int i) => Expanded(
      child: _SheetButton(
        key: ValueKey<String>('camera-${choices[i].$1.name}'),
        text: choices[i].$2,
        art: choices[i].$3,
        onTap: () => Navigator.of(context).pop(choices[i].$1),
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(22, 0, 22, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l.camSheetTitle,
              textAlign: TextAlign.center,
              style: ZadType.titleLarge,
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < choices.length; i += 2) ...<Widget>[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: <Widget>[button(i), button(i + 1)],
                ),
              ),
              const SizedBox(height: 10),
            ],
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  l.camSheetCancel,
                  style: TextStyle(color: ZadColors.inkMuted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One photo: its drawing over its name.
class _SheetButton extends StatelessWidget {
  const new({
    required this.text,
    required this.art,
    required this.onTap,
    super.key,
  });

  final String text;
  final ZadIconArt art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZadPressable(
    scale: 0.96,
    onPressed: onTap,
    semanticLabel: text,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: <Widget>[
          ZadArt.icon(art, size: 36),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: ZadType.labelLarge.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    ),
  );
}
