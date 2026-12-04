// بند ٥٠ part 6: monthly observations, dose records, care reminders and the
// on-phone PDF.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/glucose/application/glucose_notes.dart';
import 'package:zad/shared/glucose/application/glucose_report_pdf.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';
import 'package:zad/shared/glucose/domain/glucose_patterns.dart';
import 'package:zad/shared/pdf/pdf_text.dart';

final ZadL10n _l = lookupZadL10n(const Locale('ar'));
final DateTime _now = DateTime(2026, 12, 4, 20);

const GlucoseSettings _settings = GlucoseSettings(
  enabled: true,
  unit: GlucoseUnit.mgDl,
  high: 180,
  low: 70,
);

GlucoseReading _r(int daysAgo, int hour, double value) => GlucoseReading(
  id: '$daysAgo-$hour-$value',
  value: value,
  unit: GlucoseUnit.mgDl,
  at: DateTime(_now.year, _now.month, _now.day - daysAgo, hour),
);

/// [n] readings, one a day at [hour].
List<GlucoseReading> _days(int n, int hour, double value) => <GlucoseReading>[
  for (var i = 1; i <= n; i++) _r(i, hour, value),
];

void main() {
  test('under the minimum number of readings nothing is described', () {
    final data = GlucoseData(
      settings: _settings,
      readings: _days(kMinPatternReadings - 1, 8, 250),
    );
    final p = patternsOf(data, _now);
    expect(p.enough, isFalse);
    expect(p.slots, isEmpty);
    final lines = patternLines(data, _now, _l);
    expect(lines, hasLength(1));
    expect(lines.single, contains('${kMinPatternReadings - 1}'));
  });

  test('old readings do not count towards the month', () {
    final data = GlucoseData(
      settings: _settings,
      readings: <GlucoseReading>[
        ..._days(10, 8, 100),
        for (var i = 40; i < 60; i++) _r(i, 8, 100),
      ],
    );
    expect(patternsOf(data, _now).count, 10);
  });

  test('repeated highs in a part of the day are noted', () {
    final data = GlucoseData(
      settings: _settings,
      readings: <GlucoseReading>[..._days(8, 8, 220), ..._days(8, 13, 100)],
    );
    final p = patternsOf(data, _now);
    final morning = p.slots.firstWhere((s) => s.slot == DaySlot.morning);
    expect(morning.high, 8);
    expect(morning.average, 220);
    expect(p.slots.firstWhere((s) => s.slot == DaySlot.midday).high, 0);
  });

  test('with no limits of their own nothing is called high or low', () {
    final data = GlucoseData(
      settings: const GlucoseSettings(enabled: true, unit: GlucoseUnit.mgDl),
      readings: _days(20, 8, 400),
    );
    final slot = patternsOf(data, _now).slots.single;
    expect(slot.high, 0);
    expect(slot.low, 0);
  });

  test('sleep is compared only when opted in', () {
    GlucoseData data({required bool optIn}) => GlucoseData(
      settings: GlucoseSettings(
        enabled: true,
        unit: GlucoseUnit.mgDl,
        high: 180,
        low: 70,
        sleepInPatterns: optIn,
      ),
      readings: <GlucoseReading>[..._days(8, 2, 60), ..._days(8, 13, 100)],
      sleepBed: 23 * 60,
      sleepWake: 7 * 60,
    );
    expect(patternsOf(data(optIn: false), _now).sleep, isNull);
    final sleep = patternsOf(data(optIn: true), _now).sleep!;
    expect(sleep.outInSleep, 8);
    expect(sleep.outAll, 8);
  });

  test('the server sends sleep times as text', () {
    final data = GlucoseData.fromJson(<String, dynamic>{
      'sleep': <String, dynamic>{'bed': '23:30:00', 'wake': '07:00:00'},
    });
    expect(data.sleepBed, 23 * 60 + 30);
    expect(data.sleepWake, 7 * 60);
  });

  test('every note is an observation: no cause, no diagnosis, no advice', () {
    final banned = RegExp(
      'سبب|بسبب|تشخيص|لازم|ممنوع|زوّد|قلّل|'
      'because|caus|diagnos|should|increase|reduce|'
      'çünkü|neden|tanı|teşhis',
      caseSensitive: false,
    );
    for (final name in <String>['ar', 'ar_SA', 'en', 'tr']) {
      final arb = jsonDecode(
        File('lib/core/l10n/app_$name.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final e in arb.entries) {
        if (!e.key.startsWith('glNote') && !e.key.startsWith('glRegularity')) {
          continue;
        }
        expect(e.value, isNot(matches(banned)), reason: '$name ${e.key}');
        if (e.key.startsWith('glNote')) {
          expect(
            e.value,
            matches(RegExp('^(ملاحظة|Observation|Gözlem)')),
            reason: '$name ${e.key}',
          );
        }
      }
    }
  });

  test('dose records count what is logged per insulin', () {
    final data = GlucoseData(
      settings: _settings,
      regimens: const <InsulinRegimen>[
        InsulinRegimen(
          id: 'a',
          kind: InsulinKind.long,
          name: 'Basal',
          times: <String>['22:00'],
        ),
      ],
      doses: <InsulinDose>[
        for (final (d, h) in <(int, int)>[(1, 22), (2, 22), (2, 9), (45, 22)])
          InsulinDose(
            id: '$d-$h',
            regimenId: 'a',
            kind: InsulinKind.long,
            units: 10,
            at: DateTime(_now.year, _now.month, _now.day - d, h),
          ),
      ],
    );
    final r = regularityOf(data, _now).single;
    expect(r.doses, 3);
    expect(r.days, 2);
    expect(r.perDay, 1);
  });

  test('HbA1c is due the interval after the last test, month ends clamped', () {
    expect(
      hba1cDueOn(GlucoseSettings(lastHba1c: DateTime(2026, 11, 30))),
      DateTime(2027, 2, 28),
    );
    expect(hba1cDueOn(const GlucoseSettings()), isNull);
  });

  test('reminders: only ahead, only when on, only for entered dates', () {
    final on = GlucoseSettings(
      enabled: true,
      lastHba1c: DateTime(2026, 9, 20),
      nextCheckup: DateTime(2026, 12, 5),
    );
    expect(
      <(CareKind, DateTime)>[
        for (final r in careReminders(on, _now)) (r.kind, r.at),
      ],
      <(CareKind, DateTime)>[
        (CareKind.hba1c, DateTime(2026, 12, 13, 10)),
        (CareKind.hba1c, DateTime(2026, 12, 20, 10)),
        // The day before the visit has passed 10:00 already.
        (CareKind.checkup, DateTime(2026, 12, 5, 10)),
      ],
    );
    expect(
      careReminders(
        GlucoseSettings(lastHba1c: on.lastHba1c, nextCheckup: on.nextCheckup),
        _now,
      ),
      isEmpty,
    );
    expect(careReminders(const GlucoseSettings(enabled: true), _now), isEmpty);
  });

  test('the PDF is built on the phone, in Arabic and in English', () async {
    final font = ByteData.sublistView(
      File(monthlyReportFontAsset).readAsBytesSync(),
    );
    final data = GlucoseData(
      settings: _settings,
      readings: <GlucoseReading>[..._days(30, 8, 220), ..._days(30, 20, 100)],
      regimens: const <InsulinRegimen>[
        InsulinRegimen(id: 'a', kind: InsulinKind.meal, name: 'NovoRapid'),
      ],
    );
    for (final rtl in <bool>[true, false]) {
      final bytes = await buildGlucoseReportPdf(
        data,
        font: font,
        now: _now,
        l: _l,
        rtl: rtl,
        context: (c) => c,
        kind: (k) => k.name,
      );
      expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
    }
  });

  test('only the patient shares it: one entry point, on their own screen', () {
    final callers = <String>[
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path.endsWith('glucose_report_pdf.dart') &&
            f.readAsStringSync().contains('buildGlucoseReportPdf('))
          f.path.split('/').last,
    ];
    expect(callers, <String>['glucose_month_section.dart']);
    final users = <String>[
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path.endsWith('glucose_month_section.dart') &&
            f.readAsStringSync().contains('GlucoseMonthSection('))
          f.path.split('/').last,
    ];
    expect(users, <String>['glucose_screen.dart']);
  });
}
