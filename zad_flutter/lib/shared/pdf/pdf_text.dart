// Text helpers shared by every PDF the app draws (monthly and family reports).

/// The bundled font the PDF is drawn with.
const String monthlyReportFontAsset = 'assets/fonts/cairo_pdf.ttf';

/// Drops what Cairo has no glyph for — emoji, their joiners and variation
/// selectors, and the dingbat/symbol blocks the model likes to sprinkle in —
/// so the PDF shows clean text instead of empty boxes.
String pdfSafeText(String text) {
  final out = StringBuffer();
  for (final r in text.runes) {
    final drop =
        r > 0xFFFF ||
        (r >= 0x2600 && r <= 0x27BF) ||
        (r >= 0x2B00 && r <= 0x2BFF) ||
        (r >= 0xFE00 && r <= 0xFE0F) ||
        r == 0x200D ||
        r == 0x20E3;
    if (!drop) out.writeCharCode(r);
  }
  return out.toString().replaceAll(RegExp(' {2,}'), ' ').trim();
}

/// Brackets every word with U+200C, the empty zero-width glyph `cairo_pdf.ttf`
/// carries, so `package:pdf`'s right-to-left mirroring sees no side bearing at
/// either end of a word. Spaces and line breaks are kept as they are.
String pdfWords(String text) =>
    text.replaceAllMapped(RegExp(r'[^\s]+'), (m) => '\u200C${m[0]}\u200C');
