// A saved brand is shown and can be forgotten; a refusal keeps it and says so.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/brain/data/item_preferences_remote.dart';
import 'package:zad/features/brain/presentation/item_preferences_card.dart';

class _Remote implements ItemPreferencesRemote {
  new({required this.fails});

  final bool fails;
  bool cleared = false;

  @override
  Future<List<ItemPreference>> load() async => <ItemPreference>[
    if (!cleared)
      (id: 'p', item: 'لبن', kind: 'preferred_brand', brand: 'جهينة'),
  ];

  @override
  Future<void> clear(String id) async {
    if (fails) throw StateError('refused');
    cleared = true;
  }
}

void main() {
  for (final fails in <bool>[false, true]) {
    testWidgets('forget a brand, refused: $fails', (t) async {
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            itemPreferencesRemoteProvider.overrideWithValue(
              _Remote(fails: fails),
            ),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            home: const Scaffold(body: ItemPreferencesCard()),
          ),
        ),
      );
      await t.pump();
      expect(
        find.byKey(const ValueKey<String>('item-pref-clear-p')),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey<String>('item-pref-clear-p')));
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.byKey(const ValueKey<String>('item-pref-clear-p')),
        fails ? findsOneWidget : findsNothing,
      );
      expect(find.byType(SnackBar), findsOneWidget);
    });
  }
}
