/// «البيت الحي»: what each room of the drawn house says and opens. One short
/// live status line and opens its real section. Draws from providers
/// defensively so a missing/slow source never blanks the screen.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/application/home_lead.dart';
import 'package:zad/features/home/presentation/home_needs.dart';
import 'package:zad/features/home/presentation/house_scene.dart';
import 'package:zad/features/home/presentation/zad_budget_card.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/companion/application/pet_care_controller.dart';
import 'package:zad/shared/companion/presentation/companion_pet.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart'
    show isChildRoleProvider;
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/roster_avatar.dart';

/// The drawn house with its live lines, and the budget card under it where
/// the page has no money card of its own.
class InteractiveHouseMap extends ConsumerWidget {
  /// Creates the map.
  const new({
    super.key,
    this.onAsk,
    this.showBudget = true,
    this.pose = CompanionState.happy,
    this.header,
  });

  /// "محتاج حاجة؟" action.
  final VoidCallback? onAsk;

  /// False where the page already has its own money card (Today).
  final bool showBudget;

  /// Zado's mood.
  final CompanionState pose;

  /// Laid over the sky (Today's greeting); the house then has no card frame.
  final Widget? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hour = ref.read(nowProvider)().toLocal().hour;
    final now = ref.read(nowProvider)();
    final roster = ref.watch(familyRosterProvider).value;
    // Alone in the roster is the same as no family.
    final online = <RosterMember>[
      for (final m in roster?.members ?? const <RosterMember>[])
        if (rosterIsOnline(m, now)) m,
    ];
    // What Zado would say in each room, filled as the statuses are read.
    final needs = <String, String>{};
    final rooms = _rooms(
      context,
      ref,
      online: (roster?.members.length ?? 0) < 2 ? null : online.length,
      needs: needs,
    );
    // The same pet as the floating one: its needs show on it, and a tap on
    // it opens its care. Signed out there is none, and Zado is the helper.
    final care = ref.watch(petCareProvider);
    final mood = care == null
        ? null
        : petMood(ref, care, ref.watch(petClockProvider)());
    final house = HouseScene(
      key: const ValueKey<String>('live-house-map'),
      rooms: rooms,
      call: _call(context, ref, rooms, needs),
      sofa: online,
      fridge: ref
          .watch(pantryControllerProvider)
          .items
          .where((i) => i.quantity > 0)
          .length,
      goLabel: context.l10n.houseNeedGo,
      sky: HouseSky.at(hour),
      askLabel: context.l10n.houseMapNeedSomething,
      onAsk: onAsk,
      pose: mood != null && mood.isNeed ? mood : pose,
      onZado: care == null ? null : () => showCompanionCareSheet(context),
      zadoLabel: care == null ? null : context.l10n.settingsCompanionSection,
      header: header,
    );
    if (!showBudget) return house;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        house,
        const SizedBox(height: ZadSpacing.md),
        const _LiveBudgetCard(),
      ],
    );
  }

  /// The server's first card leads; with none (offline, error) the first
  /// local need, most urgent first. `why` is Arabic only.
  HouseCall? _call(
    BuildContext context,
    WidgetRef ref,
    List<HouseRoom> rooms,
    Map<String, String> needs,
  ) {
    final lead = ref.watch(homeLeadProvider);
    if (lead == null) {
      for (final id in const <String>[
        'health',
        'kitchen',
        'shopping',
        'office',
      ]) {
        final line = needs[id];
        if (line != null) return HouseCall(line: line, room: id);
      }
      return null;
    }
    final id = kLeadRooms[lead.kind];
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    var line = arabic && lead.why.isNotEmpty ? lead.why : needs[id];
    if (line == null) {
      for (final r in rooms) {
        if (r.id != id) continue;
        line = r.status == context.l10n.houseMapAllGood
            ? r.name
            : '${r.name}: ${r.status}';
      }
    }
    return HouseCall(
      line: line ?? context.l10n.drawerAppointments,
      room: id,
      open: () => ZadScreens.showAppointmentsScreen(context),
    );
  }

  List<HouseRoom> _rooms(
    BuildContext context,
    WidgetRef ref, {
    required int? online,
    required Map<String, String> needs,
  }) {
    final l = context.l10n;
    final now = ref.read(nowProvider)();
    final ok = l.houseMapAllGood;
    const loading = '...';

    String pantryStatus() {
      try {
        final shortages = ref.watch(pantryControllerProvider).shortages.length;
        if (shortages > 0) {
          needs['kitchen'] = l.houseNeedKitchen(shortages);
          return l.houseMapMissing(shortages);
        }
        return ok;
      } on Object {
        return loading;
      }
    }

    String shoppingStatus() {
      try {
        final n = ref.watch(homeNeedsProvider).length;
        if (n > 0) {
          needs['shopping'] = l.houseNeedShopping(n);
          return l.houseMapItems(n);
        }
        return ok;
      } on Object {
        return loading;
      }
    }

    String healthStatus() {
      try {
        final p = ref.watch(pharmacyControllerProvider);
        final due = p.today.where((s) {
          final state = s.stateAt(now);
          return state.name == 'due' || state.name == 'overdue';
        }).length;
        if (due > 0) {
          needs['health'] = l.houseNeedDoses(due);
          return l.houseMapDoses(due);
        }
        final meds = p.medicines.length;
        return meds > 0 ? l.houseMapNoDoseNow : ok;
      } on Object {
        return loading;
      }
    }

    String officeStatus() {
      try {
        final budget = ref.watch(budgetControllerProvider);
        final spendable = budget.spendable;
        if (spendable == null) {
          needs['office'] = l.houseNeedBudget;
          return l.houseMapSetBudget;
        }
        final fmt = NumberFormat.compact(locale: context.dateLocale);
        final cur = ref.watch(shownCurrencyProvider);
        return '${fmt.format(spendable)} $cur'.trim();
      } on Object {
        return loading;
      }
    }

    // Online is all we know; it is not «at home».
    final salonStatus = switch (online) {
      null => l.houseMapOpenFamily,
      0 => l.houseMapNoneOnline,
      final n => l.houseMapOnline(n),
    };

    void openMoney() =>
        ref.read(shellNavigationProvider.notifier).open(ShellTab.money);

    final office = officeStatus();
    final health = healthStatus();
    final kitchen = pantryStatus();
    final shopping = shoppingStatus();

    return <HouseRoom>[
      HouseRoom(
        id: 'office',
        name: l.houseMapOffice,
        status: office,
        onTap: openMoney,
      ),
      HouseRoom(
        id: 'salon',
        name: l.houseMapLivingRoom,
        status: salonStatus,
        onTap: () =>
            ref.read(shellNavigationProvider.notifier).open(ShellTab.family),
      ),
      HouseRoom(
        id: 'health',
        name: l.houseMapHealth,
        status: health,
        onTap: () =>
            ZadScreens.showHouseholdSection(context, HouseholdSection.pharmacy),
      ),
      HouseRoom(
        id: 'kitchen',
        name: l.houseMapKitchen,
        status: kitchen,
        onTap: () =>
            ZadScreens.showHouseholdSection(context, HouseholdSection.pantry),
      ),
      HouseRoom(
        id: 'shopping',
        name: l.houseMapShopping,
        status: shopping,
        onTap: () =>
            ZadScreens.showHouseholdSection(context, HouseholdSection.shopping),
      ),
      HouseRoom(
        id: 'garage',
        name: l.houseMapGarage,
        status: l.houseMapOpenGarage,
        onTap: () => ZadScreens.showMaintenanceScreen(context),
      ),
      HouseRoom(
        id: 'garden',
        name: l.houseMapGarden,
        status: l.houseMapTasbih,
        onTap: () => ZadScreens.showTasbihaScreen(context),
      ),
      // The attic window: the smart home, for adults as the household chip.
      if (!ref.watch(isChildRoleProvider))
        HouseRoom(
          id: 'attic',
          name: l.smartHomeTitle,
          onTap: () => ZadScreens.showHouseholdSection(
            context,
            HouseholdSection.devices,
          ),
        ),
    ];
  }
}

class _LiveBudgetCard extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final tokens = zadLookTokens(ref.watch(zadLookProvider));
    final money = ref.watch(budgetControllerProvider);
    final snap = money.snapshot;
    final spendable = money.spendable;
    final currency = ref.watch(shownCurrencyProvider);
    final fmt = NumberFormat('#,##0', 'en');
    String n(num? v) => v == null ? '—' : fmt.format(v);
    final left = snap?.daysLeft ?? 0;
    final cycle = snap?.cycleLengthDays ?? 0;
    final room = money.spent + (spendable ?? 0);

    return ZadBudgetCard(
      tokens: tokens,
      title: l.homeFigureMoney,
      amount: n(spendable),
      currency: currency,
      spentShare: room > 0 ? money.spent / room : 0,
      todayShare: cycle > 0 ? (cycle - left) / cycle : 0,
      todayLabel: l.budgetCardToday,
      figures: <(String, String)>[
        (l.budgetCardSpent, n(money.spent)),
        (l.budgetCardReserved, n(snap?.committed)),
        (l.budgetCardDaysLeft, '$left'),
      ],
      primaryLabel: l.budgetCardLog,
      onPrimary: () => ZadScreens.showQuickExpenseSheet(context),
      secondaryLabel: l.budgetCardDetails,
      onSecondary: () => spendable == null
          ? ZadScreens.showMonthlyLimitSheet(context)
          : ref.read(shellNavigationProvider.notifier).open(ShellTab.money),
      onTap: () => spendable == null
          ? ZadScreens.showMonthlyLimitSheet(context)
          : ref.read(shellNavigationProvider.notifier).open(ShellTab.money),
    );
  }
}
