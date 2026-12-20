/// A Home Assistant entity the app shows.
library;

/// The six domains the app lists, in the order they are shown. Everything
/// else Home Assistant holds (sensors, cameras, scripts…) is left out.
enum HaKind {
  /// `light`.
  light,

  /// `switch`.
  switch_,

  /// `fan`.
  fan,

  /// `climate`.
  climate,

  /// `cover`.
  cover,

  /// `lock`.
  lock;

  /// The Home Assistant domain.
  String get domain => this == switch_ ? 'switch' : name;

  /// Whether a tap needs an explicit yes first: something that can let
  /// someone in or move a door.
  bool get needsConfirm => this == lock || this == cover;

  /// The kind for an entity id's domain, or null for a domain not shown.
  static HaKind? fromDomain(String domain) {
    for (final k in values) {
      if (k.domain == domain) return k;
    }
    return null;
  }
}

/// One entity at the moment it was read.
class HaDevice {
  /// Creates a device.
  const new({
    required this.id,
    required this.kind,
    required this.name,
    required this.state,
    this.targetTemp,
    this.currentTemp,
    this.tempStep = 0.5,
  });

  /// `light.kitchen`.
  final String id;

  /// Its domain.
  final HaKind kind;

  /// The friendly name, or the id when it has none.
  final String name;

  /// Home Assistant's state string (`on`, `locked`, `unavailable`…).
  final String state;

  /// A thermostat's target, when it has one.
  final double? targetTemp;

  /// A thermostat's current reading.
  final double? currentTemp;

  /// How far one tap moves the target.
  final double tempStep;

  /// Whether the device cannot be commanded now.
  bool get unavailable => state == 'unavailable' || state == 'unknown';

  /// On for a light, switch or fan; running for a thermostat (anything but
  /// `off`).
  bool get isOn =>
      kind == HaKind.climate ? !unavailable && state != 'off' : state == 'on';

  /// Reads one entry of `GET /api/states`, or null when it is not one of the
  /// six domains or is malformed.
  static HaDevice? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['entity_id'];
    final state = json['state'];
    if (id is! String || state is! String) return null;
    final kind = HaKind.fromDomain(id.split('.').first);
    if (kind == null) return null;
    final raw = json['attributes'];
    final attrs = raw is Map ? raw : const <String, Object?>{};
    final name = attrs['friendly_name'];
    return HaDevice(
      id: id,
      kind: kind,
      name: name is String && name.trim().isNotEmpty ? name : id,
      state: state,
      targetTemp: (attrs['temperature'] as num?)?.toDouble(),
      currentTemp: (attrs['current_temperature'] as num?)?.toDouble(),
      tempStep: (attrs['target_temp_step'] as num?)?.toDouble() ?? 0.5,
    );
  }
}
