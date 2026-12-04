/// The words for the month's patterns and dose records, shared by the screen
/// and the PDF so they never differ. Every pattern is a «ملاحظة».
library;

import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';
import 'package:zad/shared/glucose/domain/glucose_patterns.dart';

/// The part of the day.
String daySlotName(ZadL10n l, DaySlot slot) => switch (slot) {
  DaySlot.night => l.glSlotNight,
  DaySlot.morning => l.glSlotMorning,
  DaySlot.midday => l.glSlotMidday,
  DaySlot.evening => l.glSlotEvening,
};

/// The notes, or the one line saying there is not enough yet.
List<String> patternLines(GlucoseData data, DateTime now, ZadL10n l) {
  final p = patternsOf(data, now);
  final unit = data.settings.unit;
  if (unit == null || !p.enough) {
    return <String>[l.glPatternsNotEnough(kMinPatternReadings, p.count)];
  }
  final lines = <String>[];
  for (final s in p.slots) {
    final name = daySlotName(l, s.slot);
    final average = '${formatHealthNumber(s.average)} ${unit.label}';
    lines.add(l.glNoteAverage(name, average, s.count));
    if (s.high >= kMinRepeats) {
      lines.add(l.glNoteHigh(name, s.high, s.count));
    }
    if (s.low >= kMinRepeats) lines.add(l.glNoteLow(name, s.low, s.count));
  }
  final sleep = p.sleep;
  if (sleep != null) {
    lines.add(l.glNoteSleep(sleep.outInSleep, sleep.outAll));
  }
  return lines.isEmpty ? <String>[l.glPatternsNone] : lines;
}

/// One line per insulin: what is logged, never what was «missed».
List<String> regularityLines(GlucoseData data, DateTime now, ZadL10n l) =>
    <String>[
      for (final r in regularityOf(data, now))
        if (r.perDay == 0)
          l.glRegularityNoTimes(r.name, r.doses, r.days)
        else
          l.glRegularity(r.name, r.doses, r.days, r.perDay),
    ];
