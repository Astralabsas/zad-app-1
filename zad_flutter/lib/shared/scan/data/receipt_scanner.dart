/// Getting a photograph of a receipt, and getting it read.
///
/// Both halves sit behind interfaces so the controller can be tested without a
/// camera and without a network — neither exists in a widget test, and a scan
/// path that can only be exercised by hand on a phone is a scan path nobody
/// checks after the first time.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/scan/data/lost_photo.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';
import 'package:zad/shared/scan/presentation/camera_door.dart';

/// Where the photograph comes from.
enum ReceiptImageSource {
  /// The phone's camera app.
  camera,

  /// An image already on the device — a receipt the customer was emailed, or a
  /// screenshot of a bank notification.
  gallery,
}

/// Produces one still image.
abstract interface class ReceiptCamera {
  /// Returns the JPEG bytes, or null when the customer backed out. [purpose]
  /// is what a camera photo is for, kept in case Android closes the app.
  Future<Uint8List?> capture(
    ReceiptImageSource source, {
    PhotoPurpose? purpose,
  });
}

/// The real camera, over `image_picker`.
class ImagePickerCamera implements ReceiptCamera {
  /// Creates a camera.
  new({
    ImagePicker? picker,
    this.edge = maxEdge,
    this.jpegQuality = quality,
    this.allowed,
    this.note,
  }) : _picker = picker ?? ImagePicker();

  /// The camera for a meter's small LCD digits: 1024px / q70 smears them.
  /// Not larger: image tokens grow with the area and the free tier caps them.
  new sharp({Future<bool> Function()? allowed, LostPhotoNote? note})
    : this(edge: 1536, jpegQuality: 85, allowed: allowed, note: note);

  final ImagePicker _picker;

  /// This camera's longest edge and JPEG quality.
  final double edge;

  /// This camera's JPEG quality.
  final int jpegQuality;

  /// Asked before the camera opens; false means do not open it.
  final Future<bool> Function()? allowed;

  /// Where the open camera's purpose is kept.
  final LostPhotoNote? note;

  /// The longest edge, in pixels, and the JPEG quality.
  ///
  /// 1024 and 70 are the Kotlin client's numbers, not a guess:
  /// `ZadAiRepository.encodeBitmap` settled on them because 800px did not give
  /// the vision model enough resolution to read receipt and medicine-bottle
  /// text reliably, while q70 keeps the request well under the size limit. The
  /// two clients must send comparable images or they will not read the same
  /// receipt the same way.
  static const double maxEdge = 1024;

  /// JPEG quality, 0–100.
  static const int quality = 70;

  @override
  Future<Uint8List?> capture(
    ReceiptImageSource source, {
    PhotoPurpose? purpose,
  }) async {
    final ask = allowed;
    if (source == ReceiptImageSource.camera && ask != null && !await ask()) {
      return null;
    }
    final noted = source == ReceiptImageSource.camera ? purpose : null;
    if (noted != null) await note?.remember(noted);
    try {
      final file = await _picker.pickImage(
        source: source == ReceiptImageSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        maxWidth: edge,
        maxHeight: edge,
        imageQuality: jpegQuality,
      );
      if (file == null) return null;
      return await file.readAsBytes();
    } finally {
      if (noted != null) await note?.clear();
    }
  }
}

/// Reads a receipt image.
abstract interface class ReceiptScanner {
  /// Calls `zad-core-intelligence`'s `analyze_receipt` action.
  ///
  /// Throws on transport failure. The caller distinguishes that from a
  /// successful call that read nothing, because they need different words: one
  /// is "we could not reach the server", the other is "hold the camera
  /// steadier".
  Future<ScannedReceipt> scan({
    required String userId,
    required Uint8List image,
    String mimeType = 'image/jpeg',
  });
}

/// The real scanner.
class SupabaseReceiptScanner implements ReceiptScanner {
  /// Creates a scanner over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  /// The function that owns every vision action.
  ///
  /// Not `zad-ai-proxy`, which is dead code no client calls, and not
  /// `zad-brain`, which is the agent loop. Vision runs the Gemini key pool and
  /// never falls through to Groq — Groq rejects JSON mode on any request
  /// carrying an image, and this action needs structured JSON.
  static const String function = 'zad-core-intelligence';

  @override
  Future<ScannedReceipt> scan({
    required String userId,
    required Uint8List image,
    String mimeType = 'image/jpeg',
  }) async {
    final response = await invokeEdge(
      _client,
      function,
      body: <String, dynamic>{
        'action': 'analyze_receipt',
        'user_id': userId,
        'payload': <String, dynamic>{
          'image_base64': base64Encode(image),
          'mime_type': mimeType,
        },
      },
    );

    final data = response.data;
    if (data is! Map) {
      throw StateError(
        'analyze_receipt answered ${data.runtimeType}, not an object',
      );
    }
    return ScannedReceipt.fromJson(Map<String, dynamic>.from(data));
  }
}

/// The camera.
final receiptCameraProvider = Provider<ReceiptCamera>(
  (ref) => ImagePickerCamera(
    allowed: () => askForCamera(ref),
    note: ref.watch(lostPhotoNoteProvider),
  ),
);

/// The camera for a glucose meter's screen.
final meterCameraProvider = Provider<ReceiptCamera>(
  (ref) => ImagePickerCamera.sharp(
    allowed: () => askForCamera(ref),
    note: ref.watch(lostPhotoNoteProvider),
  ),
);

/// The vision call.
final receiptScannerProvider = Provider<ReceiptScanner>(
  (ref) => SupabaseReceiptScanner(ref.watch(supabaseClientProvider)),
);
