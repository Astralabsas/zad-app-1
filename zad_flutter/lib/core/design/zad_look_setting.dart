/// The look the customer picked, kept in the `device` box like the other
/// on-phone preferences; [kDefaultZadLook] until one is picked.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_look.dart';

const String _lookKey = 'zad_look';

/// Holds the chosen [ZadLook].
class ZadLookController extends Notifier<ZadLook> {
  @override
  ZadLook build() {
    try {
      return zadLookFromName(
        ref.read(localStoreProvider).device.get(_lookKey),
      );
    } on Object {
      return kDefaultZadLook;
    }
  }

  /// Picks a look; the screen follows at once, the write after.
  void set(ZadLook look) {
    if (state == look) return;
    state = look;
    try {
      unawaited(ref.read(localStoreProvider).device.put(_lookKey, look.name));
    } on Object {
      // No store (a test): the choice lives this run only.
    }
  }
}

/// The chosen look.
final zadLookProvider = NotifierProvider<ZadLookController, ZadLook>(
  ZadLookController.new,
);
