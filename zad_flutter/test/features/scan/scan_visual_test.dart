// E25, batch B5: pictures on the scan sheets, the technicians, the budget gate
// and dialogs, the attempts sheet, street alerts, the permissions, the
// occasion's story and the pharmacy's plain spots — on a 360×640 phone with
// large text and reduced motion: no overflow, nothing left moving, and the
// fields keep their focus when the keyboard comes up.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_art_loading.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/budget/presentation/budget_category_dialogs.dart';
import 'package:zad/features/budget/presentation/budget_gate_screen.dart';
import 'package:zad/features/home/presentation/campaign_stories.dart';
import 'package:zad/features/home/presentation/essential_permissions.dart';
import 'package:zad/features/maintenance/presentation/trusted_technicians_sheet.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_dialogs.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_form_openers.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_own_section.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_times_sheet.dart';
import 'package:zad/features/places/application/street_alerts_controller.dart';
import 'package:zad/features/places/presentation/street_alerts_section.dart';
import 'package:zad/features/scan/application/document_scan_controller.dart';
import 'package:zad/features/scan/application/photo_scan_controller.dart';
import 'package:zad/features/scan/application/scan_controller.dart';
import 'package:zad/features/scan/presentation/camera_choice_sheet.dart';
import 'package:zad/features/scan/presentation/document_scan_sheet.dart';
import 'package:zad/features/scan/presentation/photo_scan_sheet.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/application/category_budgets_controller.dart';
import 'package:zad/shared/budget/data/category_budgets_store.dart';
import 'package:zad/shared/campaigns/domain/campaign.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/quota/data/attempts_remote.dart';
import 'package:zad/shared/quota/domain/attempts_balance.dart';
import 'package:zad/shared/quota/presentation/attempts_chip.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/scanned_document.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Photo extends PhotoScanController {
  new(this.initial);

  final PhotoScanView initial;

  /// What opening the sheet asked the camera for.
  final List<Object> shots = <Object>[];

  @override
  PhotoScanView build() => initial;

  @override
  void reset() {}

  @override
  Future<void> scan(PhotoKind kind, ReceiptImageSource source) async =>
      shots.add((kind, source));
}

class _Doc extends DocumentScanController {
  new(this.initial);

  final DocumentScanView initial;

  /// What opening the sheet asked the camera for.
  final List<Object> shots = <Object>[];

  @override
  DocumentScanView build() => initial;

  @override
  void reset() {}

  @override
  Future<void> scan(DocumentKind kind, ReceiptImageSource source) async =>
      shots.add((kind, source));

  @override
  Future<void> scanImage(DocumentKind kind, Uint8List image) async =>
      shots.add((kind, image));

  @override
  void setPerson(String name) {}
}

class _Settings extends SettingsController {
  @override
  SettingsView build() => const SettingsView();
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

class _Categories extends CategoryBudgetsController {
  @override
  Map<String, double> build() => const <String, double>{};
}

class _Analysis implements BehaviorAnalysisRemote {
  final Completer<BehaviorAnalysis> answer = Completer<BehaviorAnalysis>();

  @override
  Future<BehaviorAnalysis> analyze({
    required String userId,
    required String category,
    required String transactions,
  }) => answer.future;
}

class _Attempts implements AttemptsRemote {
  @override
  Future<AttemptsBalance?> fetch({required String timeZone}) async => _balance;
}

const AttemptsBalance _balance = AttemptsBalance(
  tier: 'free',
  left: 2,
  perCycle: 5,
  nextRefillAt: null,
  adsEnabled: false,
);

class _Street extends StreetAlertsController {
  new(this.status);

  final StreetAlertsStatus status;

  @override
  StreetAlertsView build() => StreetAlertsView(status: status);
}

const Medicine _medicine = Medicine(
  id: 'm1',
  userId: 'me',
  name: 'دواء الضغط طويل الاسم جداً',
  remainingQuantity: 12,
  price: 40,
);

void main() {
  setUpAll(tz_data.initializeTimeZones);

  final keyboard = ValueNotifier<double>(0);
  setUp(() => keyboard.value = 0);

  Future<void> pump(
    WidgetTester tester,
    Widget Function(BuildContext, WidgetRef) child, {
    List<Override> overrides = const <Override>[],
    bool scaffold = true,
  }) async {
    await loadZadFonts();
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final body = Consumer(builder: (c, ref, _) => child(c, ref));
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...quietOrbOverrides,
          supabaseClientProvider.overrideWithValue(quietSupabase),
          adsAllowedProvider.overrideWithValue(false),
          kidsModeActiveProvider.overrideWithValue(false),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          ...overrides,
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, app) => ValueListenableBuilder<double>(
            valueListenable: keyboard,
            builder: (context, inset, _) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: true,
                textScaler: const TextScaler.linear(1.3),
                viewInsets: EdgeInsets.only(bottom: inset),
              ),
              child: app!,
            ),
          ),
          home: scaffold ? Scaffold(body: body) : body,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Opens what [open] shows and settles it.
  Future<void> openFrom(
    WidgetTester tester,
    void Function(BuildContext, WidgetRef) open, {
    List<Override> overrides = const <Override>[],
  }) async {
    await pump(
      tester,
      (context, ref) => TextButton(
        onPressed: () => open(context, ref),
        child: const Text('open'),
      ),
      overrides: overrides,
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  void fits(WidgetTester tester, {int pictures = 1}) {
    expect(tester.takeException(), isNull);
    expect(find.byType(ZadHeroArt), findsNWidgets(pictures));
  }

  /// Types in the first field, raises the keyboard and expects the focus and
  /// the words to stay.
  Future<void> keepsFocus(WidgetTester tester) async {
    final field = find.byType(TextField).first;
    await tester.ensureVisible(field);
    await tester.pump();
    await tester.enterText(field, '12');
    await tester.pump();
    keyboard.value = 280;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    final editable = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    expect(editable.controller.text, '12');
  }

  testWidgets('the camera sheet', (tester) async {
    await openFrom(tester, (c, _) => showZadCameraSheet(c));
    fits(tester, pictures: 0);
    expect(find.text('زاد الذكي بالكاميرا'), findsOneWidget);
    // Every photo زاد reads is here, the medicine and the meter too.
    for (final choice in ZadCameraChoice.values) {
      expect(
        find.byKey(ValueKey<String>('camera-${choice.name}')),
        findsOneWidget,
      );
    }
    expect(tester.hasRunningAnimations, isFalse);
  });

  final photos = <String, PhotoScanView>{
    'pick': const PhotoScanView(),
    'working': const PhotoScanView(stage: ScanStage.working),
    'unreadable': const PhotoScanView(stage: ScanStage.unreadable),
    'failed': const PhotoScanView(stage: ScanStage.failed),
    'reading': const PhotoScanView(
      stage: ScanStage.ready,
      items: <({String name, int quantity, String unit, String? category})>[
        (name: 'لبن كامل الدسم', quantity: 2, unit: 'لتر', category: 'ألبان'),
      ],
    ),
  };
  for (final MapEntry(key: name, value: view) in photos.entries) {
    testWidgets('pantry photo: $name', (tester) async {
      await openFrom(
        tester,
        (c, _) => showPantryPhotoSheet(c),
        overrides: [
          photoScanControllerProvider.overrideWith(() => _Photo(view)),
        ],
      );
      fits(tester);
      expect(
        find.byType(ZadArtLoading),
        view.stage == ScanStage.working ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('a photo button opens the camera at once', (tester) async {
    for (final (kind, open)
        in <(PhotoKind, Future<void> Function(BuildContext))>[
          (PhotoKind.pantry, showPantryPhotoSheet),
          (PhotoKind.medicine, showMedicinePhotoSheet),
        ]) {
      final photo = _Photo(const PhotoScanView());
      await openFrom(
        tester,
        (c, _) => open(c),
        overrides: [photoScanControllerProvider.overrideWith(() => photo)],
      );
      expect(photo.shots, <Object>[(kind, ReceiptImageSource.camera)]);
      // Backing out of the camera leaves the sheet, with the gallery on it.
      expect(find.text('اختار من الصور'), findsOneWidget, reason: '$kind');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a document opens the camera, a recovered photo does not', (
    tester,
  ) async {
    final image = Uint8List.fromList(<int>[1]);
    for (final (photo, shot) in <(Uint8List?, Object)>[
      (null, ReceiptImageSource.camera),
      (image, image),
    ]) {
      final doc = _Doc(const DocumentScanView());
      await openFrom(
        tester,
        (c, _) =>
            showDocumentScanSheet(c, DocumentKind.prescription, image: photo),
        overrides: [documentScanControllerProvider.overrideWith(() => doc)],
      );
      expect(doc.shots, <Object>[(DocumentKind.prescription, shot)]);
      await tester.pumpWidget(const SizedBox());
    }
  });

  const prescription = DocumentScanView(
    stage: ScanStage.ready,
    prescription: ScannedPrescription(
      medicines: <PrescriptionLine>[
        PrescriptionLine(name: 'مضاد حيوي', instructions: 'قرص كل ١٢ ساعة'),
      ],
    ),
  );
  const timetable = DocumentScanView(
    stage: ScanStage.ready,
    timetable: ScannedTimetable(
      days: <TimetableDay>[
        TimetableDay(
          weekday: 0,
          periods: <TimetablePeriod>[
            TimetablePeriod(order: 1, subject: 'لغة عربية'),
          ],
        ),
      ],
    ),
  );
  final documents = <String, (DocumentKind, DocumentScanView)>{
    'pick': (DocumentKind.prescription, const DocumentScanView()),
    'working': (
      DocumentKind.timetable,
      const DocumentScanView(stage: ScanStage.working),
    ),
    'unreadable': (
      DocumentKind.prescription,
      const DocumentScanView(stage: ScanStage.unreadable),
    ),
    'failed': (
      DocumentKind.timetable,
      const DocumentScanView(stage: ScanStage.failed),
    ),
    'prescription': (DocumentKind.prescription, prescription),
    'timetable': (DocumentKind.timetable, timetable),
  };
  for (final MapEntry(key: name, value: (kind, view)) in documents.entries) {
    testWidgets('document: $name', (tester) async {
      await openFrom(
        tester,
        (c, _) => showDocumentScanSheet(c, kind),
        overrides: [
          documentScanControllerProvider.overrideWith(() => _Doc(view)),
        ],
      );
      fits(tester);
      expect(
        find.byType(ZadArtLoading),
        view.stage == ScanStage.working ? findsOneWidget : findsNothing,
      );
      if (find.byType(TextField).evaluate().isNotEmpty) {
        await keepsFocus(tester);
      }
    });
  }

  testWidgets('technicians: the failed list and the add dialog', (
    tester,
  ) async {
    await openFrom(tester, (c, _) => showTrustedTechnicians(c, trade: 'gas'));
    expect(find.byType(ZadEmptyState), findsOneWidget);
    // The head and the failed state.
    fits(tester, pictures: 2);
    await tester.ensureVisible(find.text('ضيف فني'));
    await tester.tap(find.text('ضيف فني'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    await keepsFocus(tester);
  });

  testWidgets('the budget gate', (tester) async {
    await pump(
      tester,
      (_, _) => const BudgetGateScreen(),
      overrides: [settingsControllerProvider.overrideWith(_Settings.new)],
      scaffold: false,
    );
    fits(tester);
    await keepsFocus(tester);
  });

  testWidgets('the category ceiling dialog', (tester) async {
    await openFrom(
      tester,
      editBudgetCategory,
      overrides: [categoryBudgetsProvider.overrideWith(_Categories.new)],
    );
    // Folded on a short screen.
    fits(tester, pictures: 0);
    await keepsFocus(tester);
  });

  testWidgets('the category analysis: waiting, then nothing to say', (
    tester,
  ) async {
    final analysis = _Analysis();
    await openFrom(
      tester,
      (c, ref) => unawaited(
        showCategoryInsight(c, ref, 'البقالة', const <ZadTransaction>[]),
      ),
      overrides: [
        signedInUserIdProvider.overrideWithValue(() => 'me'),
        behaviorAnalysisRemoteProvider.overrideWithValue(analysis),
      ],
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    analysis.answer.complete(
      const BehaviorAnalysis(insight: '', trend: '', tip: '', predictedNext: 0),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the attempts sheet', (tester) async {
    await openFrom(
      tester,
      (c, _) => showAttemptsSheet(c, _balance, 'Africa/Cairo'),
      overrides: [attemptsRemoteProvider.overrideWithValue(_Attempts())],
    );
    fits(tester);
    expect(find.text('طاقة زاد'), findsOneWidget);
  });

  for (final (name, status, tile) in <(String, StreetAlertsStatus, int)>[
    ('why', StreetAlertsStatus.off, 0),
    ('commute consent', StreetAlertsStatus.on, 1),
  ]) {
    testWidgets('street alerts: the $name sheet', (tester) async {
      await pump(
        tester,
        (_, _) => const SingleChildScrollView(child: StreetAlertsSection()),
        overrides: [
          streetAlertsControllerProvider.overrideWith(() => _Street(status)),
        ],
      );
      final toggle = find.byType(Switch).at(tile);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      fits(tester);
    });
  }

  testWidgets('the permissions sheet', (tester) async {
    await openFrom(
      tester,
      (c, _) => unawaited(
        showModalBottomSheet<void>(
          context: c,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (_) => const PermissionsSheet(),
        ),
      ),
      overrides: [
        missingPermissionsProvider.overrideWith(
          (ref) async => EssentialPermission.values,
        ),
      ],
    );
    fits(tester);
  });

  testWidgets('the story: a long slide at large text, no clock', (
    tester,
  ) async {
    var asked = false;
    const slide = (
      emoji: '*',
      text:
          'جهّز بيتك للموسم من دلوقتي: راجع المخزن والقايمة والميزانية قبل '
          'الزحمة، وقسّم المصاريف على الأسابيع الجاية بهدوء.',
    );
    await pump(
      tester,
      (_, _) => CampaignStoryViewer(
        active: ActiveCampaign(
          campaign: const Campaign(
            id: 'c1',
            eventKey: 'season',
            primary: 0xFF0B6B4F,
            secondary: 0xFF14936D,
            title: 'موسم',
            body: 'نص',
            ctaText: 'جهّزني',
            ctaPrompt: 'جهّزني',
            slides: <StorySlide>[slide, slide],
          ),
          start: DateTime(2026, 12),
          end: DateTime(2026, 12, 31),
        ),
        onAsk: () => asked = true,
      ),
      scaffold: false,
    );
    fits(tester);
    expect(tester.hasRunningAnimations, isFalse);
    expect(asked, isFalse);
  });

  List<Override> pharmacy() => <Override>[
    pharmacyControllerProvider.overrideWith(QuietPharmacy.new),
    familyControllerProvider.overrideWith(QuietFamily.new),
    budgetControllerProvider.overrideWith(_Budget.new),
  ];

  testWidgets('pharmacy: the empty list has its picture', (tester) async {
    await pump(
      tester,
      (_, _) => const SingleChildScrollView(child: PharmacyOwnSection()),
      overrides: pharmacy(),
    );
    fits(tester);
  });

  testWidgets('pharmacy: the add form', (tester) async {
    await openFrom(
      tester,
      (c, _) => unawaited(showAddMedicineSheet(c)),
      overrides: pharmacy(),
    );
    fits(tester);
    await keepsFocus(tester);
  });

  testWidgets('pharmacy: the dose times sheet', (tester) async {
    await openFrom(
      tester,
      (c, _) => unawaited(showDoseTimesSheet(c, _medicine)),
      overrides: pharmacy(),
    );
    fits(tester);
  });

  final dialogs = <String, void Function(BuildContext, WidgetRef)>{
    'delete': (c, r) => confirmDeleteMedicine(c, r, _medicine),
    'quantity': (c, r) => showConfirmQuantity(c, r, _medicine),
    'refill': (c, r) => showRefill(c, r, _medicine),
  };
  for (final MapEntry(key: name, value: open) in dialogs.entries) {
    testWidgets('pharmacy: the $name dialog', (tester) async {
      await openFrom(tester, open, overrides: pharmacy());
      // Folded on a short screen.
      fits(tester, pictures: 0);
      if (find.byType(TextField).evaluate().isNotEmpty) {
        await keepsFocus(tester);
      }
    });
  }
}
