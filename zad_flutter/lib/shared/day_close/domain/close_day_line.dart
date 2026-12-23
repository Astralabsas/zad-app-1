/// The line «اقفل يومك» opens with: what Zad saw today. The same words as the
/// server's template (`zad-brain/voiceMoments.ts`, `close_day`), so the
/// message at 9:30 and the card on home say one thing.
library;

import 'package:zad/core/l10n/l10n.dart';

/// One expense seen today.
typedef SeenExpense = ({String name, double amount});

/// «النهارده شفت ٣ حاجات: قهوة 50، … فيه حاجة كاش؟», newest first, three
/// named at most.
String closeDayLine(List<SeenExpense> seen, {String? currency, ZadL10n? l10n}) {
  final l = l10n ?? zadL10nArabic;
  if (seen.isEmpty) return l.closeDayNothing;
  final cur = currency == null || currency.isEmpty ? '' : ' $currency';
  final listed = seen
      .take(3)
      .map(
        (s) =>
            '${s.name.isEmpty ? l.closeDayUnnamed : s.name} '
            '${s.amount.round()}$cur',
      )
      .join(l.briefListComma);
  final more = seen.length - 3;
  return l.closeDaySeen(
    l.closeDayThings(seen.length),
    listed,
    more > 0 ? l.closeDayAndMore(more) : '',
  );
}

/// What the sheet says after a close. [xp] 0 = no points this time.
String closeDayThanks({
  required bool already,
  required int xp,
  required bool petAte,
  ZadL10n? l10n,
}) {
  final l = l10n ?? zadL10nArabic;
  if (already) return l.closeDayAlready;
  return l.closeDayDone(
    xp > 0 ? l.closeDayPoints(xp) : '',
    petAte ? l.closeDayDinner : '',
  );
}
