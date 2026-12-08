// The allergy flags: kept on the device, read again when the open lines
// change, and a failed read changes nothing.

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/inventory/data/shopping_allergy.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';

import '../../support/quiet_household.dart';

class _Remote implements ShoppingAllergyRemote {
  /// Null: offline.
  Map<String, String>? flags = <String, String>{'طحينة': 'سمسم'};
  int calls = 0;

  @override
  Future<Map<String, String>> fetch() async {
    calls++;
    return await Future<Map<String, String>?>.value(flags) ??
        (throw const SocketException('offline'));
  }
}

class _List extends QuietShopping {
  @override
  ShoppingView build() => ShoppingView(items: <ShoppingItem>[_line('طحينة')]);

  void put(List<ShoppingItem> items) => state = ShoppingView(items: items);
}

ShoppingItem _line(String name) =>
    ShoppingItem(id: name, userId: 'u', itemName: name);

void main() {
  late Directory dir;
  late Box<String> box;
  late _Remote remote;
  late ProviderContainer container;

  ProviderContainer build() => ProviderContainer(
    overrides: [
      localStoreProvider.overrideWithValue(
        ZadLocalStore(
          outbox: box,
          transactions: box,
          documents: box,
          chat: box,
          inventory: box,
          shopping: box,
          pharmacy: box,
          subscriptions: box,
          device: box,
        ),
      ),
      shoppingControllerProvider.overrideWith(_List.new),
      shoppingAllergyRemoteProvider.overrideWithValue(remote),
    ],
  );

  Map<String, String> flags() => container.read(shoppingAllergyFlagsProvider);

  /// Keeps the provider alive and lets its read land.
  Future<void> settle() async {
    container.listen(shoppingAllergyFlagsProvider, (_, _) {});
    await pumpEventQueue();
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_allergy_test');
    Hive.init(dir.path);
    box = await Hive.openBox<String>('box');
    remote = _Remote();
    container = build();
  });

  tearDown(() async {
    container.dispose();
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  test('offline, the last answer still shows', () async {
    await settle();
    expect(flags(), <String, String>{'طحينة': 'سمسم'});
    container.dispose();

    remote.flags = null;
    container = build();
    await settle();
    expect(flags(), <String, String>{'طحينة': 'سمسم'});
  });

  test('read again only when the open lines change', () async {
    await settle();
    expect(remote.calls, 1);
    void put(List<ShoppingItem> items) =>
        (container.read(shoppingControllerProvider.notifier) as _List).put(
          items,
        );

    // The same lines again: nothing to ask.
    put(<ShoppingItem>[_line('طحينة')]);
    await pumpEventQueue();
    expect(remote.calls, 1);

    put(<ShoppingItem>[_line('طحينة'), _line('لبن')]);
    await settle();
    expect(remote.calls, 2);

    put(const <ShoppingItem>[]);
    await pumpEventQueue();
    expect(container.read(shoppingAllergyFlagsProvider), isEmpty);
    expect(remote.calls, 2, reason: 'nothing open, nothing to ask');
  });
}
