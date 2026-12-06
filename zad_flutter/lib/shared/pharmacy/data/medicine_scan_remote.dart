/// Photo of a medicine box or a prescription, and the prices around it.
///
/// The server reads only what is printed (never guesses), keeps no image, and
/// answers prices only from the customer's own purchases, consenting
/// neighbours above the floor, or a search result with its source and date.
/// Nothing here decides a price: this asks and reads the answer.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';

/// Consent and sharing, from the server. A child is never `allowed`.
typedef MedicineScanState = ({bool allowed, bool consented, bool crowdShare});

/// A box as printed. `indication` is null unless the box or leaflet says it.
typedef IdentifiedMedicine = ({
  String name,
  String? strength,
  String? form,
  String? activeIngredient,
  String? indication,
});

/// One prescription line as written; `drug` is null when it was illegible.
typedef PrescriptionLine = ({
  String? drug,
  String? strength,
  String? quantity,
  bool legible,
});

/// The customer's own last purchase of it.
typedef OwnPrice = ({double price, DateTime date});

/// Neighbours' price, only ever sent above the floor.
typedef CrowdPrice = ({
  double median,
  double low,
  double high,
  int count,
  DateTime lastDate,
  String currency,
});

/// A price found in a search result.
typedef WebPrice = ({
  String store,
  double price,
  String currency,
  String sourceUrl,
  bool official,
  DateTime fetchedAt,
});

/// Everything known about the price of one medicine; empty = no price.
class MedicinePrices {
  /// Creates it.
  const new({this.own, this.crowd, this.web = const <WebPrice>[]});

  /// Own last purchase.
  final OwnPrice? own;

  /// Neighbours.
  final CrowdPrice? crowd;

  /// Search results.
  final List<WebPrice> web;

  /// Whether there is nothing to show: the page says «مفيش سعر متاح».
  bool get isEmpty => own == null && crowd == null && web.isEmpty;

  /// The one price a total may use for a line: official, then the neighbours'
  /// median, then the customer's own, then the lowest store. Null = none.
  double? get reference {
    for (final w in web) {
      if (w.official) return w.price;
    }
    if (crowd != null) return crowd!.median;
    if (own != null) return own!.price;
    if (web.isEmpty) return null;
    return web.map((w) => w.price).reduce((a, b) => a < b ? a : b);
  }
}

final RegExp _arabicDigit = RegExp('[٠-٩]'); // l10n: data
const String _arabicDigits = '٠١٢٣٤٥٦٧٨٩'; // l10n: data
final RegExp _quantity = RegExp(
  r'^\s*(\d{1,3})(?:\s|$|[^\d.,٫٬])', // l10n: data
);

/// The total of a prescription, or null unless every line is legible, has a
/// whole-number quantity and has a price. Never a partial sum.
double? prescriptionTotal(
  List<PrescriptionLine> lines,
  List<MedicinePrices?> prices,
) {
  if (lines.isEmpty || lines.length != prices.length) return null;
  var total = 0.0;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final price = prices[i]?.reference;
    final qty = _quantity.firstMatch(
      (line.quantity ?? '1').replaceAllMapped(
        _arabicDigit,
        (m) => '${_arabicDigits.indexOf(m[0]!)}',
      ),
    );
    if (!line.legible || price == null || qty == null) return null;
    total += price * int.parse(qty[1]!);
  }
  return total;
}

DateTime? _date(Object? v) => DateTime.tryParse('$v');

/// The server side.
class MedicineScanRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  Future<Map<String, dynamic>> _edge(
    String action,
    Map<String, dynamic> payload,
  ) async {
    final data = (await invokeEdge(
      _client,
      'zad-core-intelligence',
      body: <String, dynamic>{'action': action, 'payload': payload},
    )).data;
    if (data is! Map) throw StateError('$action answered $data');
    return Map<String, dynamic>.from(data);
  }

  /// Consent and sharing; off until the customer turns them on.
  Future<MedicineScanState> state() async {
    final v = await _client.rpc<dynamic>('zad_medicine_scan_state');
    if (v is! Map) throw StateError('zad_medicine_scan_state answered $v');
    return (
      allowed: v['allowed'] == true,
      consented: v['consented'] == true,
      crowdShare: v['crowd_share'] == true,
    );
  }

  /// Stores the consent and returns what the server kept.
  Future<bool> setConsent({required bool on}) async {
    final v = await _client.rpc<dynamic>(
      'zad_set_medicine_scan_consent',
      params: <String, dynamic>{'p_on': on},
    );
    return v == true;
  }

  /// Stores «شارك سعر الدوا» and returns what the server kept.
  Future<bool> setCrowdShare({required bool on}) async {
    final v = await _client.rpc<dynamic>(
      'zad_set_medicine_crowd_share',
      params: <String, dynamic>{'p_on': on},
    );
    return v == true;
  }

  /// Reads a box; null when nothing readable.
  Future<IdentifiedMedicine?> identify(Uint8List image) async {
    final m = (await _edge('identify_medicine_image', <String, dynamic>{
      'image_base64': base64Encode(image),
      'mime_type': 'image/jpeg',
    }))['medicine'];
    if (m is! Map || '${m['name'] ?? ''}'.trim().isEmpty) return null;
    String? s(String k) => m[k] is String ? m[k] as String : null;
    return (
      name: '${m['name']}'.trim(),
      strength: s('strength'),
      form: s('form'),
      activeIngredient: s('active_ingredient'),
      indication: s('indication'),
    );
  }

  /// Reads a prescription; null when no line could be read.
  Future<List<PrescriptionLine>?> prescription(Uint8List image) async {
    final raw = (await _edge('analyze_prescription_image', <String, dynamic>{
      'image_base64': base64Encode(image),
      'mime_type': 'image/jpeg',
    }))['lines'];
    if (raw is! List) return null;
    return <PrescriptionLine>[
      for (final l in raw)
        if (l is Map)
          (
            drug: l['drug'] as String?,
            strength: l['strength'] as String?,
            quantity: l['quantity'] as String?,
            legible: l['legible'] == true && l['drug'] is String,
          ),
    ];
  }

  /// Own last purchase and the neighbours' price (null below the floor).
  Future<({OwnPrice? own, CrowdPrice? crowd})> ownAndCrowd(String name) async {
    final v = await _client.rpc<dynamic>(
      'zad_medicine_price_info',
      params: <String, dynamic>{'p_name': name},
    );
    if (v is! Map) return (own: null, crowd: null);
    final o = v['own_last'];
    final c = v['crowd'];
    final ownDate = o is Map ? _date(o['date']) : null;
    final crowdDate = c is Map ? _date(c['last_date']) : null;
    return (
      own: o is Map && ownDate != null && o['price'] is num
          ? (price: (o['price'] as num).toDouble(), date: ownDate)
          : null,
      crowd: c is Map && crowdDate != null && c['median'] is num
          ? (
              median: (c['median'] as num).toDouble(),
              low: (c['low'] as num).toDouble(),
              high: (c['high'] as num).toDouble(),
              count: (c['count'] as num).toInt(),
              lastDate: crowdDate,
              currency: '${c['currency'] ?? ''}',
            )
          : null,
    );
  }

  /// Prices found in a search, each with its source and date.
  Future<List<WebPrice>> search({
    required String name,
    String? strength,
    String? form,
  }) async {
    final r = await _edge('medicine_price_lookup', <String, dynamic>{
      'name': name,
      'strength': ?strength,
      'form': ?form,
    });
    if (r['ok'] != true || r['results'] is! List) return const <WebPrice>[];
    return <WebPrice>[
      for (final w in r['results'] as List)
        if (w is Map && w['price'] is num && _date(w['fetched_at']) != null)
          (
            store: '${w['store']}',
            price: (w['price'] as num).toDouble(),
            currency: '${w['currency']}',
            sourceUrl: '${w['source_url']}',
            official: w['label'] == 'official',
            fetchedAt: _date(w['fetched_at'])!,
          ),
    ];
  }

  /// Everything about one medicine's price; each source fails on its own.
  Future<MedicinePrices> prices({
    required String name,
    String? strength,
    String? form,
  }) async {
    final results = await Future.wait<Object?>(<Future<Object?>>[
      ownAndCrowd(name).then<Object?>((v) => v).catchError((Object _) => null),
      search(
        name: name,
        strength: strength,
        form: form,
      ).then<Object?>((v) => v).catchError((Object _) => null),
    ]);
    final oc = results[0] as ({OwnPrice? own, CrowdPrice? crowd})?;
    return MedicinePrices(
      own: oc?.own,
      crowd: oc?.crowd,
      web: (results[1] as List<WebPrice>?) ?? const <WebPrice>[],
    );
  }

  /// «احفظ»: the extracted text only. Returns whether it was stored.
  Future<bool> savePrescription(List<PrescriptionLine> lines) async {
    final v = await _client.rpc<dynamic>(
      'zad_save_prescription',
      params: <String, dynamic>{
        'p_lines': <Map<String, String?>>[
          for (final l in lines)
            if (l.legible)
              <String, String?>{
                'drug': l.drug,
                'strength': l.strength,
                'quantity': l.quantity,
              },
        ],
      },
    );
    return v != null;
  }
}

/// The remote in use; tests override it with a fake.
final medicineScanRemoteProvider = Provider<MedicineScanRemote>(
  (ref) => MedicineScanRemote(ref.watch(supabaseClientProvider)),
);
