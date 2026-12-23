/// Sentences the phone says in its own voice a few seconds after an alarm
/// starts ringing, with the app closed (android: ZadSpeakReceiver.kt). The
/// native side holds no text and no rules: whether there is anything to say,
/// and what, is decided before it gets here. It never touches the ring.
///
/// Another alert type is another group beside [kDoseSpeechGroup], carrying
/// the ids of its own notifications.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The medicine doses' group.
const String kDoseSpeechGroup = 'dose';

/// One sentence, every day at [hour]:[minute] in [zone].
@immutable
class SpokenAlert {
  /// Creates one.
  const new({
    required this.id,
    required this.watch,
    required this.hour,
    required this.minute,
    required this.zone,
    required this.text,
    required this.language,
    this.clip,
  });

  /// Stable within its group.
  final int id;

  /// The notifications it speaks for: said only while one of them shows.
  final List<int> watch;

  /// 0-23.
  final int hour;

  /// 0-59.
  final int minute;

  /// The IANA zone [hour] is in.
  final String zone;

  /// What is said.
  final String text;

  /// The app's locale name (`ar`, `ar_SA`, `en`, `tr`).
  final String language;

  /// A recorded clip saying [text] (`res/raw`), played instead of the phone's
  /// voice when the app ships it. Null when no recording can say it.
  final String? clip;

  /// As the channel takes it.
  Map<String, Object> toMap() => <String, Object>{
    'id': id,
    'watch': watch,
    'hour': hour,
    'minute': minute,
    'zone': zone,
    'text': text,
    'language': language,
    'clip': ?clip,
  };
}

/// The way to the phone. Android only; never throws.
class SpokenAlerts {
  /// Creates it.
  const new();

  static const MethodChannel _channel = MethodChannel('zad/speak');

  /// Replaces everything [group] had; an empty list silences it.
  Future<void> replace(String group, List<SpokenAlert> alerts) =>
      _call('replace', <String, Object>{
        'group': group,
        'alerts': <Map<String, Object>>[for (final a in alerts) a.toMap()],
      });

  /// Forgets every sentence: the account is leaving the phone.
  Future<void> clear() => _call('clear');

  Future<void> _call(String method, [Object? arguments]) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<bool>(method, arguments);
    } on Object catch (e) {
      // The type only: the arguments may name a medicine.
      debugPrint('spoken alerts $method failed: ${e.runtimeType}');
    }
  }
}

/// The spoken alerts.
final spokenAlertsProvider = Provider<SpokenAlerts>(
  (ref) => const SpokenAlerts(),
);
