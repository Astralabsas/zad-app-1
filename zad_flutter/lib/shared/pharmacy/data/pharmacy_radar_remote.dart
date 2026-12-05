/// Pharmacy radar (item 51): the server finds the pharmacies, their hours and
/// the dated signals; this only asks and reads the answer.
///
/// Sent: the coarse point, the local day and time, and the medicine name when
/// the customer typed one. Nothing is kept on the phone: Google's content may
/// not be stored.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';

/// One dated sighting: `sold`, `found`, `open` or `visited`, in the week that
/// starts on [week]. Never a statement that something is in stock.
class RadarSignal {
  /// Creates a signal.
  const new({required this.kind, required this.week, this.pharmacy});

  /// Reads one, or null when it has no date: undated is not shown at all.
  static RadarSignal? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final kind = raw['kind'];
    final week = DateTime.tryParse(raw['week']?.toString() ?? '');
    if (kind is! String || week == null) return null;
    return RadarSignal(
      kind: kind,
      week: week,
      pharmacy: raw['pharmacy'] as String?,
    );
  }

  /// `sold`, `found`, `open` or `visited`.
  final String kind;

  /// The Monday of the week it was seen.
  final DateTime week;

  /// The pharmacy, for the city-wide sightings of a medicine.
  final String? pharmacy;
}

List<RadarSignal> _signals(Object? raw) => <RadarSignal>[
  if (raw is List)
    for (final s in raw) ?RadarSignal.fromJson(s),
];

/// One pharmacy as the server answered it.
class RadarPharmacy {
  /// Creates a pharmacy.
  const new({
    required this.name,
    required this.at,
    required this.metres,
    this.phone,
    this.open,
    this.open24 = false,
    this.today = '',
    this.hoursSource,
    this.placeId,
    this.nameFromGoogle = false,
    this.usesGoogle = false,
    this.signals = const <RadarSignal>[],
  });

  /// Reads one, or null when it has no name or point.
  static RadarPharmacy? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'];
    final lat = raw['lat'];
    final lon = raw['lon'];
    if (name is! String || lat is! num || lon is! num) return null;
    final source = raw['hours_source'] as String?;
    return RadarPharmacy(
      name: name,
      at: GeoPoint(lat.toDouble(), lon.toDouble()),
      metres: (raw['distance_meters'] as num?)?.round() ?? 0,
      phone: raw['phone'] as String?,
      // No source, no claim.
      open: source == null ? null : raw['open'] as bool?,
      open24: raw['open24'] == true,
      today: raw['today'] as String? ?? '',
      hoursSource: source,
      placeId: raw['place_id'] as String?,
      nameFromGoogle: raw['name_from_google'] == true,
      usesGoogle:
          source == 'google' ||
          raw['phone_source'] == 'google' ||
          raw['name_from_google'] == true,
      signals: _signals(raw['signals']),
    );
  }

  /// Its name.
  final String name;

  /// Where it is.
  final GeoPoint at;

  /// How far, in metres.
  final int metres;

  /// Its phone, when a source says.
  final String? phone;

  /// Open now by [hoursSource]; null when nobody says.
  final bool? open;

  /// Open round the clock.
  final bool open24;

  /// Today's hours, "09:00-23:00".
  final String today;

  /// `official`, `osm` or `google`.
  final String? hoursSource;

  /// Google's id for it.
  final String? placeId;

  /// Whether the name itself came from Google.
  final bool nameFromGoogle;

  /// Whether anything shown came from Google (attribution).
  final bool usesGoogle;

  /// Dated sightings.
  final List<RadarSignal> signals;
}

/// One answer.
class RadarResult {
  /// Creates a result.
  const new({
    this.pharmacies = const <RadarPharmacy>[],
    this.sightings = const <RadarSignal>[],
    this.web = const <({String title, String url})>[],
  });

  /// Reads the server's answer; throws when it is not one.
  factory fromJson(Object? raw) {
    if (raw is! Map || raw['ok'] != true) {
      throw StateError('pharmacy_radar answered $raw');
    }
    return RadarResult(
      pharmacies: <RadarPharmacy>[
        if (raw['pharmacies'] is List)
          for (final p in raw['pharmacies'] as List) ?RadarPharmacy.fromJson(p),
      ],
      sightings: _signals(raw['sightings']),
      web: <({String title, String url})>[
        if (raw['web'] is List)
          for (final w in raw['web'] as List)
            if (w is Map && w['title'] is String && w['url'] is String)
              (title: w['title'] as String, url: w['url'] as String),
      ],
    );
  }

  /// Open ones first, then unknown, then closed (the server's order).
  final List<RadarPharmacy> pharmacies;

  /// Where this medicine was seen in the city.
  final List<RadarSignal> sightings;

  /// Web pages mentioning it: not a confirmation.
  final List<({String title, String url})> web;
}

/// Whether sharing is allowed (never for a child account) and switched on.
typedef RadarSharing = ({bool allowed, bool sharing});

/// The server side of the radar.
class PharmacyRadarRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  /// Pharmacies around [at] (already coarse), as of [now] where the phone is.
  Future<RadarResult> search({
    required GeoPoint at,
    required DateTime now,
    String medicine = '',
    bool web = false,
  }) async {
    final data = (await invokeEdge(
      _client,
      'zad-core-intelligence',
      body: <String, dynamic>{
        'action': 'pharmacy_radar',
        'payload': <String, dynamic>{
          'lat': at.lat,
          'lon': at.lon,
          // Monday is 0.
          'day': now.weekday - 1,
          'minute': now.hour * 60 + now.minute,
          'medicine': medicine,
          'search': web,
        },
      },
    )).data;
    return RadarResult.fromJson(data);
  }

  /// «لقيتها مفتوحة» (`open`) or «لقيت الدوا» (`found`). Returns `ok`, or the
  /// server's reason.
  Future<String> signal({
    required String kind,
    required RadarPharmacy pharmacy,
    String? medicine,
  }) async {
    final data = (await invokeEdge(
      _client,
      'zad-core-intelligence',
      body: <String, dynamic>{
        'action': 'pharmacy_signal',
        'payload': <String, dynamic>{
          'kind': kind,
          'pharmacy': pharmacy.name,
          'lat': pharmacy.at.lat,
          'lon': pharmacy.at.lon,
          'medicine': ?medicine,
          'place_id': ?pharmacy.placeId,
          'name_from_google': pharmacy.nameFromGoogle,
        },
      },
    )).data;
    if (data is Map && data['ok'] == true) return 'ok';
    return data is Map ? '${data['reason']}' : 'unavailable';
  }

  /// The consent, from the server. Off until the customer turns it on.
  Future<RadarSharing> sharing() async {
    final v = await _client.rpc<dynamic>('zad_pharmacy_sharing');
    if (v is! Map) throw StateError('zad_pharmacy_sharing answered $v');
    return (allowed: v['allowed'] == true, sharing: v['sharing'] == true);
  }

  /// Stores the choice and returns what the server kept.
  Future<bool> setSharing({required bool on}) async {
    final v = await _client.rpc<dynamic>(
      'zad_set_pharmacy_sharing',
      params: <String, dynamic>{'p_on': on},
    );
    if (v is! bool) throw StateError('zad_set_pharmacy_sharing answered $v');
    return v;
  }
}

/// The remote in use; tests override it with a fake.
final pharmacyRadarRemoteProvider = Provider<PharmacyRadarRemote>(
  (ref) => PharmacyRadarRemote(ref.watch(supabaseClientProvider)),
);
