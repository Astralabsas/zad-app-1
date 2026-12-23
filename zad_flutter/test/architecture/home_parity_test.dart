// Nothing the old Home or its menu offered may vanish from the new one by
// accident: each block and each menu door is in the new layout, or is named
// here with the reason it is not.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/app/shell/zad_chrome.dart';

/// Old blocks the new Home leaves out on purpose.
const Map<String, String> _replaced = <String, String>{
  'HomeModeSwitcher': 'switches between the old layouts; the look replaced it',
  'HomeModeSuggestCard': 'suggests an old layout',
  'HomeGlanceCard': 'HomeFigures shows the same numbers',
};

String _read(String name) =>
    File('lib/features/home/presentation/$name').readAsStringSync();

/// Every widget handed to `_block(…)`, whatever wraps it.
Set<String> _blocks(String source) => <String>{
  for (final m in RegExp(
    r'_block\(\s*(?:const\s+)?(?:ZadAppearOnEntry\(\s*child:\s*(?:const\s+)?)?'
    r'(?:ZadSlots\.)?(\w+)',
  ).allMatches(source))
    if (!m[1]!.startsWith('_') && m[1] != 'ref') m[1]!,
};

void main() {
  test('the new Home keeps every block of the old one', () {
    final old = _blocks(_read('home_screen.dart'));
    expect(old.length, greaterThan(35), reason: 'the old list was not read');
    final now = _read('today_page.dart');
    expect(
      old.where(
        (b) => !_replaced.containsKey(b) && !RegExp('\\b$b\\b').hasMatch(now),
      ),
      isEmpty,
    );
  });

  test('the new menu keeps every door of the old one', () {
    final now = <String>{for (final e in zadHouseMapEntries) e.id};
    expect(
      zadDrawerEntries.map((e) => e.id).where((id) => !now.contains(id)),
      isEmpty,
    );
  });

  test('Home still opens the mic, the camera and the quick expense', () {
    final now = _read('today_page.dart');
    for (final key in <String>['today-mic', 'today-camera', 'today-expense']) {
      expect(now, contains("'$key'"));
    }
  });
}
