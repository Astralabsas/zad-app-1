/// The one door to the phone's camera: ask for the permission, and when the
/// phone says no, say so with the way out. Without it every caller read the
/// refusal as a bad photo or a dead server.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart' as handler;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/navigation/root_navigator.dart';

/// The camera permission.
abstract interface class CameraPermission {
  /// Asks; a permission already given answers at once.
  Future<handler.PermissionStatus> request();

  /// The app's page in the phone's settings.
  Future<void> openSettings();
}

class _PhoneCameraPermission implements CameraPermission {
  const new();

  @override
  Future<handler.PermissionStatus> request() =>
      handler.Permission.camera.request();

  @override
  Future<void> openSettings() async {
    await handler.openAppSettings();
  }
}

/// The phone's camera permission.
final cameraPermissionProvider = Provider<CameraPermission>(
  (ref) => const _PhoneCameraPermission(),
);

/// True when the camera may open. Otherwise the customer has been told.
Future<bool> askForCamera(Ref ref) async {
  final permission = ref.read(cameraPermissionProvider);
  final navigator = ref.read(rootNavigatorProvider);
  if ((await permission.request()).isGranted) return true;
  final context = navigator.currentState?.overlay?.context;
  if (context == null || !context.mounted) return false;
  await showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      icon: const Icon(Icons.no_photography_outlined),
      title: Text(dialog.l10n.camBlockedTitle),
      content: Text(dialog.l10n.camBlockedBody),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(dialog.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(dialog).pop();
            unawaited(permission.openSettings());
          },
          child: Text(dialog.l10n.camOpenSettings),
        ),
      ],
    ),
  );
  return false;
}
