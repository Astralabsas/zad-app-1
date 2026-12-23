import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zad/app/lost_photo.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/scan/data/lost_photo.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';

/// Looks at the note while the camera is «open», then backs out.
class _Picker extends Fake implements ImagePicker {
  new(this.whileOpen);

  final void Function() whileOpen;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    whileOpen();
    return null;
  }
}

void main() {
  late Box<String> box;
  late LostPhotoNote note;

  setUp(() async {
    Hive.init('unused');
    box = await Hive.openBox<String>('device', bytes: Uint8List(0));
    note = LostPhotoNote(() => box, DateTime.now);
  });

  tearDown(Hive.close);

  test('the note lasts as long as the camera is open', () async {
    String? during;
    final camera = ImagePickerCamera(
      picker: _Picker(() => during = box.get('photo_for')),
      note: note,
    );

    await camera.capture(
      ReceiptImageSource.camera,
      purpose: PhotoPurpose.meter,
    );

    expect(during, 'meter');
    expect(box.isEmpty, isTrue);
  });

  testWidgets('a lost photo is offered once, then the note is gone', (
    tester,
  ) async {
    var asked = 0;
    await tester.runAsync(() => note.remember(PhotoPurpose.receipt));
    late WidgetRef ref;
    late BuildContext context;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          lostPhotoNoteProvider.overrideWithValue(note),
          lostPhotoProvider.overrideWithValue(() async {
            asked++;
            return Uint8List.fromList(<int>[1]);
          }),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Consumer(
            builder: (c, r, _) {
              context = c;
              ref = r;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    final first = offerLostPhoto(context, ref);
    await tester.pumpAndSettle();
    expect(find.text('Your photo is back'), findsOneWidget);
    expect(find.text('Read it'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await first;
    expect(box.isEmpty, isTrue);

    await offerLostPhoto(context, ref);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(asked, 1);
  });
}
