// The analysis answer: the server's real shape parses, anything else is null,
// and every finding and need the function can return has words in the app.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/domain/analysis_view.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_findings.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_format.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_needs.dart';

Map<String, dynamic> _fixture(String name) => jsonDecode(
  File('test/features/intelligence/fixtures/analysis_$name.json')
      .readAsStringSync(),
) as Map<String, dynamic>;

void main() {
  test('every fixture parses', () {
    for (final name in <String>['fresh_30', 'rich_7', 'rich_30', 'rich_90']) {
      final raw = _fixture(name);
      final view = AnalysisView.tryParse(raw)!;
      expect(view.points, hasLength((raw['points'] as List).length));
      expect(view.findings, hasLength((raw['findings'] as List).length));
      expect(view.locked, hasLength((raw['locked'] as List).length));
      expect(view.from.isUtc, isTrue);
      expect(
        view.from.toIso8601String(),
        startsWith((raw['period'] as Map)['from'] as String),
      );
    }
  });

  test('a bad answer is null, never half a page', () {
    final good = _fixture('rich_7');
    for (final bad in <Object?>[
      null,
      'x',
      <Object?>[],
      <String, Object?>{'ok': false, 'reason': 'minor_no_budget'},
      <String, Object?>{...good}..remove('totals'),
      <String, Object?>{...good, 'points': <Object?>[]},
      <String, Object?>{
        ...good,
        'categories': <Object?>[<String, Object?>{}],
      },
    ]) {
      expect(AnalysisView.tryParse(bad), isNull, reason: '$bad');
    }
  });

  test('a finding or need this app does not know is left out', () {
    final raw = _fixture('rich_7');
    final known = AnalysisView.tryParse(raw)!.findings.length;
    (raw['findings'] as List).add(<String, Object?>{'id': 'from_tomorrow'});
    (raw['locked'] as List).add(<String, Object?>{'id': 'from_tomorrow'});
    final view = AnalysisView.tryParse(raw)!;
    expect(view.findings, hasLength(known));
    expect(view.locked, isEmpty);
  });

  test('every id the function returns has words', () {
    final sql = File('../supabase/migrations/20261234230000_analysis_view.sql')
        .readAsStringSync();
    final findings = <String>{
      for (final m in RegExp(
        r"select '(\w+)'(?: as id)?, array\[",
      ).allMatches(sql))
        m.group(1)!,
    };
    final needs = <String>{
      for (final m in RegExp(r"select '(\w+)'").allMatches(
        sql.substring(sql.indexOf('into v_locked'), sql.indexOf(') k where')),
      ))
        m.group(1)!,
    };
    expect(findings, <String>{for (final f in FindingId.values) f.wire});
    expect(needs, <String>{for (final n in NeedId.values) n.name});

    final l = zadL10nArabic;
    for (final id in FindingId.values) {
      final words = findingText(l, (
        id: id,
        link: const <AnalysisArea>[],
        facts: const <String, Object?>{'dow': 1},
        days: const <DateTime>[],
      ), 'EGP');
      expect(words.say, isNotEmpty, reason: id.wire);
      expect(words.title, isNotEmpty, reason: id.wire);
    }
    for (final id in NeedId.values) {
      expect(needText(l, (id: id, have: 1, need: 4)).title, isNotEmpty);
    }
  });

  test('a whole ratio is said as a count', () {
    String say(num ratio) => findingText(zadL10nArabic, (
      id: FindingId.visitsCost,
      link: const <AnalysisArea>[],
      facts: <String, Object?>{'ratio': ratio},
      days: const <DateTime>[],
    ), 'EGP').say;
    expect(say(3.0), contains('3 مرات'));
    expect(say(3.2), contains('3.2 مرة'));
    expect(say(2.0), contains('مرتين'));
  });

  test('category_moved reads new from change_pct and gone from now', () {
    final l = zadL10nArabic;
    String title(Map<String, Object?> facts) => findingText(l, (
      id: FindingId.categoryMoved,
      link: const <AnalysisArea>[AnalysisArea.money],
      facts: <String, Object?>{'category': 'البقالة', ...facts},
      days: const <DateTime>[],
    ), 'KWD').title;

    expect(
      title(<String, Object?>{'now': 0.4, 'prev': 0, 'change_pct': null}),
      l.anCategoryNew('البقالة'),
    );
    expect(
      title(<String, Object?>{'now': 0, 'prev': 0.4, 'change_pct': -100}),
      l.anCategoryGone('البقالة'),
    );
    expect(
      title(<String, Object?>{'now': 0.4, 'prev': 5, 'change_pct': -92}),
      l.anCategoryDown('البقالة', 92),
    );
    expect(
      title(<String, Object?>{'now': 0.4, 'prev': 0.2, 'change_pct': 100}),
      l.anCategoryUp('البقالة', 100),
    );
  });

  test('missing or null share_pct parses as zero', () {
    final raw = _fixture('rich_7');
    final categories = (raw['categories'] as List).cast<Map<String, dynamic>>();
    categories[0].remove('share_pct');
    categories[1]['share_pct'] = null;
    final view = AnalysisView.tryParse(raw)!;
    expect(view.categories[0].sharePct, 0);
    expect(view.categories[1].sharePct, 0);
  });

  test('figure stays whole outside finding bars', () {
    expect(figure(46.5), '47');
  });
}
