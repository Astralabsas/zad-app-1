/// The smart-home screen's state: connect, list, command, confirm.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:zad/features/smart_home/data/ha_client.dart';
import 'package:zad/features/smart_home/domain/ha_address.dart';
import 'package:zad/features/smart_home/domain/ha_device.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';

/// Where the screen is.
enum HaPhase {
  /// Reading the keystore.
  checking,

  /// No connection saved: the form.
  notConnected,

  /// Testing a new connection, or reading the devices.
  connecting,

  /// Connected; [HaState.devices] may be empty.
  ready,

  /// The saved token was refused.
  wrongToken,

  /// Home Assistant did not answer (not at home).
  unreachable,
}

/// Why the connect form was not accepted.
enum HaFormError {
  /// The address is not allowed.
  address,

  /// 401.
  token,

  /// No answer.
  unreachable,
}

/// What the screen shows.
class HaState {
  /// Creates a state.
  const new(
    this.phase, {
    this.devices = const <HaDevice>[],
    this.formError,
    this.busy = const <String>{},
    this.notConfirmed,
  });

  /// The step.
  final HaPhase phase;

  /// The listed devices, as last read from Home Assistant.
  final List<HaDevice> devices;

  /// Set with [HaPhase.notConnected] after a refused attempt.
  final HaFormError? formError;

  /// Entities with a command in flight.
  final Set<String> busy;

  /// The name of a device whose last command the device did not confirm.
  final String? notConfirmed;
}

/// The HTTP client; tests replace it with a fake.
final haHttpClientProvider = Provider<http.Client>((ref) {
  final c = http.Client();
  ref.onDispose(c.close);
  return c;
});

/// The keystore the connection is kept in.
final haCredentialStoreProvider = Provider<HaCredentialStore>(
  (ref) => const HaCredentialStore(SecureDeviceKeyVault()),
);

/// How long to wait between re-reads while a device is still moving.
final haConfirmDelayProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 1),
);

/// What a command has to leave behind to count as done.
typedef _Expect = bool Function(HaDevice d);

/// The controller.
class SmartHomeController extends Notifier<HaState> {
  HaClient? _client;

  @override
  HaState build() {
    unawaited(Future<void>.microtask(_restore));
    return const HaState(HaPhase.checking);
  }

  HaClient _clientFor(Uri base, String token) =>
      _client = HaClient(ref.read(haHttpClientProvider), base, token);

  Future<void> _restore() async {
    final saved = await ref.read(haCredentialStoreProvider).read();
    if (!ref.mounted) return;
    if (saved == null) {
      state = const HaState(HaPhase.notConnected);
      return;
    }
    _clientFor(saved.base, saved.token);
    await refresh();
  }

  /// Tests [address] and [token] with `GET /api/`; saves them only if it
  /// answers.
  Future<void> connect(String address, String token) async {
    final base = parseHaAddress(address);
    final t = token.trim();
    if (base == null || t.isEmpty) {
      state = HaState(
        HaPhase.notConnected,
        formError: base == null ? HaFormError.address : HaFormError.token,
      );
      return;
    }
    state = const HaState(HaPhase.connecting);
    final client = _clientFor(base, t);
    try {
      await client.ping();
    } on HaUnauthorized {
      if (ref.mounted) {
        state = const HaState(
          HaPhase.notConnected,
          formError: HaFormError.token,
        );
      }
      return;
    } on HaUnreachable {
      if (ref.mounted) {
        state = const HaState(
          HaPhase.notConnected,
          formError: HaFormError.unreachable,
        );
      }
      return;
    }
    await ref.read(haCredentialStoreProvider).save(base, t);
    if (ref.mounted) await refresh();
  }

  /// Reads the devices again.
  Future<void> refresh() async {
    final client = _client;
    if (client == null) return;
    state = HaState(HaPhase.connecting, devices: state.devices);
    try {
      final devices = await client.devices();
      if (ref.mounted) state = HaState(HaPhase.ready, devices: devices);
    } on HaUnauthorized {
      if (ref.mounted) state = const HaState(HaPhase.wrongToken);
    } on HaUnreachable {
      if (ref.mounted) state = const HaState(HaPhase.unreachable);
    }
  }

  /// Forgets the connection on this phone.
  Future<void> disconnect() async {
    _client = null;
    await ref.read(haCredentialStoreProvider).clear();
    if (ref.mounted) state = const HaState(HaPhase.notConnected);
  }

  /// Turns a light, switch, fan or thermostat on or off.
  Future<void> setOn(HaDevice d, {required bool on}) => _command(
    d,
    d.kind.domain,
    on ? 'turn_on' : 'turn_off',
    const <String, Object?>{},
    (n) => n.isOn == on,
  );

  /// Sets a thermostat's target.
  Future<void> setTarget(HaDevice d, double temp) => _command(
    d,
    'climate',
    'set_temperature',
    <String, Object?>{'temperature': temp},
    (n) => n.targetTemp == temp,
  );

  /// `lock`/`unlock`/`open_cover`/`close_cover`. The caller has already asked
  /// the person; nothing here asks again.
  Future<void> act(HaDevice d, String service, String settledState) => _command(
    d,
    d.kind.domain,
    service,
    const <String, Object?>{},
    (n) => n.state == settledState,
  );

  /// Sends the command, then reads the real state. Only a state that matches
  /// what was asked counts; anything else is reported as not confirmed.
  Future<void> _command(
    HaDevice d,
    String domain,
    String service,
    Map<String, Object?> data,
    _Expect expect,
  ) async {
    final client = _client;
    if (client == null || state.busy.contains(d.id)) return;
    state = HaState(
      HaPhase.ready,
      devices: state.devices,
      busy: <String>{...state.busy, d.id},
    );
    var confirmed = false;
    try {
      await client.call(domain, service, <String, Object?>{
        'entity_id': d.id,
        ...data,
      });
      final delay = ref.read(haConfirmDelayProvider);
      // A lock or a blind takes a moment to settle (locking, opening).
      for (var i = 0; i < 4 && !confirmed; i++) {
        if (i > 0) await Future<void>.delayed(delay);
        final fresh = await client.devices();
        if (!ref.mounted) return;
        state = HaState(HaPhase.ready, devices: fresh, busy: state.busy);
        confirmed = fresh.any((n) => n.id == d.id && expect(n));
      }
    } on HaUnauthorized {
      if (ref.mounted) state = const HaState(HaPhase.wrongToken);
      return;
    } on HaUnreachable {
      // Falls through: the command is reported as not confirmed.
    }
    if (!ref.mounted) return;
    state = HaState(
      HaPhase.ready,
      devices: state.devices,
      // Another device's command may still be running.
      busy: <String>{...state.busy}..remove(d.id),
      notConfirmed: confirmed ? null : d.name,
    );
  }
}

/// The smart-home state.
final smartHomeControllerProvider =
    NotifierProvider<SmartHomeController, HaState>(SmartHomeController.new);
