/// رفيق زاد's little stories (ZAD_PLAN ٥.٣): «حلمت بالليل…» in the morning,
/// a weekly word about the week, and both growing up with it — a young pet
/// talks small, a grown one talks wise. Each is a template over real data
/// (yesterday's biggest expense, the days logged this week); none calls a
/// model, none scolds about money, and the dream is told as the pet's dream,
/// a character's fiction, never as Zad claiming to be a person.
library;

import 'dart:math' as math;

import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

/// Mornings, on the account's clock, when the pet tells its dream.
bool isDreamHour(int hour) => hour >= 5 && hour < 12;

/// A pet from this stage on talks like a grown one.
bool isGrown(CompanionStage stage) => stage.index >= 2;

/// What the pet says.
abstract final class PetStories {
  /// Last night's dream, from [yesterday]'s biggest expense; null without
  /// one — no dream is made up about a day with nothing logged.
  static String? dream(
    ZadL10n l, {
    required List<ZadTransaction> yesterday,
    required CompanionStage stage,
    math.Random? rng,
  }) {
    final spent = yesterday
        .where((t) => t.kind == TxnKind.expense && t.isExpense && t.amount > 0)
        .toList();
    if (spent.isEmpty) return null;
    spent.sort((a, b) => b.amount.compareTo(a.amount));
    final top = spent.first;
    final what = (top.merchantName?.trim().isNotEmpty ?? false)
        ? top.merchantName!.trim()
        : top.title.trim();
    if (what.isEmpty) return null;
    final lines = isGrown(stage)
        ? <String>[l.petDreamTalked(what), l.petDreamMarket(what)]
        : <String>[l.petDreamChase(what), l.petDreamPlay(what)];
    return lines[(rng ?? math.Random()).nextInt(lines.length)];
  }

  /// The weekly word: [days] of [goal] days logged this week.
  static String weekly(
    ZadL10n l, {
    required int days,
    required int goal,
    required CompanionStage stage,
    math.Random? rng,
  }) {
    final grown = isGrown(stage);
    final List<String> lines;
    if (days >= goal) {
      lines = grown
          ? <String>[l.petWeekDoneGrown(days)]
          : <String>[l.petWeekDoneYoung(days)];
    } else if (days > 0) {
      lines = grown
          ? <String>[l.petWeekSomeGrown(days)]
          : <String>[l.petWeekSomeYoung(days)];
    } else {
      lines = grown ? <String>[l.petWeekNewGrown] : <String>[l.petWeekNewYoung];
    }
    return lines[(rng ?? math.Random()).nextInt(lines.length)];
  }
}
