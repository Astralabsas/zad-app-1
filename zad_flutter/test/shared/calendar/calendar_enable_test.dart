// The switch asks the phone to READ the calendar only: permission_handler
// refuses without a dialog unless the app may also write (nobody could turn
// this on before 1.4.5).

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/calendar/calendar_sync.dart';

void main() {
  test('the manifest asks to read the calendar and never to write it', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android.permission.READ_CALENDAR'));
    expect(manifest, isNot(contains('WRITE_CALENDAR')));
  });

  for (final (access, on) in <(String, bool)>[
    ('granted', true),
    ('denied', false),
    ('blocked', false),
  ]) {
    testWidgets('$access: the switch is ${on ? 'on' : 'off'}', (tester) async {
      final calls = <String>[];
      var settings = 0;
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(const MethodChannel('zad/calendar'), (
          call,
        ) async {
          calls.add(call.method);
          return call.method == 'upcoming' ? <Object?>[] : access;
        })
        ..setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/permissions/methods'),
          (call) async {
            if (call.method == 'openAppSettings') settings++;
            return true;
          },
        );
      addTearDown(() {
        messenger
          ..setMockMethodCallHandler(const MethodChannel('zad/calendar'), null)
          ..setMockMethodCallHandler(
            const MethodChannel('flutter.baseflow.com/permissions/methods'),
            null,
          );
      });
      final box = (await tester.runAsync(
        () => Hive.openBox<String>('cal_$access', bytes: Uint8List(0)),
      ))!;
      addTearDown(() => tester.runAsync(box.close));
      final sent = <Map<String, Object?>>[];
      late WidgetRef ref;
      late BuildContext context;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(
              ZadLocalStore(
                outbox: box,
                transactions: box,
                documents: box,
                chat: box,
                inventory: box,
                shopping: box,
                pharmacy: box,
                subscriptions: box,
                device: box,
              ),
            ),
            calendarPostProvider.overrideWithValue((body) async {
              sent.add(body);
            }),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            home: Consumer(
              builder: (c, r, _) {
                context = c;
                ref = r;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final result = ref.read(calendarSyncProvider).enable(context);
      await tester.pumpAndSettle();
      expect(calls, isEmpty, reason: 'nothing is asked before the yes');
      await tester.tap(find.text('موافق'));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(await tester.runAsync(() => result), on);
      await tester.pumpAndSettle();
      expect(calls.first, 'request');
      expect(ref.read(calendarSyncProvider).isOn, on);
      expect(sent.length, on ? 1 : 0);
      expect(settings, access == 'blocked' ? 1 : 0);
    });
  }
}
