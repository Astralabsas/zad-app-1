/// The rest of item 48, as plain rules over what is already on the phone:
/// what in the pantry makes a fast thirsty, when to drink, and a sleep plan
/// around suhoor. General scheduling and food guidance, never a prohibition.
library;

// l10n: data-begin
/// Words matched against pantry names: salty, pickled, caffeinated and
/// heavy-sweet food.
const List<String> kThirstyWords = <String>[
  'مملح', 'مملحه', 'فسيخ', 'رنجه', 'سردين', 'انشوجه', 'بسطرمه', 'لانشون',
  'سجق', 'مش', 'جبنه رومي', 'جبنه قديمه', 'شيبسي', 'مقرمشات', //
  'مخلل', 'مخللات', 'طرشي', 'زيتون', //
  'قهوه', 'بن', 'نسكافيه', 'شاي', 'كولا', 'بيبسي', 'مشروب طاقه', //
  'كنافه', 'قطايف', 'بسبوسه', 'بقلاوه', 'شوكولاته', 'حلاوه طحينيه', //
  'salted', 'pickle', 'pickles', 'olives', 'chips', 'crisps', 'sausage',
  'coffee', 'tea', 'cola', 'energy drink', 'chocolate', 'baklava', //
  'tursu', 'zeytin', 'kahve', 'cay', 'cikolata', 'sucuk', 'cips', 'baklava',
];

/// Water-rich and filling food.
const List<String> kSuhoorWords = <String>[
  'خيار', 'بطيخ', 'شمام', 'كنتالوب', 'خس', 'طماطم', 'برتقال', 'زبادي',
  'لبن', 'روب', 'فول', 'شوفان', 'بيض', 'عدس', 'تمر', 'موز', //
  'cucumber', 'watermelon', 'melon', 'lettuce', 'tomato', 'orange', 'yogurt',
  'yoghurt', 'milk', 'oats', 'eggs', 'lentils', 'dates', 'banana', //
  'salatalik', 'karpuz', 'kavun', 'marul', 'domates', 'portakal', 'yogurt',
  'sut', 'yulaf', 'yumurta', 'mercimek', 'hurma', 'muz',
];

/// A name with one of these is not the food the word suggests.
const List<String> _notThatFood = <String>[
  'زيت',
  'صلصه',
  'معجون',
  'شامبو',
  'صابون',
  'منظف',
  'معطر',
  'مسحوق',
  'كريم',
  'غسول',
  'سوداني',
  'oil',
  'paste',
  'shampoo',
  'soap',
  'cleaner',
  'peanut',
  'yagi',
  'salcasi',
  'sampuan',
  'sabun',
];

String _fold(String s) => s
    .replaceAll('İ', 'i')
    .toLowerCase()
    .replaceAll(RegExp('[ً-ْـ]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll('ç', 'c')
    .replaceAll('ş', 's')
    .replaceAll('ı', 'i')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o');

/// The name as whole words, the article dropped, padded for phrase matching.
String _words(String name) {
  final words = _fold(name)
      .split(RegExp('[^a-z0-9\u0621-\u064A]+'))
      .map((w) => w.startsWith('ال') && w.length > 3 ? w.substring(2) : w);
  return ' ${words.join(' ')} ';
}
// l10n: data-end

/// The pantry's names split into «go easy» and «good at suhoor», each once.
({List<String> easy, List<String> good}) suhoorPantry(Iterable<String> names) {
  final easy = <String>{};
  final good = <String>{};
  for (final name in names) {
    final words = _words(name);
    bool has(List<String> list) => list.any((w) => words.contains(' $w '));
    if (has(_notThatFood)) continue;
    if (has(kThirstyWords)) {
      easy.add(name);
    } else if (has(kSuhoorWords)) {
      good.add(name);
    }
  }
  return (easy: easy.toList(), good: good.toList());
}

/// [count] drinks of water spread evenly inside the night, none at either end.
List<DateTime> waterTimes(DateTime maghrib, DateTime fajr, {int count = 4}) {
  final step = fajr.difference(maghrib) ~/ (count + 1);
  return <DateTime>[for (var i = 1; i <= count; i++) maghrib.add(step * i)];
}

/// One stretch of sleep, in minutes after midnight.
typedef SleepStretch = ({int from, int to});

/// A suggested night around suhoor.
typedef SleepPlan = ({SleepStretch? first, SleepStretch? second, int nap});

const int _day = 24 * 60;

/// Sleep until suhoor, sleep again after Fajr until the usual wake (or an
/// hour before the first thing in the morning, [busy]), and nap what is
/// still missing, at most 90 minutes. All in minutes after midnight, from the
/// member's own usual [bed] and [wake].
SleepPlan sleepPlan({
  required int bed,
  required int wake,
  required int suhoor,
  required int fajr,
  int? busy,
}) {
  final usual = (wake - bed) % _day;
  // More than half a day «after bed» means bedtime has not come yet.
  var first = (suhoor - bed) % _day;
  if (first > _day ~/ 2) first = 0;
  final back = fajr + 20;
  var up = wake;
  if (busy != null && busy - 60 < up) up = busy - 60;
  final second = up > back ? up - back : 0;
  final missing = usual - first - second;
  return (
    first: first > 0 ? (from: bed, to: suhoor) : null,
    second: second > 0 ? (from: back, to: up) : null,
    nap: missing < 20 ? 0 : (missing > 90 ? 90 : missing),
  );
}

/// Whether a dose at [minutes] after midnight falls between Fajr and Maghrib.
bool doseWhileFasting(int minutes, {required int fajr, required int maghrib}) =>
    minutes >= fajr && minutes < maghrib;

/// The daily stretch (minutes after midnight) Zad's non-urgent alerts wait
/// through, from the fasting [days] ahead: the earliest Fajr rounded down and
/// the latest Maghrib rounded up to 15 minutes.
({int from, int to})? alertHoldWindow(
  Iterable<({int fajr, int maghrib})> days,
) {
  int? from;
  int? to;
  for (final d in days) {
    if (from == null || d.fajr < from) from = d.fajr;
    if (to == null || d.maghrib > to) to = d.maghrib;
  }
  if (from == null || to == null) return null;
  return (from: from - from % 15, to: (to + 14) ~/ 15 * 15);
}
