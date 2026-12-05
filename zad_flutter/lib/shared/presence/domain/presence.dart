/// «Who is home»: what `zad_presence_view` returns, the home Wi-Fi hash, and
/// the one rule that turns what the phone sees into a state. Adults only, and
/// only while they share it; the server enforces both.
library;

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Where an adult is, as far as Zad knows.
enum Whereabouts {
  /// At home.
  home,

  /// Out.
  away,

  /// Not known: not shared, stale, or nothing says.
  unknown,
}

Whereabouts _where(Object? raw) => switch (raw) {
  'home' => Whereabouts.home,
  'away' => Whereabouts.away,
  _ => Whereabouts.unknown,
};

/// One sharing adult of the home.
typedef HomeMember = ({String? name, Whereabouts state, bool sleeping});

/// This account's view.
typedef PresenceView = ({
  bool eligible,
  bool share,
  Whereabouts state,
  String? source,
  DateTime? updatedAt,
  bool isHead,
  ({String salt, String hash})? wifi,
  List<HomeMember> members,
});

/// Reads `zad_presence_view`'s answer.
PresenceView presenceFromJson(Object? json) {
  final map = Map<String, dynamic>.from(json! as Map);
  final wifi = map['wifi'];
  return (
    eligible: map['eligible'] == true,
    share: map['share'] == true,
    state: _where(map['state']),
    source: map['source'] as String?,
    updatedAt: DateTime.tryParse('${map['updated_at']}')?.toUtc(),
    isHead: map['is_head'] == true,
    wifi: wifi is Map
        ? (salt: '${wifi['salt']}', hash: '${wifi['hash']}')
        : null,
    members: <HomeMember>[
      for (final m in (map['members'] as List<Object?>?) ?? const <Object?>[])
        if (m is Map)
          (
            name: m['name'] as String?,
            state: _where(m['state']),
            sleeping: m['sleeping'] == true,
          ),
    ],
  );
}

/// The salted hash of an access point; the BSSID itself never leaves.
String wifiHash(String salt, String bssid) =>
    sha256.convert(utf8.encode('$salt|${bssid.toLowerCase()}')).toString();

/// A new salt for one family.
String newWifiSalt([Random? random]) {
  final r = random ?? Random.secure();
  return <String>[
    for (var i = 0; i < 16; i++)
      r.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// How long the customer's own tap wins over what the phone sees.
const Duration kManualHolds = Duration(hours: 1);

/// What to tell the server now, or null to leave things as they are.
///
/// [onHomeWifi] is a match with the family's access point; [metresFromHome]
/// is from a foreground fix against the phone's learned home, null when there
/// is no home, no permission or no fix.
({Whereabouts state, String source})? decidePresence({
  required PresenceView view,
  required bool hasWifi,
  required bool onHomeWifi,
  required double? metresFromHome,
  required double homeRadius,
  required DateTime now,
}) {
  final at = view.updatedAt;
  if (view.source == 'manual' &&
      at != null &&
      now.difference(at) < kManualHolds) {
    return null;
  }
  if (onHomeWifi) return (state: Whereabouts.home, source: 'wifi');
  final metres = metresFromHome;
  if (metres != null && metres <= homeRadius) {
    return (state: Whereabouts.home, source: 'gps');
  }
  // Not at home as far as can be seen. Only an automatic «home» is taken
  // back, and to «unknown», never to «out».
  if (view.state != Whereabouts.home || view.source == 'manual') return null;
  if (metres != null) return (state: Whereabouts.unknown, source: 'gps');
  if (!hasWifi && view.source == 'wifi') {
    return (state: Whereabouts.unknown, source: 'wifi');
  }
  return null;
}
