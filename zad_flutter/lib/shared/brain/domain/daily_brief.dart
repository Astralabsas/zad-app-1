/// «موجز زاد النهارده»: the few things that matter today, out of what is
/// already on the device.
///
/// زاد's home used to be seventeen section tiles and a card per feature — the
/// customer had to go and look. The brief is the brain looking for them: a
/// dose that is due, what ran out, an instalment due in the next days, a
/// budget that is already over (owner, 2026-09-30,
/// docs/agent/ZAD_BRAIN_PLAN.md). Pure: no clock, no network, no model call —
/// the screen opens on it instantly (CLAUDE.md: no LLM call on screen open).
library;

import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/affiliate/domain/buy_item.dart';
import 'package:zad/shared/inventory/domain/consumption_rate.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/product_family.dart';
import 'package:zad/shared/pharmacy/domain/dose_slot.dart';
import 'package:zad/shared/subscriptions/domain/bnpl.dart';
import 'package:zad/shared/subscriptions/domain/subscription.dart';

/// What one line of the brief is about.
enum BriefKind {
  /// A dose to take now.
  doseDue,

  /// Doses today that passed their window with nothing recorded.
  dosesMissed,

  /// More spent than the period had.
  overspent,

  /// A subscription, bill or instalment due within a few days.
  renewal,

  /// Things that ran out or are running low.
  shortage,

  /// Things someone in the family chat said the house needs («محتاجين عيش»).
  familyNeed,

  /// Things still in the house that the usage rate says run out within days
  /// («هيخلص إمتى؟», ZAD_PLAN ٣.٥).
  runningOut,

  /// A medicine with five days or fewer left (the server's home state).
  medicineLow,

  /// The budget is in danger before it goes below zero (the server's
  /// home state, `threat = DANGER`).
  budgetDanger,

  /// A season starts within three weeks (the server's home state).
  seasonAhead,
}

/// Where a kind sits in the brief, most urgent first: the server's lines
/// fall in beside the phone's own of the same weight.
int briefRank(BriefKind kind) => switch (kind) {
  BriefKind.doseDue => 0,
  BriefKind.dosesMissed => 1,
  BriefKind.medicineLow => 2,
  BriefKind.overspent || BriefKind.budgetDanger => 3,
  BriefKind.renewal => 4,
  BriefKind.shortage => 5,
  BriefKind.runningOut => 6,
  BriefKind.familyNeed => 7,
  BriefKind.seasonAhead => 8,
};

/// Whole days [group] lasts at its members' rates, and whether any rate is
/// only an estimate. Null when it is out, or no member has a rate.
({int days, bool approximate, double perDay})? _daysLeft(
  PantryGroup group,
  Map<String, ConsumptionRate> rates,
) {
  if (group.isOut) return null;
  var perDay = 0.0;
  var approximate = false;
  for (final m in group.members) {
    final rate = rates[rateKey(m.itemName)];
    if (rate == null || rate.perDay <= 0) continue;
    perDay += rate.perDay;
    approximate = approximate || !rate.known;
  }
  if (perDay <= 0) return null;
  return (
    days: (group.total / perDay).floor(),
    approximate: approximate,
    perDay: perDay,
  );
}

/// Where one line of the brief came from (ZAD_PLAN ٦.٤, «ليه؟»): the screen
/// words it, so the numbers here are the ones the line was decided on — the
/// customer can check them, and a wrong one is visible.
enum BriefWhyKind {
  /// From the medicine's schedule.
  dose,

  /// Doses whose window passed with nothing recorded.
  missed,

  /// The period's available money is below zero.
  overspent,

  /// From a subscription the customer recorded.
  renewal,

  /// At or under the threshold set for it.
  shortage,

  /// What is left ÷ the measured daily usage.
  runningOut,

  /// The same, from a usage that is still an estimate.
  runningOutApprox,

  /// Said in the family chat.
  family,

  /// Pills left ÷ doses a day, from the pharmacy (server).
  medicineLow,

  /// The period's available over its days, against the spending pace.
  budgetDanger,

  /// From the Umm al-Qura calendar in the account's zone.
  season,
}

/// The reason behind one line, with the figures it was decided on.
class BriefWhy {
  /// Creates a reason.
  const new(
    this.kind, {
    this.name = '',
    this.time = '',
    this.count = 0,
    this.left = 0,
    this.perDay = 0,
    this.threshold = 0,
  });

  /// Which reason.
  final BriefWhyKind kind;

  /// The medicine, subscription or item it is about.
  final String name;

  /// The dose's time.
  final String time;

  /// Missed doses.
  final int count;

  /// What is left in the house, in the item's own unit.
  final double left;

  /// The daily usage it runs out at.
  final double perDay;

  /// The threshold an item counts as low at.
  final double threshold;
}

/// A family-chat need: the insight it came as, the item, and who said it.
typedef FamilyNeed = ({String id, String item, String? who});

/// One line of the brief.
class BriefItem {
  /// Creates a line.
  const new({
    required this.kind,
    required this.title,
    required this.detail,
    this.why,
    this.dose,
    this.needs = const <FamilyNeed>[],
    this.buy = const <BuyItem>[],
  });

  /// The things the line names as missing or running out, to buy.
  final List<BuyItem> buy;

  /// «ليه؟» — where the line came from; null when there is nothing to add.
  final BriefWhy? why;

  /// What it is about, which decides where a tap goes.
  final BriefKind kind;

  /// The line.
  final String title;

  /// The line under it.
  final String detail;

  /// For [BriefKind.doseDue]: the dose «خدتها» records.
  final DoseSlot? dose;

  /// For [BriefKind.familyNeed]: what «ضيفهم» puts on the shopping list.
  final List<FamilyNeed> needs;
}

String _money(double v, String currency) {
  final pattern = v % 1 == 0 ? '#,##0' : '#,##0.##';
  return '${NumberFormat(pattern, 'en').format(v)} $currency'.trim();
}

String _whenIn(int days, ZadL10n l) => switch (days) {
  <= 0 => l.briefToday,
  1 => l.briefTomorrow,
  2 => l.briefAfterTomorrow,
  _ => l.briefInDays(days),
};

/// The brief for [today] (a civil date in the account's zone) at [now], most
/// urgent first, at most [max] lines. Empty when nothing needs the customer.
List<BriefItem> dailyBrief({
  required List<InventoryItem> pantry,
  required List<DoseSlot> doses,
  required List<Subscription> subscriptions,
  required DateTime today,
  required DateTime now,
  double? spendable,
  String currency = '',
  List<FamilyNeed> familyNeeds = const <FamilyNeed>[],
  Map<String, ConsumptionRate> rates = const <String, ConsumptionRate>{},
  int renewalWithinDays = 3,
  int runOutWithinDays = 3,
  int max = 5,
  ZadL10n? l10n,
}) {
  final l = l10n ?? zadL10nArabic;
  final items = <BriefItem>[];

  // Doses first: a missed tablet costs more than a missed discount.
  DoseSlot? due;
  var missed = 0;
  for (final slot in doses) {
    switch (slot.stateAt(now)) {
      case DoseState.due:
        due ??= slot;
      case DoseState.missed:
        missed++;
      case DoseState.upcoming || DoseState.taken:
        break;
    }
  }
  if (due != null) {
    items.add(
      BriefItem(
        kind: BriefKind.doseDue,
        title: l.briefDoseTitle(due.medicine.name),
        detail: l.briefDoseDetail('${due.time}'),
        why: BriefWhy(
          BriefWhyKind.dose,
          name: due.medicine.name,
          time: '${due.time}',
        ),
        dose: due,
      ),
    );
  }
  if (missed > 0) {
    items.add(
      BriefItem(
        kind: BriefKind.dosesMissed,
        title: l.briefMissedTitle(missed),
        detail: l.briefMissedDetail,
        why: BriefWhy(BriefWhyKind.missed, count: missed),
      ),
    );
  }

  if (spendable != null && spendable < 0) {
    items.add(
      BriefItem(
        kind: BriefKind.overspent,
        title: l.briefOverspentTitle(_money(-spendable, currency)),
        detail: l.briefOverspentDetail,
        why: const BriefWhy(BriefWhyKind.overspent),
      ),
    );
  }

  final soon = <(Subscription, int)>[
    for (final s in subscriptions)
      if (s.isActive)
        if (s.nextRenewalFrom(today) case final next?)
          if (next.difference(today).inDays case final days
              when days >= 0 && days <= renewalWithinDays)
            (s, days),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  for (final (s, days) in soon.take(2)) {
    final bnpl = bnplProviderOf(s.title, s.provider);
    items.add(
      BriefItem(
        kind: BriefKind.renewal,
        title: bnpl != null
            ? l.briefInstalment(bnpl.name, _whenIn(days, l))
            : l.briefRenewal(s.title, _whenIn(days, l)),
        detail: _money(s.amount, currency),
        why: BriefWhy(BriefWhyKind.renewal, name: s.title),
      ),
    );
  }

  // An item with a forecast is said once, with its day, not again as «ناقصك».
  // One bought every couple of months is neither (ZAD_PLAN ٣.١٠).
  final short = <String>[];
  final shortBuy = <BuyItem>[];
  final runningBuy = <String, String?>{};
  BriefWhy? shortWhy;
  final runningOut = <(String, int, bool, double, double)>[];
  for (final g in groupPantry(pantry)) {
    if (g.isOccasional) continue;
    final left = _daysLeft(g, rates);
    if (left != null && left.days <= runOutWithinDays) {
      runningBuy[g.name] = g.members.first.category;
      runningOut.add((
        g.name,
        left.days,
        left.approximate,
        g.total,
        left.perDay,
      ));
    } else if (g.isLow) {
      short.add(g.name);
      shortBuy.add((name: g.name, category: g.members.first.category));
      shortWhy ??= BriefWhy(
        BriefWhyKind.shortage,
        name: g.name,
        left: g.total,
        threshold: g.threshold,
      );
    }
  }
  runningOut.sort((a, b) => a.$2.compareTo(b.$2));
  if (short.isNotEmpty) {
    final named = short.take(3).join(l.briefListComma);
    final more = short.length > 3 ? l.briefMore(short.length - 3) : '';
    items.add(
      BriefItem(
        kind: BriefKind.shortage,
        title: l.briefShortTitle('$named$more'),
        detail: l.briefShortDetail,
        why: shortWhy,
        buy: shortBuy,
      ),
    );
  }

  if (runningOut.isNotEmpty) {
    final named = runningOut
        .take(3)
        .map((r) {
          final when = _whenIn(r.$2, l);
          return '${r.$1} ${r.$3 ? l.briefAbout(when) : when}';
        })
        .join(l.briefListComma);
    final more = runningOut.length > 3
        ? l.briefMore(runningOut.length - 3)
        : '';
    items.add(
      BriefItem(
        kind: BriefKind.runningOut,
        title: l.briefRunningTitle('$named$more'),
        detail: runningOut.any((r) => r.$3)
            ? l.briefRunningEstimate
            : l.briefRunningRate,
        // The soonest one, with its own figures.
        why: BriefWhy(
          runningOut.first.$3
              ? BriefWhyKind.runningOutApprox
              : BriefWhyKind.runningOut,
          name: runningOut.first.$1,
          left: runningOut.first.$4,
          perDay: runningOut.first.$5,
        ),
        // Soonest first, as the title names them.
        buy: <BuyItem>[
          for (final r in runningOut) (name: r.$1, category: runningBuy[r.$1]),
        ],
      ),
    );
  }

  if (familyNeeds.isNotEmpty) {
    final named = familyNeeds.take(3).map((n) => n.item).join(l.briefListComma);
    final more = familyNeeds.length > 3
        ? l.briefMore(familyNeeds.length - 3)
        : '';
    final who = <String>{
      for (final n in familyNeeds)
        if (n.who case final w? when w.isNotEmpty) w,
    };
    items.add(
      BriefItem(
        kind: BriefKind.familyNeed,
        title: l.briefFamilyTitle('$named$more'),
        detail: who.isEmpty
            ? l.briefFamilyNobody
            : l.briefFamilySaid(who.length, who.join(l.briefAndJoin)),
        why: const BriefWhy(BriefWhyKind.family),
        needs: familyNeeds,
      ),
    );
  }

  return items.take(max).toList();
}
