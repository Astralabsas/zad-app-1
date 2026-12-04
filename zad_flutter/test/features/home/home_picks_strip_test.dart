// «ترشيحات زاد» on home: only rows with an https link and a title, and a
// picture only for a YouTube video.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/home/presentation/home_picks_strip.dart';

void main() {
  test('a row without an https link or a title is dropped', () {
    expect(
      HomePick.fromJson(<String, Object?>{
        'source_url': 'http://x.test',
        'title': 'وصفة',
      }),
      isNull,
    );
    expect(
      HomePick.fromJson(<String, Object?>{'source_url': 'https://x.test'}),
      isNull,
    );
  });

  test('a shop link is never a pick', () {
    expect(
      HomePick.fromJson(<String, Object?>{
        'source_url': 'https://www.amazon.eg/dp/B0',
        'title': 'عرض',
      }),
      isNull,
    );
  });

  test('only a YouTube video has a cover', () {
    HomePick pick(String url) => HomePick.fromJson(<String, Object?>{
      'source_url': url,
      'title': 'وصفة',
    })!;
    expect(
      pick('https://www.youtube.com/watch?v=abc123XYZ').imageUrl,
      'https://i.ytimg.com/vi/abc123XYZ/hqdefault.jpg',
    );
    expect(pick('https://www.tiktok.com/@a/video/1').imageUrl, isEmpty);
  });
}
