/// The consent for «if I am asleep, also tell an awake family member» about an
/// urgent alert. Off until turned on; the server decides everything else.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/sync_failure.dart';

/// Whether this account is offered the switch, and where it stands.
typedef UrgentRelaySetting = ({bool eligible, bool on});

/// Reads and sets the consent.
abstract interface class UrgentRelayRemote {
  /// The current setting.
  Future<UrgentRelaySetting> load();

  /// Turns it on or off. A refusal throws `ServerRefusal`.
  Future<void> set({required bool on});
}

/// Over Supabase.
class SupabaseUrgentRelayRemote implements UrgentRelayRemote {
  /// Creates the remote.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<UrgentRelaySetting> load() async {
    final map =
        (await _client.rpc<Object?>('zad_urgent_relay_setting'))! as Map;
    return (eligible: map['eligible'] == true, on: map['on'] == true);
  }

  @override
  Future<void> set({required bool on}) async {
    final map =
        (await _client.rpc<Object?>(
              'zad_urgent_relay_set',
              params: <String, dynamic>{'p_on': on},
            ))!
            as Map;
    if (map['ok'] != true) {
      throw ServerRefusal('zad_urgent_relay_set', '${map['reason']}');
    }
  }
}

/// The remote.
final urgentRelayRemoteProvider = Provider<UrgentRelayRemote>(
  (ref) => SupabaseUrgentRelayRemote(ref.watch(supabaseClientProvider)),
);

/// The setting; refetched after a change.
final FutureProvider<UrgentRelaySetting> urgentRelayProvider =
    FutureProvider.autoDispose<UrgentRelaySetting>(
      (ref) => ref.watch(urgentRelayRemoteProvider).load(),
    );
