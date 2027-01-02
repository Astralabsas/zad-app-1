import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/private_space/application/private_space_controller.dart';
import 'package:zad/features/private_space/domain/private_entry.dart';
import 'package:zad/features/private_space/presentation/private_space_open.dart';
import 'package:zad/features/private_space/presentation/private_space_screen.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

/// Records what the space asked the controller to do.
class _Space extends PrivateSpaceController {
  new(this.view);

  final PrivateSpaceState view;
  final List<String> calls = <String>[];

  @override
  PrivateSpaceState build() => view;

  @override
  void lock() => calls.add('lock');

  @override
  String? get recoveryKey => 'KEY-1234';

  @override
  String newId() => 'new1';

  @override
  Future<bool> save(PrivateEntry entry) async {
    calls.add('save:${entry.text}');
    return true;
  }

  @override
  Future<bool> remove(String id) async {
    calls.add('remove:$id');
    return true;
  }

  @override
  Future<bool> wipe() async {
    calls.add('wipe');
    return true;
  }

  @override
  Future<void> setSupplyReminder({required bool on}) async {
    calls.add('supply:$on');
  }
}

final PrivateEntry _note = PrivateEntry(
  id: 'n1',
  kind: PrivateKind.note,
  text: 'قديمة',
  day: DateTime.utc(2026, 12),
);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  late _Space space;

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          privateSpaceControllerProvider.overrideWith(
            () => space = _Space(
              PrivateSpaceState(PrivateStage.open, entries: [_note]),
            ),
          ),
          nowProvider.overrideWithValue(() => DateTime.utc(2026, 12, 5, 12)),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: const PrivateSpaceOpen(),
        ),
      ),
    );
    await tester.pump();
  }

  Finder inDialog(Type type) => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(type),
  );

  testWidgets('the lock button locks the space', (tester) async {
    await pump(tester);
    await tester.tap(find.byIcon(Icons.lock_outline));
    await tester.pump();
    expect(space.calls, ['lock']);
  });

  testWidgets('the menu shows the recovery key', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(PopupMenuButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuItem<int>).first);
    await tester.pumpAndSettle();
    expect(find.byType(RecoveryKeyBox), findsOneWidget);
    expect(space.calls, isEmpty);
  });

  testWidgets('deleting the space asks first, then wipes it', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(PopupMenuButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuItem<int>).last);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(space.calls, isEmpty);
    await tester.tap(inDialog(FilledButton));
    await tester.pumpAndSettle();
    expect(space.calls, ['wipe']);
  });

  testWidgets('the add button opens the entry dialog and saves the note', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('psText')), 'ملاحظة');
    await tester.tap(inDialog(FilledButton));
    await tester.pumpAndSettle();
    expect(space.calls, ['save:ملاحظة']);
  });

  testWidgets('tapping an entry opens it for editing with its text', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('قديمة'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('psText')))
          .controller
          ?.text,
      'قديمة',
    );
    expect(space.calls, isEmpty);
  });

  testWidgets('the bin on an entry asks first, then removes it', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(space.calls, isEmpty);
    await tester.tap(inDialog(FilledButton));
    await tester.pumpAndSettle();
    expect(space.calls, ['remove:n1']);
  });

  testWidgets('the supply switch on the cycle tab reports its new value', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byType(Tab).at(3));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(space.calls, ['supply:true']);
  });
}
