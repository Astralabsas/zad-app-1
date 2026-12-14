/// «Add a saving / place / appointment» from the chat: the screen opens first,
/// then asks for this flag in `initState` and opens its own add form.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The screen whose add form should open on arrival (`savings`, `places` or
/// `appointments`).
class PendingAddForm extends Notifier<String?> {
  @override
  String? build() => null;

  /// Asks [screen] for its add form.
  // ignore: use_setters_to_change_properties
  void ask(String screen) => state = screen;

  /// True once, when [screen] is the one asked for.
  bool take(String screen) {
    if (state != screen) return false;
    state = null;
    return true;
  }
}

/// The pending add-form request.
final NotifierProvider<PendingAddForm, String?> pendingAddFormProvider =
    NotifierProvider<PendingAddForm, String?>(PendingAddForm.new);
