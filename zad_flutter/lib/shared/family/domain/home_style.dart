/// Which home a member gets, decided from their own traits only.
///
/// A child or an elder gets one card and the voice, with nothing to type.
/// The rule reads `member_kind` and `birth_year` and never the shape of the
/// family: no "the youngest", no "the one who is not the admin". A member
/// nobody described stays on the ordinary home.
library;

/// The two homes.
enum HomeStyle {
  /// The ordinary home.
  standard,

  /// One card, voice first, no text input.
  simple,
}

/// Youngest age at which the ordinary home is offered.
const int kSimpleHomeBelowAge = 13;

/// Age from which the simple home is offered.
const int kSimpleHomeFromAge = 70;

/// The home for a member of [memberKind] born in [birthYear], on a date in
/// year [thisYear]. An explicit kind of child or elder decides; otherwise the
/// age does; with neither, [HomeStyle.standard].
HomeStyle homeStyleFor({
  required String? memberKind,
  required int? birthYear,
  required int thisYear,
}) {
  if (memberKind == 'child' || memberKind == 'elder') return HomeStyle.simple;
  // A year that cannot be a birth year says nothing.
  if (birthYear == null || birthYear > thisYear || birthYear < thisYear - 120) {
    return HomeStyle.standard;
  }
  final age = thisYear - birthYear;
  return age < kSimpleHomeBelowAge || age >= kSimpleHomeFromAge
      ? HomeStyle.simple
      : HomeStyle.standard;
}
