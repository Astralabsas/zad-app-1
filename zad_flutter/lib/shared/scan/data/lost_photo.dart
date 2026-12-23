/// The photograph that outlives the app: Android may close Zad while the
/// camera app is open, and `image_picker` then hands the picture to the next
/// start instead of to the call that asked for it.
library;

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';

const String _purposeKey = 'photo_for';
const String _atKey = 'photo_for_at';

/// An older note is about a photo the customer has long moved past.
const Duration _keptFor = Duration(days: 1);

/// What the open camera is for. Nothing here throws: a note that cannot be
/// kept must not stop the photo.
class LostPhotoNote {
  /// Creates the note over the device's box.
  const new(this._box, this._now);

  final Box<String> Function() _box;
  final DateTime Function() _now;

  /// The camera is about to open for [purpose].
  Future<void> remember(PhotoPurpose purpose) async {
    try {
      await _box().putAll(<String, String>{
        _purposeKey: purpose.name,
        _atKey: _now().toUtc().toIso8601String(),
      });
    } on Object {
      // Not remembered: the photo is only lost if Android also closes the app.
    }
  }

  /// The camera came back.
  Future<void> clear() async {
    try {
      await _box().deleteAll(<String>[_purposeKey, _atKey]);
    } on Object {
      // A left note costs one empty look on the next start.
    }
  }

  /// What a camera that never came back was for, once.
  Future<PhotoPurpose?> take() async {
    try {
      final name = _box().get(_purposeKey);
      final at = DateTime.tryParse(_box().get(_atKey) ?? '');
      if (name == null) return null;
      await clear();
      if (at == null || _now().difference(at) > _keptFor) return null;
      return PhotoPurpose.values.asNameMap()[name];
    } on Object {
      return null;
    }
  }
}

/// The note on this phone.
final lostPhotoNoteProvider = Provider<LostPhotoNote>(
  (ref) => LostPhotoNote(
    () => ref.read(localStoreProvider).device,
    () => ref.read(nowProvider)(),
  ),
);

/// The picture Android kept for us, or null. Android only.
final lostPhotoProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => () async {
    final lost = await ImagePicker().retrieveLostData();
    final file = lost.files?.firstOrNull;
    return await file?.readAsBytes();
  },
);
