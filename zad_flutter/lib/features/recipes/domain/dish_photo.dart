/// A dish photograph with the credit Pexels asks for.
library;

/// The photo of a dish, from the server's cache of Pexels results.
class DishPhoto {
  /// Creates a photo.
  const new({
    required this.url,
    required this.photographer,
    required this.photoUrl,
    this.photographerUrl,
  });

  /// Reads the server's `image` object, or null when it is missing or has no
  /// https picture and no photographer to credit.
  static DishPhoto? fromJson(Object? raw) {
    if (raw is! Map) return null;
    String? https(Object? v) {
      final s = v?.toString().trim() ?? '';
      return s.startsWith('https://') ? s : null;
    }

    final url = https(raw['url']);
    // The credit link opens in the browser: Pexels pages only.
    final photoUrl = switch (https(raw['photo_url'])) {
      final String u
          when Uri.tryParse(u)?.host.endsWith('pexels.com') ?? false =>
        u,
      _ => null,
    };
    final photographer = (raw['photographer'] as Object?)?.toString().trim();
    if (url == null ||
        photoUrl == null ||
        photographer == null ||
        photographer.isEmpty) {
      return null;
    }
    return DishPhoto(
      url: url,
      photographer: photographer,
      photoUrl: photoUrl,
      photographerUrl: https(raw['photographer_url']),
    );
  }

  /// The picture.
  final String url;

  /// Who took it.
  final String photographer;

  /// The photo's page on Pexels.
  final String photoUrl;

  /// The photographer's Pexels page.
  final String? photographerUrl;
}
