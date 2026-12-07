/// Well-known stores for the account's country (ZAD_PLAN item 52): the rows of
/// `zad_popular_stores`, filtered to the country and put in the server's rank.
/// Plain home pages only; the link that leaves the app still goes through
/// [commissionUrl] (an Amazon link earns, a SHEIN link is the database's own).
library;

import 'package:zad/shared/affiliate/domain/affiliate.dart';

/// One popular store.
typedef PopularStore = ({String key, String name, String url, int rank});

/// Reads one row; null when it is not a usable https store.
PopularStore? popularStoreFromJson(Object? raw, {String? country}) {
  if (raw is! Map) return null;
  if (country != null &&
      (raw['country']?.toString().toUpperCase() ?? '') != country) {
    return null;
  }
  if (raw['is_active'] == false) return null;
  final name = raw['name']?.toString().trim() ?? '';
  final url = raw['url']?.toString().trim() ?? '';
  final key = raw['store_key']?.toString().trim() ?? '';
  if (name.isEmpty || key.isEmpty || !url.startsWith('https://')) return null;
  return (
    key: key,
    name: name,
    url: url,
    rank: (raw['rank'] as num?)?.toInt() ?? 100,
  );
}

/// The stores of [country] (two letters, any case), best rank first, one per
/// key, and only those that can open: a SHEIN home page cannot, because its
/// earning links come from the database.
List<PopularStore> popularStoresFor(Object? rows, String? country) {
  final cc = (country ?? '').trim().toUpperCase();
  if (cc.length != 2 || rows is! List) return const <PopularStore>[];
  final seen = <String>{};
  final out = <PopularStore>[
    for (final r in rows)
      if (popularStoreFromJson(r, country: cc) case final s?)
        if (commissionUrl(s.url, cc) != null && seen.add(s.key)) s,
  ]..sort((a, b) => a.rank.compareTo(b.rank));
  return out;
}
