/// The private space's state. Clear entries live here only while the space is
/// open, and the provider is dropped with the screen.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/features/private_space/data/private_cipher.dart';
import 'package:zad/features/private_space/data/private_space_repository.dart';
import 'package:zad/features/private_space/domain/private_entry.dart';

/// Where the user stands.
enum PrivateStage {
  /// Reading.
  loading,

  /// The server could not be read.
  failed,

  /// Never activated.
  setup,

  /// Activated, but this phone has no key (or the PIN was forgotten).
  restore,

  /// Locked behind the PIN.
  locked,

  /// Open.
  open,
}

/// How a restore went.
enum RestoreResult {
  /// Done; the space is open.
  ok,

  /// Not a recovery key: a character is missing or mistyped.
  mistyped,

  /// A recovery key, but not this space's.
  wrongKey,

  /// The server or the keystore failed.
  failed,
}

/// What the screen draws.
class PrivateSpaceState {
  /// Creates it.
  const new(
    this.stage, {
    this.entries = const <PrivateEntry>[],
    this.supplyReminder = false,
  });

  /// Where the user stands.
  final PrivateStage stage;

  /// Newest day first; empty unless open.
  final List<PrivateEntry> entries;

  /// Whether the supplies reminder is on.
  final bool supplyReminder;

  /// The entries of one kind.
  List<PrivateEntry> of(PrivateKind kind) => <PrivateEntry>[
    for (final e in entries)
      if (e.kind == kind) e,
  ];
}

/// Opens, locks and changes the space.
class PrivateSpaceController extends Notifier<PrivateSpaceState> {
  Uint8List? _key;

  PrivateSpaceRepository get _repo => ref.read(privateSpaceRepositoryProvider);

  @override
  PrivateSpaceState build() {
    _key = null;
    unawaited(Future<void>.microtask(() => ref.mounted ? load() : null));
    return const PrivateSpaceState(PrivateStage.loading);
  }

  void _to(PrivateStage stage) {
    if (ref.mounted) state = PrivateSpaceState(stage);
  }

  /// Works out whether this is a first time, a new phone or a locked space.
  Future<void> load() async {
    _key = null;
    _to(PrivateStage.loading);
    try {
      final rows = await _repo.rows();
      if (rows.isEmpty) return _to(PrivateStage.setup);
      final key = await _repo.storedKey();
      final fits = key != null && await _repo.open(key, rows) != null;
      _to(fits ? PrivateStage.locked : PrivateStage.restore);
    } on Object {
      _to(PrivateStage.failed);
    }
  }

  Future<bool> _show(Uint8List key) async {
    final entries = await _repo.open(key, await _repo.rows());
    if (entries == null || !ref.mounted) return false;
    final reminder = await _repo.supplyReminder();
    if (!ref.mounted) return false;
    _key = key;
    state = PrivateSpaceState(
      PrivateStage.open,
      entries: _sorted(entries),
      supplyReminder: reminder,
    );
    return true;
  }

  static List<PrivateEntry> _sorted(List<PrivateEntry> entries) => entries
    ..sort(
      (a, b) => (b.day ?? DateTime.utc(0)).compareTo(a.day ?? DateTime.utc(0)),
    );

  /// A first activation with a [key] the user has just saved.
  Future<bool> activate(Uint8List key, String pin) async {
    try {
      await _repo.activate(key, pin);
      return await _show(key);
    } on Object {
      return false;
    }
  }

  /// A new phone, or a forgotten PIN.
  Future<RestoreResult> restore(String recovery, String pin) async {
    final key = keyFromRecovery(recovery);
    if (key == null) return RestoreResult.mistyped;
    try {
      if (await _repo.open(key, await _repo.rows()) == null) {
        return RestoreResult.wrongKey;
      }
      await _repo.adopt(key, pin);
      return await _show(key) ? RestoreResult.ok : RestoreResult.failed;
    } on Object {
      return RestoreResult.failed;
    }
  }

  /// False for a wrong PIN, during the wait after misses, or offline.
  Future<bool> unlock(String pin) async {
    try {
      if (!await _repo.checkPin(pin)) return false;
      final key = await _repo.storedKey();
      return key != null && await _show(key);
    } on Object {
      return false;
    }
  }

  /// How long before the next PIN guess.
  Future<Duration> pinWait() => _repo.pinWait();

  /// Closes the space and drops what was decrypted.
  void lock() {
    if (state.stage != PrivateStage.open) return;
    _key = null;
    state = const PrivateSpaceState(PrivateStage.locked);
  }

  /// «Forgot the PIN»: the recovery key sets a new one.
  void forgotPin() => _to(PrivateStage.restore);

  /// The recovery key, while open.
  String? get recoveryKey {
    final key = _key;
    return key == null ? null : recoveryKeyOf(key);
  }

  /// A new entry's id.
  String newId() => _repo.newId();

  void _replace(String id, PrivateEntry? entry) {
    state = PrivateSpaceState(
      PrivateStage.open,
      entries: _sorted(<PrivateEntry>[
        for (final e in state.entries)
          if (e.id != id) e,
        ?entry,
      ]),
      supplyReminder: state.supplyReminder,
    );
  }

  /// Adds or changes an entry. Nothing is queued: offline, it says no.
  Future<bool> save(PrivateEntry entry) async {
    final key = _key;
    if (key == null) return false;
    try {
      await _repo.save(key, entry);
    } on Object {
      return false;
    }
    if (ref.mounted && _key != null) _replace(entry.id, entry);
    return true;
  }

  /// Removes an entry.
  Future<bool> remove(String id) async {
    if (_key == null) return false;
    try {
      await _repo.delete(id);
    } on Object {
      return false;
    }
    if (ref.mounted && _key != null) _replace(id, null);
    return true;
  }

  /// Deletes the whole space, here and on the server.
  Future<bool> wipe() async {
    try {
      await _repo.wipe();
    } on Object {
      return false;
    }
    _key = null;
    _to(PrivateStage.setup);
    return true;
  }

  /// Turns the supplies reminder on or off.
  Future<void> setSupplyReminder({required bool on}) async {
    await _repo.setSupplyReminder(on: on);
    if (!ref.mounted || state.stage != PrivateStage.open) return;
    state = PrivateSpaceState(
      PrivateStage.open,
      entries: state.entries,
      supplyReminder: on,
    );
  }
}

/// The space. Dropped, with everything decrypted, when the screen closes.
// The family of autoDispose providers has no public name to annotate with.
// ignore: specify_nonobvious_property_types
final privateSpaceControllerProvider =
    NotifierProvider.autoDispose<PrivateSpaceController, PrivateSpaceState>(
      PrivateSpaceController.new,
    );
