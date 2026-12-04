// Item 25: Turkish beside Arabic and English, every key with the same
// placeholders, and a language per member that follows their account.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';

Map<String, String> _strings(String name) => <String, String>{
  for (final MapEntry(:key, :value) in (jsonDecode(
    File('lib/core/l10n/$name').readAsStringSync(),
  ) as Map<String, dynamic>).entries)
    if (!key.startsWith('@')) key: value as String,
};

final RegExp _open = RegExp(r'\{(\w+)(\}|, (plural|select),)');
final RegExp _branch = RegExp(r'\s*=?\w+\s*\{');

/// The arguments of an ICU message, `name:` or `name:plural`. Walks into the
/// branches, so a branch body of one word is not taken for a placeholder.
Set<String> _args(String s) {
  final found = <String>{};
  int walk(int from) {
    var i = from;
    while (i < s.length && s[i] != '}') {
      final m = s[i] == '{' ? _open.matchAsPrefix(s, i) : null;
      if (m == null) {
        i++;
        continue;
      }
      found.add('${m[1]}:${m[3] ?? ''}');
      i = m.end;
      if (m[2] == '}') continue;
      for (
        var b = _branch.matchAsPrefix(s, i);
        b != null;
        b = _branch.matchAsPrefix(s, i)
      ) {
        i = walk(b.end) + 1;
      }
      i = s.indexOf('}', i) + 1;
    }
    return i;
  }

  walk(0);
  return found;
}

class _Account implements AccountLanguage {
  new({this.saved, this.offline = false});

  @override
  final String userId = 'u1';

  @override
  String? saved;

  bool offline;

  @override
  Future<void> save(String name) async {
    if (offline) throw StateError('offline');
    saved = name;
  }
}

ProviderContainer _container(AccountLanguage? account) {
  final container = ProviderContainer(
    overrides: [accountLanguageProvider.overrideWithValue(account)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('Turkish has every English key and no other', () {
    final en = _strings('app_en.arb').keys.toSet();
    final tr = _strings('app_tr.arb').keys.toSet();
    expect(en.difference(tr), isEmpty, reason: 'missing in Turkish');
    expect(tr.difference(en), isEmpty, reason: 'Turkish has extra keys');
  });

  test('every Turkish string keeps the English placeholders', () {
    final en = _strings('app_en.arb');
    final tr = _strings('app_tr.arb');
    final bad = <String>[
      for (final key in en.keys)
        if (_args(en[key]!).difference(_args(tr[key]!)).isNotEmpty ||
            _args(tr[key]!).difference(_args(en[key]!)).isNotEmpty)
          '$key: ${_args(en[key]!)} vs ${_args(tr[key]!)}',
    ];
    expect(bad, isEmpty);
  });

  test('Turkish by hand, and from the phone once the app follows it', () {
    expect(
      resolveAppLocale(AppLanguage.turkish, const Locale('ar')),
      const Locale('tr'),
    );
    expect(
      resolveAppLocale(AppLanguage.system, const Locale('tr', 'TR')),
      const Locale('ar'),
    );
    expect(
      resolveAppLocale(
        AppLanguage.system,
        const Locale('tr', 'TR'),
        englishFollowsPhone: true,
      ),
      const Locale('tr'),
    );
    expect(lookupZadL10n(const Locale('tr')).navHome, 'Ana sayfa');
  });

  test(
    'the account language wins over the phone and is written back',
    () async {
      final account = _Account(saved: 'turkish');
      final container = _container(account);
      expect(container.read(appLanguageProvider), AppLanguage.turkish);

      container.read(appLanguageProvider.notifier).choose(AppLanguage.english);
      await Future<void>.delayed(Duration.zero);
      expect(account.saved, 'english');
    },
  );

  test('an account with no choice, or offline, keeps the app working', () {
    expect(
      _container(_Account()).read(appLanguageProvider),
      AppLanguage.system,
    );
    final container = _container(_Account(offline: true));
    container.read(appLanguageProvider.notifier).choose(AppLanguage.turkish);
    expect(container.read(appLanguageProvider), AppLanguage.turkish);
  });
}
