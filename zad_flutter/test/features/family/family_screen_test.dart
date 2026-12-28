// What each state offers: someone with no family can start one or join by
// code; a member sees the family; only an admin gets the controls over
// someone else's row; and a refusal is said, not swallowed.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_chat_screen.dart';
import 'package:zad/features/family/presentation/family_screen.dart';
import 'package:zad/features/family/presentation/family_sections.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

import '../../support/quiet_household.dart';

class _Family extends FamilyController {
  new(this.initial);

  final FamilyView initial;
  final List<String> calls = <String>[];

  @override
  FamilyView build() => initial;

  @override
  Future<void> refresh() async {}

  @override
  Future<bool> create({String? alias}) async {
    calls.add('create:$alias');
    return true;
  }

  @override
  Future<bool> join({required String code, String? alias}) async {
    calls.add('join:$code');
    // What the controller does on a refusal.
    state = state.copyWith(failure: FamilyFailure.invalidCode);
    return false;
  }
}

class _Life extends FamilyLifeController {
  new(this.messages);

  final List<FamilyMessage> messages;

  @override
  FamilyLifeView build() =>
      FamilyLifeView(isLoading: false, messages: messages);

  @override
  Future<void> refresh() async {}
}

Family _family({required String myRole}) => Family(
  id: 'f1',
  inviteCode: 'ZAD-1A2B3C4D5E',
  members: <FamilyMember>[
    FamilyMember(
      id: 'm1',
      userId: 'me',
      role: FamilyRole.fromWire(myRole),
      alias: 'بابا',
    ),
    const FamilyMember(
      id: 'm2',
      userId: 'kid',
      role: FamilyRole.child,
      alias: 'سارة',
    ),
  ],
);

void main() {
  late _Family fake;
  late Directory dir;
  late ZadLocalStore store;

  // The shared-life tabs read the device's cache. Opened here, never inside
  // testWidgets: a Hive write under the fake clock never completes.
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_family_test');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(
    WidgetTester tester,
    FamilyStatus status, {
    Widget home = const FamilySectionScreen(
      section: FamilySection.members,
      showFinancials: true,
    ),
    List<FamilyMessage>? messages,
    _Life? life,
    bool? kidsMode,
  }) async {
    fake = _Family(FamilyView(status: status, userId: 'me'));
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          ...quietOrbOverrides,
          familyControllerProvider.overrideWith(() => fake),
          if (life != null)
            familyLifeControllerProvider.overrideWith(() => life)
          else if (messages != null)
            familyLifeControllerProvider.overrideWith(() => _Life(messages)),
          if (kidsMode != null)
            kidsModeActiveProvider.overrideWithValue(kidsMode),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          localStoreProvider.overrideWithValue(store),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          // The world's scene loops forever; reduced motion keeps it still.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Directionality(textDirection: TextDirection.rtl, child: home),
        ),
      ),
    );
  }

  /// The in-family tabs open a realtime channel; closing it schedules the
  /// client's 50s disconnect, and that disconnect its own 6s close timeout —
  /// both have to run before the test ends.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 51));
    await tester.pump(const Duration(seconds: 7));
  }

  testWidgets('no family: start one, or open the join dialog', (tester) async {
    await pump(tester, const NoFamily(), home: const FamilyScreen());

    await tester.tap(find.byKey(const ValueKey<String>('family-start')));
    await tester.pump();
    expect(fake.calls, <String>['create:null']);

    await tester.tap(find.byKey(const ValueKey<String>('family-join')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsWidgets);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byWidgetPredicate(
          (w) => w is TextField && w.textDirection == TextDirection.ltr,
        ),
      ),
      'ZAD-1A2B3C4D5E',
    );
    await tester.pump();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pump();
    expect(fake.calls, <String>['create:null', 'join:ZAD-1A2B3C4D5E']);
    // The refusal is said.
    await tester.pump();
    expect(
      find.text(familyFailureMessage(FamilyFailure.invalidCode)),
      findsOneWidget,
    );
  });

  testWidgets('an admin does not manage their own row', (tester) async {
    await pump(tester, InFamily(_family(myRole: 'admin')));

    expect(find.text('مدير'), findsOneWidget);
    expect(find.text('ابن/ابنة'), findsOneWidget);

    await tester.tap(find.text('بابا'));
    await tester.pumpAndSettle();
    expect(find.text('مدير العيلة'), findsOneWidget, reason: 'the sheet');
    expect(find.text('شيله من العيلة'), findsNothing);
    await unmount(tester);
  });

  testWidgets('a member sees the family but none of the controls', (
    tester,
  ) async {
    await pump(tester, InFamily(_family(myRole: 'member')));

    expect(find.textContaining('ZAD-'), findsNothing);

    await tester.tap(find.text('سارة'));
    await tester.pumpAndSettle();
    expect(find.text('الدور في العيلة'), findsNothing);
    expect(find.text('شيله من العيلة'), findsNothing);
    await unmount(tester);
  });

  testWidgets('an admin tapping a member gets the role choices', (
    tester,
  ) async {
    await pump(tester, InFamily(_family(myRole: 'admin')));

    await tester.tap(find.text('سارة'));
    await tester.pumpAndSettle();
    // The role choices live on the About tab, below the header.
    await tester.tap(find.byKey(const ValueKey<String>('profile-tab-2')));
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('الدور في العيلة'));
    expect(find.text('الدور في العيلة'), findsOneWidget);
    await _scrollTo(tester, find.text('شيله من العيلة'));
    expect(find.text('شيله من العيلة'), findsOneWidget);
    await unmount(tester);
  });

  test('a default alias does not name the family', () {
    Family led(String alias) => Family(
      id: 'f1',
      inviteCode: 'ZAD-1',
      members: <FamilyMember>[
        FamilyMember(
          id: 'm1',
          userId: 'me',
          role: FamilyRole.admin,
          alias: alias,
        ),
      ],
    );
    expect(familyOwnerAlias(led('بابا')), 'بابا');
    expect(familyOwnerAlias(led('رب الأسرة')), isNull);
    expect(familyOwnerAlias(led('  ')), isNull);
  });

  testWidgets('the chat tools sit behind one named door', (tester) async {
    await pump(
      tester,
      InFamily(_family(myRole: 'admin')),
      home: const FamilyChatScreen(),
    );
    // The fake server's refusal sits over the composer as a snack bar.
    ScaffoldMessenger.of(tester.element(find.byTooltip('أدوات الشات')))
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
    expect(find.text('نداء طوارئ'), findsNothing);
    await tester.tap(find.byTooltip('أدوات الشات'));
    await tester.pumpAndSettle();
    for (final tool in <String>[
      'ردود سريعة',
      'طلب مصروف',
      'تصويت',
      'نداء طوارئ',
    ]) {
      expect(find.text(tool), findsOneWidget);
    }
    await unmount(tester);
  });

  testWidgets('the empty chat fits a short screen', (tester) async {
    await pump(
      tester,
      InFamily(_family(myRole: 'admin')),
      home: const FamilyChatScreen(),
    );
    await tester.binding.setSurfaceSize(const Size(400, 560));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('kid card counts and lists only pending purchase requests', (
    tester,
  ) async {
    await pump(
      tester,
      InFamily(_family(myRole: 'admin')),
      home: const FamilySectionScreen(
        section: FamilySection.kids,
        showFinancials: true,
      ),
      messages: const <FamilyMessage>[
        FamilyMessage(
          id: 'r1',
          senderId: 'm2',
          message: 'طلب معلق',
          type: FamilyMessageType.purchaseRequest,
          metadata: '{"status":"PENDING","amount":50}',
        ),
        FamilyMessage(
          id: 'r2',
          senderId: 'm2',
          message: 'طلب مقبول',
          type: FamilyMessageType.purchaseRequest,
          metadata: '{"status":"APPROVED","amount":30}',
        ),
        FamilyMessage(
          id: 'r3',
          senderId: 'm2',
          message: 'طلب مرفوض',
          type: FamilyMessageType.purchaseRequest,
          metadata: '{"status":"REJECTED","amount":20}',
        ),
      ],
    );
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('الطلبات المعلقة (1)'));
    expect(find.text('الطلبات المعلقة (1)'), findsOneWidget);
    expect(find.text('طلب معلق'), findsOneWidget);
    expect(find.text('طلب مقبول'), findsNothing);
    expect(find.text('طلب مرفوض'), findsNothing);
    await unmount(tester);
  });

  testWidgets('child or kids mode hides leave/delete family and add-person +', (
    tester,
  ) async {
    // Child on home screen: no «+» add tile.
    await pump(
      tester,
      InFamily(_family(myRole: 'child')),
      home: const FamilyScreen(showFinancials: false),
      life: _Life(const <FamilyMessage>[]),
      kidsMode: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final l = tester.element(find.byType(FamilyScreen)).l10n;
    expect(find.text(l.familyAddLabel), findsNothing);

    // Child on members tab: no leave button.
    await pump(
      tester,
      InFamily(_family(myRole: 'child')),
      life: _Life(const <FamilyMessage>[]),
      kidsMode: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(l.ftbLeaveFamilyButton), findsNothing);
    expect(find.text(l.ftbDeleteFamilyButton), findsNothing);

    // Sole admin on a parent phone in kids mode: no «+», no delete/leave.
    const soleFamily = Family(
      id: 'f1',
      inviteCode: 'ZAD-1A2B3C4D5E',
      members: <FamilyMember>[
        FamilyMember(
          id: 'm1',
          userId: 'me',
          role: FamilyRole.admin,
          alias: 'بابا',
        ),
      ],
    );
    await pump(
      tester,
      const InFamily(soleFamily),
      home: const FamilyScreen(showFinancials: false),
      life: _Life(const <FamilyMessage>[]),
      kidsMode: true,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(l.familyAddLabel), findsNothing);

    await pump(
      tester,
      const InFamily(soleFamily),
      life: _Life(const <FamilyMessage>[]),
      kidsMode: true,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(l.ftbDeleteFamilyButton), findsNothing);
    expect(find.text(l.ftbLeaveFamilyButton), findsNothing);

    // Admin outside kids mode keeps both.
    await pump(
      tester,
      InFamily(_family(myRole: 'admin')),
      home: const FamilyScreen(),
      life: _Life(const <FamilyMessage>[]),
      kidsMode: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(l.familyAddLabel), findsOneWidget);

    await pump(
      tester,
      InFamily(_family(myRole: 'admin')),
      life: _Life(const <FamilyMessage>[]),
      kidsMode: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await _scrollTo(tester, find.text(l.ftbLeaveFamilyButton));
    expect(find.text(l.ftbLeaveFamilyButton), findsOneWidget);
    await unmount(tester);
  });
}

/// Drags the page's scrollable in steps until [target] is built. The profile
/// body is a lazy ListView, so an off-screen child does not exist yet and
/// scrollUntilVisible cannot start from it. Bounded so a missing widget fails.
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 20 && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }
}
