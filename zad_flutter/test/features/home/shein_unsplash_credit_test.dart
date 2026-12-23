import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/home/presentation/home_shein_strip.dart';

void main() {
  test('only Unsplash hosts count as stand-in photos', () {
    expect(
      isUnsplashPhoto('https://images.unsplash.com/photo-1?w=400'),
      isTrue,
    );
    expect(
      isUnsplashPhoto('https://img.ltwebstatic.com/images3/x.jpg'),
      isFalse,
    );
    expect(isUnsplashPhoto(''), isFalse);
    expect(isUnsplashPhoto('https://evil.com/unsplash.com.jpg'), isFalse);
  });

  test('only images.pexels.com counts as a Pexels stand-in', () {
    expect(
      isPexelsPhoto('https://images.pexels.com/photos/1/a.jpeg?w=800'),
      isTrue,
    );
    expect(isPexelsPhoto('https://evil.com/images.pexels.com.jpg'), isFalse);
    expect(isPexelsPhoto('https://images.unsplash.com/photo-1'), isFalse);
  });
}
