// Which scene a cooking step gets, in Arabic, English and Turkish, and the one
// photograph cooking mode may show.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/recipes/domain/step_scene.dart';

void main() {
  test('each language reads its own steps', () {
    final cases = <String, CookAction>{
      'اغسل الطماطم كويس': CookAction.wash,
      'قطّع البصل': CookAction.chop,
      'وافرمي التوم': CookAction.chop,
      'اعجن العجينة': CookAction.knead,
      'قلّب الخليط': CookAction.stir,
      'ضيف شوية ملح': CookAction.pour,
      'حمّر اللحمة': CookAction.fry,
      'اسلق المكرونة': CookAction.boil,
      'سيبها على النار': CookAction.boil,
      'ادخلها الفرن': CookAction.bake,
      'دخلها التلاجة ساعة': CookAction.rest,
      'قدّمها سخنة': CookAction.serve,
      'Dice the onions': CookAction.chop,
      'Whisk the eggs': CookAction.stir,
      'Pour the mixture into a tin': CookAction.pour,
      'Bake for 20 minutes': CookAction.bake,
      'Heat the pan': CookAction.boil,
      'Serve with rice': CookAction.serve,
      'Soğanları doğrayın': CookAction.chop,
      'İyice karıştırın': CookAction.stir,
      'Fırında 20 dakika pişirin': CookAction.bake,
      'Suyu kaynatın': CookAction.boil,
      'Buzdolabında dinlendirin': CookAction.rest,
    };
    for (final MapEntry(key: step, value: action) in cases.entries) {
      expect(cookActionFor(step), action, reason: step);
    }
  });

  test('unknown words fall back to the neutral scene', () {
    expect(cookActionFor('بالهنا والشفا'), CookAction.other);
    expect(cookActionFor(''), CookAction.other);
    // A red pepper is not frying.
    expect(cookActionFor('فلفل أحمر'), CookAction.other);
  });

  test("only the recipe's own YouTube video gives a photograph", () {
    expect(
      sourceCover('https://www.youtube.com/watch?v=abc123XYZ'),
      'https://i.ytimg.com/vi/abc123XYZ/hqdefault.jpg',
    );
    expect(sourceCover('https://youtu.be/abc123XYZ'), isNotNull);
    expect(sourceCover('https://www.tiktok.com/@a/video/1'), isNull);
    expect(sourceCover(null), isNull);
  });
}
