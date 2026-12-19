// The ringing screen: it hides the app, and both answers reach the phone.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/app/ring_overlay.dart';
import 'package:zad/shared/alerts/data/appointment_rings.dart';
import 'package:zad/shared/alerts/domain/appointment_ring.dart';

void main() {
  const notice = RingNotice(
    id: 'a1',
    title: 'سلمى: دكتور الأسنان',
    body: 'معادك الساعة 5:00',
    done: 'تمام',
    snooze: 'أجّل 10 دقايق',
  );

  testWidgets('covers the app, then «تمام» stops only this ring', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('zad/ring'),
      (c) async {
        calls.add(c);
        return null;
      },
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          builder: (_, child) => RingOverlay(child: child!),
          home: const Text('المتاح 5000'),
        ),
      ),
    );
    expect(find.text('تمام'), findsNothing);

    container.read(ringProvider.notifier).show(notice);
    await tester.pump();
    await tester.pump();
    expect(find.text('سلمى: دكتور الأسنان'), findsOneWidget);
    // Opaque: nothing of the app can be tapped or read behind it.
    expect(find.text('المتاح 5000').hitTestable(), findsNothing);
    expect(calls.map((c) => c.method), contains('shown'));

    await tester.tap(find.text('تمام'));
    await tester.pump();
    await tester.pump();
    expect(find.text('سلمى: دكتور الأسنان'), findsNothing);
    final dismiss = calls.singleWhere((c) => c.method == 'dismiss');
    expect(dismiss.arguments, <int>[notice.notificationId, notice.snoozeId]);
  });
}
