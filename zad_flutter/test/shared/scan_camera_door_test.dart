import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/navigation/root_navigator.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/presentation/camera_door.dart';

class _Permission implements CameraPermission {
  new(this.answer);

  final PermissionStatus answer;
  int settingsOpened = 0;

  @override
  Future<PermissionStatus> request() async => answer;

  @override
  Future<void> openSettings() async => settingsOpened++;
}

void main() {
  Future<ProviderContainer> app(
    WidgetTester tester,
    _Permission permission,
  ) async {
    final c = ProviderContainer(
      overrides: [cameraPermissionProvider.overrideWithValue(permission)],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: c.read(rootNavigatorProvider),
        locale: const Locale('en'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: const SizedBox.shrink(),
      ),
    );
    return c;
  }

  testWidgets('a refused camera is said, and nothing is returned', (
    tester,
  ) async {
    final permission = _Permission(PermissionStatus.denied);
    final c = await app(tester, permission);
    var done = false;
    Object? photo = 'unset';
    final capture = c
        .read(receiptCameraProvider)
        .capture(ReceiptImageSource.camera)
        .then((v) {
          done = true;
          photo = v;
        });
    await tester.pumpAndSettle();

    expect(find.text('Zad cannot use the camera'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await capture;
    expect(done, isTrue);
    expect(photo, isNull);
    expect(permission.settingsOpened, 0);
  });

  testWidgets('a blocked camera offers the app settings', (tester) async {
    final permission = _Permission(PermissionStatus.permanentlyDenied);
    final c = await app(tester, permission);
    final capture = c
        .read(meterCameraProvider)
        .capture(ReceiptImageSource.camera);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open the app settings'));
    await tester.pumpAndSettle();
    expect(await capture, isNull);
    expect(permission.settingsOpened, 1);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
