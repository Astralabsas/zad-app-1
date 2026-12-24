/// Offers back the photograph taken while Android closed the app, and reads it
/// as the button that opened the camera would have.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_screen.dart';
import 'package:zad/features/pharmacy/presentation/medicine_scan_home.dart';
import 'package:zad/features/scan/presentation/camera_screen.dart';
import 'package:zad/features/scan/presentation/document_scan_sheet.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/scan/data/lost_photo.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';
import 'package:zad/shared/scan/domain/scanned_document.dart';

/// Looks once; says nothing when no photo was lost. Never throws.
Future<void> offerLostPhoto(BuildContext context, WidgetRef ref) async {
  try {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final purpose = await ref.read(lostPhotoNoteProvider).take();
    if (purpose == null) return;
    final photo = await ref.read(lostPhotoProvider)();
    if (photo == null || !context.mounted) return;
    final read = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: const Icon(Icons.photo_camera_outlined),
        title: Text(dialog.l10n.camLostTitle),
        content: Text(dialog.l10n.camLostBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(dialog.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(dialog.l10n.camLostRead),
          ),
        ],
      ),
    );
    if (read != true || !context.mounted) return;
    await _open(context, purpose, photo);
  } on Object catch (e) {
    debugPrint('[camera] lost photo not offered: $e');
  }
}

Future<void> _open(
  BuildContext context,
  PhotoPurpose purpose,
  Uint8List photo,
) {
  Future<void> camera(CameraMode mode) =>
      showCameraScreen(context, mode, image: photo);
  Future<void> medicines({required bool box}) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => MedicineScanHome(photo: (image: photo, box: box)),
        ),
      );
  return switch (purpose) {
    PhotoPurpose.receipt => camera(CameraMode.receipt),
    PhotoPurpose.pantry => camera(CameraMode.inventory),
    PhotoPurpose.medicine => camera(CameraMode.pharmacy),
    PhotoPurpose.prescription => showDocumentScanSheet(
      context,
      DocumentKind.prescription,
      image: photo,
    ),
    PhotoPurpose.timetable => showDocumentScanSheet(
      context,
      DocumentKind.timetable,
      image: photo,
    ),
    PhotoPurpose.meter => showGlucoseScreen(context, photo: true, image: photo),
    PhotoPurpose.medicineLookup => medicines(box: true),
    PhotoPurpose.prescriptionPrices => medicines(box: false),
  };
}
