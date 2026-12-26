// Promo camera: the real Budget + Obligations screens in Saudi Arabic, 360x800 at 3x (1080x2400).
// Run from zad_flutter:
//   cp ../promo-shorts/salary/tools/obl_shots_test.dart test/visual/obl_shots_test.dart
//   SHOTS_OUT=../promo-shorts/salary/public/app flutter test test/visual/obl_shots_test.dart --dart-define=ZAD_SA=true
@Tags(['screens-png'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/wiring/screens_wiring.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/budget/presentation/budget_world.dart';
import 'package:zad/features/obligations/application/obligations_controller.dart';
import 'package:zad/features/obligations/domain/obligation.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/settings/domain/account_settings.dart';

import '../support/fonts.dart';
import '../support/quiet_household.dart';
import '../support/shell_harness.dart';

class _Settings extends SettingsController {
  @override
  SettingsView build() => const SettingsView(
    settings: AccountSettings(
      country: 'SA',
      currency: 'SAR',
      monthlyLimit: 12000,
    ),
  );
  @override
  Future<void> refresh({bool force = false}) async {}
}

const Family _family = Family(
  id: 'f1',
  inviteCode: 'ZAD-1A2B3C4D5E',
  members: <FamilyMember>[
    FamilyMember(id: 'm1', userId: 'user-1', role: FamilyRole.admin, alias: 'أبو فهد'),
    FamilyMember(id: 'm2', userId: 'um', role: FamilyRole.admin, alias: 'أم فهد'),
    FamilyMember(id: 'm3', userId: 'fahd', role: FamilyRole.child, alias: 'فهد'),
  ],
);

class _Family extends FamilyController {
  @override
  FamilyView build() =>
      const FamilyView(status: InFamily(_family), userId: 'user-1');
  @override
  Future<void> refresh() async {}
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => BudgetView(
    snapshot: BudgetSnapshot(
      userId: 'user-1',
      currency: 'SAR',
      timeZone: 'Asia/Riyadh',
      openingBalance: 12000,
      income: 12000,
      spent: 1400,
      committed: 6500,
      remaining: 10600,
      available: 4100,
      daysLeft: 18,
      cycleLengthDays: 30,
      threat: BudgetThreat.safe,
      unverifiedCount: 0,
      limitConfirmed: true,
      computedAt: DateTime.utc(2027, 1, 25),
      cycleStart: DateTime.utc(2027, 1, 1),
      cycleEnd: DateTime.utc(2027, 1, 31),
    ),
  );
  @override
  Future<void> refresh({bool force = false}) async {}
}

Obligation _obl(String id, String title, double amount, ObligationKind kind, int dueDay) =>
    Obligation(
      id: id,
      userId: 'user-1',
      title: title,
      amount: amount,
      kind: kind,
      dueDay: dueDay,
      recurrence: Recurrence.monthly,
      confirmed: true,
      active: true,
    );

class _Obligations extends ObligationsController {
  @override
  ObligationsView build() => ObligationsView(
    today: DateTime.utc(2027, 1, 25),
    items: <Obligation>[
      _obl('o1', 'قسط السيارة', 1850, ObligationKind.installment, 27),
      _obl('o2', 'قسط المكيف', 950, ObligationKind.installment, 27),
      _obl('o3', 'إيجار الشقة', 2500, ObligationKind.rent, 30),
      _obl('o4', 'مدرسة فهد', 1200, ObligationKind.tuition, 12),
    ],
  );
  @override
  Future<void> refresh({bool force = false}) async {}
}

void main() {
  final harness = ShellHarness();
  final out = Platform.environment['SHOTS_OUT'] ?? 'test/visual/out';

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await harness.open();
  });

  testWidgets('promo obligations shots', (tester) async {
    await loadZadFonts();
    debugDisableShadows = false;
    wireScreens();
    wireSlots();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (call) async => null,
        );
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final q = quietHouseholdOverrides;
    final container = harness.container(
      'user-1',
      household: [
        q[0], q[1], q[2], q[3], ...q.sublist(5),
        budgetControllerProvider.overrideWith(_Budget.new),
        obligationsControllerProvider.overrideWith(_Obligations.new),
        settingsControllerProvider.overrideWith(_Settings.new),
        familyControllerProvider.overrideWith(_Family.new),
        adsAllowedProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);

    Widget app() => UncontrolledProviderScope(
      container: container,
      child: RepaintBoundary(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ZadTheme.light(),
          locale: const Locale('ar', 'SA'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const BudgetWorld(showBack: false, showTitle: true),
        ),
      ),
    );

    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    void boxes(String shot) {
      for (final e in find.byType(Text).evaluate()) {
        final t = (e.widget as Text).data ?? '';
        if (!RegExp('المتاح|محجوز|4,100|6,500|السيارة|المكيف|إجمالي|مستحق|بعد').hasMatch(t)) {
          continue;
        }
        final b = e.renderObject! as RenderBox;
        final r = b.localToGlobal(Offset.zero) & b.size;
        debugPrint(
          'BOX $shot "$t" ${(r.left * 3).round()},${(r.top * 3).round()},${(r.right * 3).round()},${(r.bottom * 3).round()}',
        );
      }
    }

    Future<void> shot(String name) async {
      await settle();
      expect(tester.takeException(), isNull);
      boxes(name);
      await tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).first,
        );
        final image = await boundary.toImage(pixelRatio: 3);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        debugPrint('SIZE $name ${image.width}x${image.height}');
        File('$out/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    await tester.pumpWidget(app());
    await shot('obl_budget');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -480));
    await shot('obl_list');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    debugDisableShadows = true;
  });
}
