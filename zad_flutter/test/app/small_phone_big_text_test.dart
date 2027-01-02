// Long made-up names are the point of this file.
// ignore_for_file: lines_longer_than_80_chars

// Every main screen on a small phone (320x640, 360x800) with text scales
// 1.0, 1.3 and 2.0, in Arabic and English, filled with realistic long text
// and multiple rows. Fails on any overflow or on any button smaller than 44x44.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/generated/zad_views.g.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/appointments/data/appointments_repository.dart';
import 'package:zad/features/appointments/domain/appointments.dart';
import 'package:zad/features/appointments/presentation/appointments_screen.dart';
import 'package:zad/features/budget/presentation/finances_screen.dart';
import 'package:zad/features/chat/presentation/chat_screen.dart';
import 'package:zad/features/family/presentation/family_screen.dart';
import 'package:zad/features/home/data/salary_ask_remote.dart';
import 'package:zad/features/household/presentation/household_screen.dart';
import 'package:zad/features/inventory/data/shopping_allergy.dart';
import 'package:zad/features/notifications/presentation/notification_center_screen.dart';
import 'package:zad/features/obligations/application/obligations_controller.dart';
import 'package:zad/features/obligations/domain/obligation.dart';
import 'package:zad/features/settings/presentation/settings_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/application/interstitials.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/chat/application/voice_input_controller.dart';
import 'package:zad/shared/chat/domain/chat_message.dart';
import 'package:zad/shared/errands/data/errand_inbox.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/insights/application/insights_controller.dart';
import 'package:zad/shared/insights/domain/insight.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/notifications/application/notifications_controller.dart';
import 'package:zad/shared/notifications/domain/app_notification.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/domain/dose_slot.dart';
import 'package:zad/shared/pharmacy/domain/dose_time.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/proposals/application/proposals_controller.dart';
import 'package:zad/shared/proposals/domain/transaction_proposal.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/settings/domain/account_settings.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';
import 'package:zad/shared/subscriptions/domain/subscription.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

import '../support/fonts.dart';
import '../support/quiet_household.dart';
import '../support/shell_harness.dart';

const List<Size> _sizes = <Size>[Size(320, 640), Size(360, 800)];
const List<double> _scales = <double>[1, 1.3, 2];
const List<Locale> _locales = <Locale>[Locale('ar'), Locale('en')];
const double _minTapTarget = 44;

final DateTime _now = DateTime.utc(2026, 9, 20, 10);

/// Offline / missing-plugin exceptions expected in widget tests without a
/// server; layout and overflow errors are never ignored.
const List<String> _harnessNoise = <String>[
  'MissingPluginException',
  'SocketException',
  'Connection refused',
  'ClientException',
  'has not been implemented',
];

class _FakeShopping extends QuietShopping {
  new(this.items);
  final List<ShoppingItem> items;

  @override
  ShoppingView build() => ShoppingView(items: items);
}

class _FakeFamily extends FamilyController {
  new(this.view);
  final FamilyView view;

  @override
  FamilyView build() => view;

  @override
  Future<void> refresh() async {}
}

class _FakeFamilyLife extends FamilyLifeController {
  new(this.view);
  final FamilyLifeView view;

  @override
  FamilyLifeView build() => view;

  @override
  Future<void> refresh() async {}
}

class _FakeBudget extends BudgetController {
  new(this.view);
  final BudgetView view;

  @override
  BudgetView build() => view;

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _FakeSettings extends SettingsController {
  new(this.settings);
  final AccountSettings settings;

  @override
  SettingsView build() => SettingsView(settings: settings);

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _FakeObligations extends ObligationsController {
  new(this.view);
  final ObligationsView view;

  @override
  ObligationsView build() => view;

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _FakeSubscriptions extends SubscriptionsController {
  new(this.view);
  final SubscriptionsView view;

  @override
  SubscriptionsView build() => view;

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _FakeChat extends ChatController {
  new(this.view);
  final ChatView view;

  @override
  ChatView build() => view;
}

class _FakeVoiceInput extends VoiceInputController {
  @override
  VoiceInputView build() => const VoiceInputView();
}

class _FakeInterstitials implements Interstitials {
  @override
  Future<bool> atBreak(InterstitialBreak kind) async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeNotifications extends NotificationsController {
  new(this.items);
  final List<AppNotification> items;

  @override
  NotificationsView build() => NotificationsView(items: items);

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _FakeInsights extends InsightsController {
  new(this.pending);
  final List<ZadInsight> pending;

  @override
  InsightsView build() => InsightsView(pending: pending);

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _FakeProposals extends ProposalsController {
  new(this.rows);
  final List<TransactionProposal> rows;

  @override
  ProposalsView build() => ProposalsView(rows: rows);

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _FakeAppointmentsRepo implements AppointmentsRepository {
  new(this.items);
  final List<Appointment> items;

  @override
  List<Appointment>? view() => items;

  @override
  Future<List<Appointment>> refresh({required DateTime now}) async => items;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAllergy implements ShoppingAllergyRemote {
  @override
  Future<Map<String, String>> fetch() async => const <String, String>{};
}

class _FakeKidsMode extends KidsModeController {
  @override
  KidsModeState build() => (manual: false, pinUnlocked: false);
}

Future<void> _seedRichTransactions(ShellHarness h) async {
  const rows = <(String, String, double, bool)>[
    ('سوبرماركت الخير المركزي - فرع المدينة', 'البقالة', 1420.5, true),
    ('Central Neighborhood Organic Grocery Market', 'البقالة', 845.0, true),
    ('فاتورة كهرباء ومياه الشقة الشهرية المجمعة', 'فواتير', 690.0, true),
    ('صيدلية الشفاء العائلية - أدوية الضغط والسكر', 'صحة', 515.75, true),
    ('Family Commute & Weekly Fuel Station Refill', 'مواصلات', 480.0, true),
    ('مطعم ومخبز العيلة للوجبات المنزلية', 'مطاعم', 365.0, true),
    ('تحويل الراتب الشهري الأساسي للأسرة', 'دخل', 15000.0, false),
    ('اشتراك الإنترنت المنزلي فائق السرعة', 'فواتير', 410.0, true),
  ];
  for (var i = 0; i < rows.length * 2; i++) {
    final (title, category, amount, expense) = rows[i % rows.length];
    final at = _now.subtract(Duration(days: i, hours: i % 6));
    await h.transactions.put(
      'rich-$i',
      jsonEncode(<String, dynamic>{
        'id': 'rich-$i',
        'user_id': 'user-1',
        'amount': amount + i * 7,
        'title': title,
        'category': category,
        'created_at': at.toIso8601String(),
        'wallet': i.isEven ? 'card' : 'cash',
        'txn_kind': expense ? 'expense' : 'income',
        'is_expense': expense,
        'merchant_name': title,
      }),
    );
  }
}

List<InventoryItem> _richPantryItems() => <InventoryItem>[
  for (final (i, name, qty, unit, cat, exp)
      in <(int, String, int, String, String, String?)>[
        (
          0,
          'حليب طازج كامل الدسم خالي من المواد الحافظة',
          0,
          'لتر',
          'ألبان',
          '2026-09-22',
        ),
        (
          1,
          'Extra Virgin Cold-Pressed Olive Oil Family Bottle',
          1,
          'قرشة',
          'البقالة',
          '2026-09-25',
        ),
        (
          2,
          'أرز بسمتي هندي طويل الحبة كيس عائلي كبير',
          4,
          'كيلو',
          'البقالة',
          '2027-02-15',
        ),
        (
          3,
          'Organic Whole-Grain Oats Breakfast Value Pack',
          1,
          'كيس',
          'البقالة',
          '2026-09-23',
        ),
        (
          4,
          'جبنة بيضاء طبيعية قليلة الملح للأسرة',
          0,
          'علبة',
          'ألبان',
          '2026-09-21',
        ),
        (
          5,
          'طماطم بلدي طازجة وخضروات مشكلة للطبخ اليومي',
          3,
          'كيلو',
          'الخضار',
          '2026-09-24',
        ),
        (
          6,
          'مسحوق غسيل أوتوماتيك للملابس البيضاء والملونة',
          1,
          'صندوق',
          'المنظفات',
          null,
        ),
        (
          7,
          'بيض مزارع طبيعي كرتونة ثلاثين بيضة',
          12,
          'حبة',
          'ألبان',
          '2026-09-26',
        ),
      ])
    InventoryItem.fromJson(<String, dynamic>{
      'id': 'inv-$i',
      'user_id': 'user-1',
      'item_name': name,
      'quantity': qty,
      'unit': unit,
      'category': cat,
      'low_stock_threshold': 2,
      'expiry_date': exp,
      'created_at': '2026-09-01T10:00:00Z',
    }),
];

List<ShoppingItem> _richShoppingItems() => const <ShoppingItem>[
  ShoppingItem(
    id: 'shop-1',
    userId: 'user-1',
    itemName: 'حليب طازج كامل الدسم عبوة عائلية ٢ لتر',
    quantity: 3,
    estimatedPrice: 78.5,
    priority: ShoppingPriority.high,
    store: 'سوبرماركت الخير المركزي',
  ),
  ShoppingItem(
    id: 'shop-2',
    userId: 'user-1',
    itemName: 'Whole Wheat Sourdough Family Bakery Loaf',
    quantity: 2,
    estimatedPrice: 45,
    priority: ShoppingPriority.high,
    store: 'Neighborhood Bakery & Market',
  ),
  ShoppingItem(
    id: 'shop-3',
    userId: 'user-1',
    itemName: 'زيت زيتون بكر ممتاز عصرة أولى للطبخ والسلطة',
    estimatedPrice: 320,
    store: 'هايبر العيلة الكبير',
  ),
  ShoppingItem(
    id: 'shop-4',
    userId: 'user-1',
    itemName: 'Organic Baby Spinach & Fresh Salad Greens Box',
    quantity: 2,
    estimatedPrice: 60,
    priority: ShoppingPriority.low,
    store: 'Green Valley Produce',
  ),
  ShoppingItem(
    id: 'shop-5',
    userId: 'user-1',
    itemName: 'مناديل مطبخ عالية الامتصاص عبوة توفير عائلية',
    estimatedPrice: 95,
    isPurchased: true,
  ),
];

PharmacyView _richPharmacyView() {
  final meds = <Medicine>[
    Medicine.fromJson(<String, dynamic>{
      'id': 'med-1',
      'user_id': 'user-1',
      'name': 'كونكور ٥ مجم لتنظيم ضربات القلب وضغط الدم',
      'active_ingredient': 'Bisoprolol Fumarate',
      'category': 'مزمن',
      'dose_times': '08:00,20:00',
      'daily_dose_count': 2,
      'remaining_quantity': 6,
      'unit': 'قرص',
      'expiry_date': '2027-05-01',
    }),
    Medicine.fromJson(<String, dynamic>{
      'id': 'med-2',
      'user_id': 'user-1',
      'name': 'Vitamin D3 5000 IU Daily Immune Support Softgels',
      'active_ingredient': 'Cholecalciferol',
      'category': 'فيتامينات',
      'dose_times': '09:30,18:00',
      'daily_dose_count': 2,
      'remaining_quantity': 24,
      'unit': 'كبسولة',
      'expiry_date': '2027-11-01',
    }),
    Medicine.fromJson(<String, dynamic>{
      'id': 'med-3',
      'user_id': 'user-1',
      'name': 'جلوكوفاج إكس آر ١٠٠٠ مجم ممتد المفعول',
      'active_ingredient': 'Metformin HCl',
      'category': 'مزمن',
      'dose_times': '08:00,14:00,21:00',
      'daily_dose_count': 3,
      'remaining_quantity': 4,
      'unit': 'قرص',
      'for_person': 'الوالد الكريم',
    }),
    Medicine.fromJson(<String, dynamic>{
      'id': 'med-4',
      'user_id': 'user-1',
      'name': 'بانادول إكسترا مسكن سريع للصداع وارتفاع الحرارة',
      'active_ingredient': 'Paracetamol + Caffeine',
      'category': 'مسكنات',
      'dose_times': '10:00',
      'daily_dose_count': 1,
      'remaining_quantity': 18,
      'unit': 'قرص',
    }),
  ];
  final slots = <DoseSlot>[
    DoseSlot(
      medicine: meds[0],
      time: const DoseTime(8, 0),
      scheduledAt: _now.subtract(const Duration(hours: 2)),
      takenAt: _now.subtract(const Duration(hours: 1, minutes: 45)),
    ),
    DoseSlot(
      medicine: meds[0],
      time: const DoseTime(20, 0),
      scheduledAt: _now.add(const Duration(hours: 10)),
    ),
    DoseSlot(
      medicine: meds[1],
      time: const DoseTime(9, 30),
      scheduledAt: _now.subtract(const Duration(minutes: 30)),
    ),
    DoseSlot(
      medicine: meds[3],
      time: const DoseTime(10, 0),
      scheduledAt: _now.add(const Duration(hours: 1)),
    ),
  ];
  return PharmacyView(medicines: meds, today: slots, adherence: 86);
}

List<Appointment> _richAppointments() => <Appointment>[
  (
    id: 'appt-1',
    title: 'كشف متابعة طبيب الأسنان وتنظيف شامل للأسرة',
    kind: 'medical',
    startsAt: _now.add(const Duration(hours: 2)),
    startsAtRaw: _now.add(const Duration(hours: 2)).toIso8601String(),
    placeLabel: 'عيادات الشفاء التخصصية - الدور الثالث',
    recurrence: 'once',
    status: 'upcoming',
    forPerson: 'الوالد الكريم',
    familyMemberId: 'm1',
  ),
  (
    id: 'appt-2',
    title: 'Quarterly Family Budget Planning & School Tuition Review',
    kind: 'family',
    startsAt: _now.add(const Duration(days: 1, hours: 3)),
    startsAtRaw: _now.add(const Duration(days: 1, hours: 3)).toIso8601String(),
    placeLabel: 'Home Living Room Meeting',
    recurrence: 'monthly',
    status: 'upcoming',
    forPerson: 'أم عمر',
    familyMemberId: 'm2',
  ),
  (
    id: 'appt-3',
    title: 'صيانة وتنظيف تكييفات غرف النوم قبل تغيير الموسم',
    kind: 'errand',
    startsAt: _now.add(const Duration(days: 2, hours: 5)),
    startsAtRaw: _now.add(const Duration(days: 2, hours: 5)).toIso8601String(),
    placeLabel: 'الشقة الرئيسية',
    recurrence: 'once',
    status: 'upcoming',
    forPerson: null,
    familyMemberId: null,
  ),
  (
    id: 'appt-4',
    title: 'تجديد اشتراك النادي الرياضي وتمرين السباحة الأسبوعي',
    kind: 'personal',
    startsAt: _now.add(const Duration(days: 4, hours: 1)),
    startsAtRaw: _now.add(const Duration(days: 4, hours: 1)).toIso8601String(),
    placeLabel: 'النادي الرياضي الاجتماعي',
    recurrence: 'weekly',
    status: 'upcoming',
    forPerson: 'يوسف الصغير',
    familyMemberId: 'm3',
  ),
  (
    id: 'appt-5',
    title: 'مراجعة تحاليل المعمل الدورية السنوية',
    kind: 'medical',
    startsAt: _now.subtract(const Duration(days: 3)),
    startsAtRaw: _now.subtract(const Duration(days: 3)).toIso8601String(),
    placeLabel: 'معمل المختبر الطبي',
    recurrence: 'once',
    status: 'completed',
    forPerson: null,
    familyMemberId: null,
  ),
];

FamilyView _richFamilyView() => const FamilyView(
  userId: 'user-1',
  status: InFamily(
    Family(
      id: 'fam-1',
      inviteCode: 'ZAD-1A2B3C4D5E',
      members: <FamilyMember>[
        FamilyMember(
          id: 'm1',
          userId: 'user-1',
          role: FamilyRole.admin,
          alias: 'أبو عمر - رب الأسرة',
        ),
        FamilyMember(
          id: 'm2',
          userId: 'user-2',
          role: FamilyRole.member,
          alias: 'أم عمر - مديرة البيت',
        ),
        FamilyMember(
          id: 'm3',
          userId: 'user-3',
          role: FamilyRole.child,
          alias: 'يوسف الصغير - الصف الخامس',
        ),
      ],
    ),
  ),
);

FamilyLifeView _richFamilyLifeView() => FamilyLifeView(
  isLoading: false,
  messages: <FamilyMessage>[
    FamilyMessage(
      id: 'fm-1',
      senderId: 'm2',
      message: 'محتاجين نجيب حليب طازج وعيش بلدي وخضار للغدا قبل الساعة ستة مساءً لو سمحت',
      type: FamilyMessageType.text,
      createdAt: _now.subtract(const Duration(minutes: 25)),
    ),
    FamilyMessage(
      id: 'fm-2',
      senderId: 'm3',
      message: 'Finished all math and science homework early today and tidied the desk!',
      type: FamilyMessageType.text,
      createdAt: _now.subtract(const Duration(minutes: 10)),
    ),
  ],
  chores: <Chore>[
    Chore(
      id: 'ch-1',
      assignedTo: 'm1',
      title: 'شراء نواقص السوبرماركت الأسبوعية وتوصيلها للبيت قبل العشاء',
      dueDate: '2026-09-20',
      minutes: 45,
      createdAt: _now.subtract(const Duration(hours: 3)),
    ),
    Chore(
      id: 'ch-2',
      assignedTo: 'm3',
      title: 'Organize Study Desk, School Books and Reading Corner',
      dueDate: '2026-09-20',
      rewardAmount: 25,
      minutes: 20,
      createdAt: _now.subtract(const Duration(hours: 2)),
    ),
    Chore(
      id: 'ch-3',
      assignedTo: 'm2',
      title: 'متابعة جرعات أدوية المساء وتجهيز شنطة المدرسة لبكرة',
      dueDate: '2026-09-21',
      minutes: 15,
      createdAt: _now.subtract(const Duration(hours: 1)),
    ),
  ],
  goals: const <FamilyGoal>[
    FamilyGoal(
      id: 'g-1',
      monthYear: '2026-09',
      rewardSuggestion: 'ادخار رحلة إجازة الصيف العائلية الشاملة',
      targetAmount: 25000,
      currentAmount: 14500,
    ),
    FamilyGoal(
      id: 'g-2',
      monthYear: '2026-10',
      rewardSuggestion: 'Home Kitchen Appliance Upgrade Emergency Reserve',
      targetAmount: 12000,
      currentAmount: 7800,
    ),
  ],
);

ChatView _richChatView() => ChatView(
  messages: <ChatMessage>[
    ChatMessage(
      id: 'c-1',
      text: 'سجّل مصروف ٦٤٠ جنيه بقالة من سوبرماركت الخير المركزي ووريني فاضل كام في ميزانية الشهر ده',
      isUser: true,
      createdAt: _now.subtract(const Duration(minutes: 18)),
    ),
    ChatMessage(
      id: 'c-2',
      text: 'تم تسجيل 640 ج.م في فئة البقالة بنجاح. المتاح للصرف حتى نهاية الدورة بعد الالتزامات المحجوزة هو 3,420 ج.م بمعدل يومي مريح حوالي 285 ج.م لليوم.',
      isUser: false,
      createdAt: _now.subtract(const Duration(minutes: 17)),
    ),
    ChatMessage(
      id: 'c-3',
      text: 'Can you also remind everyone about the dentist appointment and add fresh whole milk to our shared shopping list?',
      isUser: true,
      createdAt: _now.subtract(const Duration(minutes: 9)),
    ),
    ChatMessage(
      id: 'c-4',
      text: 'Done! Fresh whole milk has been added to your household shopping list with high priority, and your family dentist appointment reminder is confirmed for today.',
      isUser: false,
      createdAt: _now.subtract(const Duration(minutes: 8)),
    ),
    ChatMessage(
      id: 'c-5',
      text: 'إيه النواقص اللي قربت تخلص في المطبخ ومحتاجين نشتريها في طلعة الأسبوع ده؟',
      isUser: true,
      createdAt: _now.subtract(const Duration(minutes: 3)),
    ),
    ChatMessage(
      id: 'c-6',
      text: 'عندك الحليب الطازج والجبنة البيضاء خلصوا بالفعل، وزيت الزيتون ومسحوق الغسيل وصلوا للحد الأدنى. تحب أضيفهم كلهم لقائمة التسوق بضغطة واحدة؟',
      isUser: false,
      createdAt: _now.subtract(const Duration(minutes: 2)),
    ),
  ],
);

List<AppNotification> _richNotifications() => <AppNotification>[
  AppNotification(
    id: 'n-1',
    title: 'تنبيه نواقص المطبخ وقائمة التسوق العائلية',
    message: 'الحليب الطازج والجبنة البيضاء وصلوا لصفر في المخزون، وزيت الزيتون قرب يخلص خلال يومين.',
    createdAt: _now.subtract(const Duration(minutes: 15)),
    source: 'inventory',
  ),
  AppNotification(
    id: 'n-2',
    title: 'Upcoming Recurring Subscription Renewal Notice',
    message: 'Your monthly high-speed home fiber internet bill of 410 EGP renews in 3 days and is reserved in your budget.',
    createdAt: _now.subtract(const Duration(hours: 2)),
    source: 'subscriptions',
  ),
  AppNotification(
    id: 'n-3',
    title: 'موعد جرعة الدواء المسائية للأسرة',
    message:
        'تذكير لطيف بموعد جرعة كونكور ٥ مجم وجلوكوفاج المسائية بعد العشاء.',
    createdAt: _now.subtract(const Duration(hours: 5)),
    isRead: true,
    source: 'pharmacy',
  ),
  AppNotification(
    id: 'n-4',
    title: 'تحديث مهم على ميزانية الشهر الحالي',
    message:
        'صرفك هذا الأسبوع متوازن وأقل بنسبة ١٢٪ مقارنة بمتوسط آخر ثلاثة أشهر.',
    createdAt: _now.subtract(const Duration(days: 1)),
    isRead: true,
    source: 'budget',
  ),
];

List<ZadInsight> _richInsights() => <ZadInsight>[
  ZadInsight(
    id: 'ins-1',
    title: 'فرصة توفير ملحوظة في فئة البقالة والمشتريات الشهرية',
    body: 'تجميع طلبات البقالة الأسبوعية في رحلة واحدة وفّر حوالي ٣٢٠ ج.م الشهر اللي فات مقارنة بالطلبات اليومية المتفرقة.',
    surface: 'bell',
    createdAt: _now.subtract(const Duration(hours: 1)),
  ),
  ZadInsight(
    id: 'ins-2',
    title: 'High Priority Renewal Check Before Salary Cycle Ends',
    body: 'Two household utility bills and one family streaming subscription are scheduled within the next five days.',
    surface: 'bell',
    priority: 'critical',
    createdAt: _now.subtract(const Duration(hours: 3)),
  ),
];

List<TransactionProposal> _richProposals() => <TransactionProposal>[
  TransactionProposal(
    id: 'prop-1',
    amount: 540.75,
    title: 'سوبرماركت الخير المركزي - مشتريات بطاقة',
    status: ProposalStatus.awaitingConfirmation,
    createdAt: _now.subtract(const Duration(minutes: 40)),
    expiresAt: _now.add(const Duration(days: 6)),
    txnKind: 'expense',
    category: 'البقالة',
    currency: 'ج.م',
    wallet: 'card',
    merchantName: 'سوبرماركت الخير المركزي',
    bankName: 'البنك التجاري الوطني',
  ),
  TransactionProposal(
    id: 'prop-2',
    amount: 1250,
    title: 'National City Bank Transfer Reference #98421',
    status: ProposalStatus.needsClassification,
    createdAt: _now.subtract(const Duration(hours: 4)),
    expiresAt: _now.add(const Duration(days: 5)),
    currency: 'EGP',
    wallet: 'card',
    merchantName: 'City Transfer Services',
    bankName: 'National Bank',
  ),
];

BudgetView _richBudgetView() => BudgetView(
  snapshot: BudgetSnapshot(
    userId: 'user-1',
    currency: 'ج.م',
    timeZone: 'Africa/Cairo',
    spent: 4760,
    income: 15000,
    committed: 3850,
    daysLeft: 12,
    cycleLengthDays: 30,
    threat: BudgetThreat.safe,
    unverifiedCount: 2,
    computedAt: _now,
    available: 3420,
    remaining: 7270,
    openingBalance: 12030,
    limitConfirmed: true,
    cycleEnd: DateTime.utc(2026, 10, 2),
  ),
);

ObligationsView _richObligationsView() => ObligationsView(
  today: _now,
  items: const <Obligation>[
    Obligation(
      id: 'ob-1',
      userId: 'user-1',
      title: 'إيجار الشقة السكنية الشهري وصيانة العمارة',
      amount: 4500,
      dueDay: 25,
    ),
    Obligation(
      id: 'ob-2',
      userId: 'user-1',
      title: 'Monthly School Bus & Extracurricular Activities Fee',
      amount: 1650,
      dueDay: 28,
    ),
    Obligation(
      id: 'ob-3',
      userId: 'user-1',
      title: 'فاتورة الكهرباء والمياه والغاز الطبيعي الشهرية',
      amount: 720,
      dueDay: 23,
    ),
  ],
);

SubscriptionsView _richSubscriptionsView() => SubscriptionsView(
  today: _now,
  items: const <Subscription>[
    Subscription(
      id: 'sub-1',
      userId: 'user-1',
      title: 'اشتراك الإنترنت المنزلي فائق السرعة الفايبر',
      amount: 410,
      dueDay: 23,
      billingCycle: 'MONTHLY',
      type: SubscriptionType.utility,
      provider: 'Home Fiber Telecom',
    ),
    Subscription(
      id: 'sub-2',
      userId: 'user-1',
      title: 'Family Cloud Storage & Educational Video Platform',
      amount: 245,
      dueDay: 24,
      billingCycle: 'MONTHLY',
      provider: 'Family Cloud Plus',
    ),
    Subscription(
      id: 'sub-3',
      userId: 'user-1',
      title: 'قسط جهاز المطبخ المنزلي الشهري بدون فوائد',
      amount: 950,
      dueDay: 27,
      billingCycle: 'MONTHLY',
      type: SubscriptionType.installment,
      provider: 'Home Appliances Installment',
    ),
  ],
);

const AccountSettings _richSettings = AccountSettings(
  country: 'EG',
  currency: 'EGP',
  monthlyLimit: 12500,
  cycleStartDay: 25,
);

const ZadHouseView _richHouseView = ZadHouseView(
  lowStock: ViewNumber(value: 5, source: 'zad_inventory'),
  expiring7d: ViewNumber(value: 4, source: 'zad_inventory'),
  nextAppointment: ViewNextAppointment(
    title: 'كشف متابعة طبيب الأسنان وتنظيف شامل للأسرة',
    startsAt: null,
  ),
);

List<Override> _richOverrides() => <Override>[
  salaryAskProvider.overrideWith(
    (ref) async => (id: 'm', amount: 123456.75, day: 31),
  ),
  adsAllowedProvider.overrideWithValue(false),
  interstitialsProvider.overrideWithValue(_FakeInterstitials()),
  accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
  kidsModeProvider.overrideWith(_FakeKidsMode.new),
  kidsModeActiveProvider.overrideWithValue(false),
  pantryControllerProvider.overrideWith(
    () => QuietPantry(PantryView(items: _richPantryItems())),
  ),
  shoppingControllerProvider.overrideWith(
    () => _FakeShopping(_richShoppingItems()),
  ),
  shoppingAllergyRemoteProvider.overrideWithValue(_FakeAllergy()),
  pharmacyControllerProvider.overrideWith(
    () => QuietPharmacy(_richPharmacyView()),
  ),
  familyControllerProvider.overrideWith(() => _FakeFamily(_richFamilyView())),
  familyLifeControllerProvider.overrideWith(
    () => _FakeFamilyLife(_richFamilyLifeView()),
  ),
  budgetControllerProvider.overrideWith(() => _FakeBudget(_richBudgetView())),
  settingsControllerProvider.overrideWith(() => _FakeSettings(_richSettings)),
  obligationsControllerProvider.overrideWith(
    () => _FakeObligations(_richObligationsView()),
  ),
  subscriptionsControllerProvider.overrideWith(
    () => _FakeSubscriptions(_richSubscriptionsView()),
  ),
  chatControllerProvider.overrideWith(() => _FakeChat(_richChatView())),
  voiceInputControllerProvider.overrideWith(_FakeVoiceInput.new),
  notificationsControllerProvider.overrideWith(
    () => _FakeNotifications(_richNotifications()),
  ),
  insightsControllerProvider.overrideWith(() => _FakeInsights(_richInsights())),
  proposalsControllerProvider.overrideWith(
    () => _FakeProposals(_richProposals()),
  ),
  errandInboxProvider.overrideWith((ref) async => const <Errand>[]),
  appointmentsRepositoryProvider.overrideWithValue(
    _FakeAppointmentsRepo(_richAppointments()),
  ),
  houseViewProvider.overrideWith((ref) async => _richHouseView),
  bankAccessControllerProvider.overrideWith(QuietBank.new),
  attemptsBalanceProvider.overrideWith((ref) async => null),
];

bool _isButtonWidget(Widget w) => switch (w) {
  ButtonStyleButton(:final onPressed, :final onLongPress) =>
    onPressed != null || onLongPress != null,
  MaterialButton(:final onPressed, :final onLongPress) =>
    onPressed != null || onLongPress != null,
  IconButton(:final onPressed, :final onLongPress) =>
    onPressed != null || onLongPress != null,
  FloatingActionButton(:final onPressed) => onPressed != null,
  PopupMenuButton(:final enabled) => enabled,
  RawChip(:final isEnabled) => isEnabled,
  ChoiceChip(:final onSelected) => onSelected != null,
  FilterChip(:final onSelected) => onSelected != null,
  ActionChip(:final onPressed) => onPressed != null,
  InputChip(:final onPressed, :final onSelected) =>
    onPressed != null || onSelected != null,
  ZadPressable(:final onPressed, :final onLongPress) =>
    onPressed != null || onLongPress != null,
  ListTile(:final onTap, :final onLongPress) =>
    onTap != null || onLongPress != null,
  InkResponse(:final onTap, :final onLongPress) =>
    onTap != null || onLongPress != null,
  _ => false,
};

bool _isOuterInteractiveAncestor(Widget w) =>
    w is ButtonStyleButton ||
    w is MaterialButton ||
    w is IconButton ||
    w is FloatingActionButton ||
    w is PopupMenuButton ||
    w is RawChip ||
    w is ChoiceChip ||
    w is FilterChip ||
    w is ActionChip ||
    w is InputChip ||
    w is ZadPressable ||
    w is ListTile ||
    w is Switch ||
    w is Checkbox ||
    w is Radio ||
    w is DropdownButton ||
    w is Tab;

bool _isHiddenInTree(Element element) {
  var hidden = false;
  element.visitAncestorElements((ancestor) {
    final w = ancestor.widget;
    if (w is Offstage && w.offstage) {
      hidden = true;
      return false;
    }
    if (w is Visibility && !w.visible) {
      hidden = true;
      return false;
    }
    if (w is Opacity && w.opacity == 0) {
      hidden = true;
      return false;
    }
    return true;
  });
  return hidden;
}

bool _hasOuterButtonAncestor(Element element) {
  var found = false;
  element.visitAncestorElements((ancestor) {
    if (_isOuterInteractiveAncestor(ancestor.widget)) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

String _describeButton(Element e) {
  final parts = <String>[];
  void collect(Element el) {
    final w = el.widget;
    if (w is Text && w.data != null && w.data!.trim().isNotEmpty) {
      parts.add(w.data!.trim());
    } else if (w is Tooltip && w.message != null && w.message!.isNotEmpty) {
      parts.add('tooltip:${w.message}');
    } else if (w is Icon && w.icon != null) {
      parts.add('icon:${w.icon!.codePoint.toRadixString(16)}');
    }
    if (parts.length < 3) el.visitChildren(collect);
  }

  collect(e);
  final keyStr = e.widget.key != null ? ' key=${e.widget.key}' : '';
  final desc = parts.isEmpty ? 'unnamed' : parts.join(' | ');
  return '${e.widget.runtimeType}$keyStr ($desc)';
}

List<String> _checkButtonSizes(WidgetTester tester, String tag) {
  final bad = <String>[];
  final seen = <String>{};
  final candidates = find.byWidgetPredicate(_isButtonWidget).evaluate();
  for (final el in candidates) {
    if (_isHiddenInTree(el)) continue;
    // Skip inner InkResponse / RawChip inside an outer button whose tap target
    // is already checked at the outer level.
    if ((el.widget is InkResponse || el.widget is RawChip) &&
        _hasOuterButtonAncestor(el)) {
      continue;
    }
    final ro = el.renderObject;
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) continue;
    final size = ro.size;
    // Zero-size widgets collapsed by animations/wrappers are not visible buttons.
    if (size.width == 0 && size.height == 0) continue;
    if (size.width < _minTapTarget - 0.01 ||
        size.height < _minTapTarget - 0.01) {
      final desc = _describeButton(el);
      final sig =
          '$desc ${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)}';
      if (seen.add(sig)) {
        bad.add('[$tag] SMALL BUTTON (<44x44): $sig');
      }
    }
  }
  return bad;
}

Future<void> _verifyScreen(
  WidgetTester tester,
  ShellHarness harness, {
  required String name,
  required Widget Function() buildScreen,
  required String expectContent,
  Future<void> Function(WidgetTester tester)? afterPump,
}) async {
  tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(
      const MethodChannel('zad/app'),
      (_) async => true,
    )
    ..setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.record/messages'),
      (_) async => null,
    );

  final failures = <String>[];
  final seenErrors = <String>{};

  for (final locale in _locales) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        final tag =
            '$name ${locale.languageCode} ${size.width.toInt()}x${size.height.toInt()} @${scale}x';
        tester.view
          ..devicePixelRatio = 1.0
          ..physicalSize = size
          ..padding = const FakeViewPadding(top: 24)
          ..viewPadding = const FakeViewPadding(top: 24);

        final prevOnError = FlutterError.onError;
        final frameErrors = <String>[];
        FlutterError.onError = (details) {
          final msg = details.exceptionAsString();
          if (!_harnessNoise.any(msg.contains)) {
            final full = details.toString();
            final loc = RegExp(r'file:///[^\s]+').firstMatch(full)?.group(0);
            final summary = msg.length > 260 ? msg.substring(0, 260) : msg;
            frameErrors.add(loc == null ? summary : '$summary ($loc)');
          }
          prevOnError?.call(details);
        };

        final root = harness.container('user-1');
        final container = ProviderContainer(
          parent: root,
          overrides: _richOverrides(),
        );
        try {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              key: ValueKey<String>(tag),
              container: container,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: ZadTheme.light(),
                locale: locale,
                supportedLocales: ZadL10n.supportedLocales,
                localizationsDelegates: ZadL10n.localizationsDelegates,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                    disableAnimations: true,
                  ),
                  child: child!,
                ),
                home: buildScreen(),
              ),
            ),
          );

          Future<void> settle([int frames = 6]) async {
            for (var i = 0; i < frames; i++) {
              await tester.pump(const Duration(milliseconds: 120));
              final beforeCount = frameErrors.length;
              final taken = tester.takeException();
              if (taken != null && frameErrors.length == beforeCount) {
                final msg = '$taken';
                if (!_harnessNoise.any(msg.contains) &&
                    !frameErrors.any(
                      (e) => e.startsWith(
                        msg.substring(0, msg.length.clamp(0, 60)),
                      ),
                    )) {
                  final summary = msg.length > 260
                      ? msg.substring(0, 260)
                      : msg;
                  frameErrors.add(summary);
                }
              }
            }
          }

          await settle();
          // Dismiss any first-launch bottom sheet (e.g., permissions intro on Home).
          final sheet = find.byType(BottomSheet);
          if (sheet.evaluate().isNotEmpty) {
            Navigator.of(tester.element(sheet.first)).pop();
            await settle(4);
          }
          if (afterPump != null) {
            await afterPump(tester);
            await settle(4);
          }

          void collect(String stepTag) {
            for (final err in frameErrors) {
              if (seenErrors.add('$stepTag::$err')) {
                failures.add('[$stepTag] ERROR: $err');
              }
            }
            frameErrors.clear();
            for (final b in _checkButtonSizes(tester, stepTag)) {
              if (seenErrors.add(b)) failures.add(b);
            }
          }

          var sawContent = find
              .textContaining(expectContent)
              .evaluate()
              .isNotEmpty;

          collect('$tag top');

          // Scroll through the page so off-screen slivers and rows are built
          // and verified for overflows and button sizes.
          final scrollables = find
              .byWidgetPredicate(
                (w) =>
                    w is Scrollable &&
                    (w.axisDirection == AxisDirection.down ||
                        w.axisDirection == AxisDirection.up),
              )
              .evaluate()
              .where((e) => !_isHiddenInTree(e))
              .toList();
          if (scrollables.isNotEmpty) {
            final state = tester.state<ScrollableState>(
              find.byElementPredicate((e) => e == scrollables.first),
            );
            final position = state.position;
            final step = size.height * 0.75;
            for (var s = 1; s <= 40; s++) {
              final max = position.maxScrollExtent;
              if (max <= 0 || !max.isFinite) break;
              final target = (step * s).clamp(0.0, max);
              position.jumpTo(target);
              await settle(2);
              if (!sawContent &&
                  find.textContaining(expectContent).evaluate().isNotEmpty) {
                sawContent = true;
              }
              collect('$tag scroll@${target.toInt()}');
              if (target >= max) break;
            }
          }
          if (!sawContent) {
            failures.add(
              '[$tag] MISSING CONTENT: expected "$expectContent" to be drawn',
            );
          }

          // Unmount cleanly and drain any short timers started by the screen.
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 10));
          tester.takeException();
        } finally {
          FlutterError.onError = prevOnError;
          container.dispose();
          root.dispose();
        }
      }
    }
  }

  tester.view.reset();
  expect(
    failures,
    isEmpty,
    reason: '${failures.length} failure(s) on $name:\n${failures.join('\n')}',
  );
}

void main() {
  final harness = ShellHarness();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadZadFonts();
  });

  setUp(() async {
    harness.now = _now;
    await harness.open();
    await _seedRichTransactions(harness);
  });

  testWidgets('home fits small phones and big text', (tester) async {
    await _verifyScreen(
      tester,
      harness,
      name: 'home',
      buildScreen: ZadShell.new,
      expectContent: '7,270',
    );
  });

  testWidgets('money fits small phones and big text', (tester) async {
    await _verifyScreen(
      tester,
      harness,
      name: 'money',
      buildScreen: () => const FinancesScreen(),
      expectContent: 'سوبرماركت الخير المركزي',
    );
  });

  testWidgets('money obligations tab fits small phones and big text', (
    tester,
  ) async {
    await _verifyScreen(
      tester,
      harness,
      name: 'money-obligations',
      buildScreen: () => const FinancesScreen(initialTab: 1),
      expectContent: 'اشتراك الإنترنت المنزلي',
    );
  });

  testWidgets('pantry fits small phones and big text', (tester) async {
    await _verifyScreen(
      tester,
      harness,
      name: 'pantry',
      buildScreen: () => const HouseholdScreen(),
      expectContent: 'أرز بسمتي هندي',
    );
  });

  testWidgets('shopping fits small phones and big text', (tester) async {
    await _verifyScreen(
      tester,
      harness,
      name: 'shopping',
      buildScreen: () =>
          const HouseholdScreen(initialSection: HouseholdSection.shopping),
      expectContent: 'Whole Wheat Sourdough',
    );
  });

  testWidgets('pharmacy fits small phones and big text', (tester) async {
    await _verifyScreen(
      tester,
      harness,
      name: 'pharmacy',
      buildScreen: () =>
          const HouseholdScreen(initialSection: HouseholdSection.pharmacy),
      expectContent: 'كونكور ٥ مجم',
    );
  });

  testWidgets('appointments fits small phones and big text', (tester) async {
    await _verifyScreen(
      tester,
      harness,
      name: 'appointments',
      buildScreen: AppointmentsScreen.new,
      expectContent: 'كشف متابعة طبيب الأسنان',
    );
  });

  testWidgets('family fits small phones and big text', (tester) async {
    await _verifyScreen(
      tester,
      harness,
      name: 'family',
      buildScreen: FamilyScreen.new,
      expectContent: 'أبو عمر',
    );
  });

  testWidgets('chat fits small phones and big text', (tester) async {
    await _verifyScreen(
      tester,
      harness,
      name: 'chat',
      buildScreen: ChatScreen.new,
      expectContent: 'تم تسجيل 640',
    );
  });

  testWidgets('notifications fits small phones and big text', (tester) async {
    await _verifyScreen(
      tester,
      harness,
      name: 'notifications',
      buildScreen: NotificationCenterScreen.new,
      expectContent: 'تنبيه نواقص المطبخ',
    );
  });

  testWidgets('settings fits small phones and big text', (tester) async {
    await _verifyScreen(
      tester,
      harness,
      name: 'settings',
      buildScreen: SettingsScreen.new,
      expectContent: '7,270',
    );
  });
}
