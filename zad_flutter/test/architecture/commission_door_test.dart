// The app's half of the commission door (item 24; the server's is
// `_shared/commissionDoor_test.ts`). A commerce link opens through
// `openAmazonLink` or one of the SHEIN openers. Every file that calls
// `launchUrl` itself is listed here with why that is safe; a new one fails
// until someone decides.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const Map<String, String> _openers = <String, String>{
  'lib/shared/affiliate/data/affiliate_repository.dart': 'the Amazon door',
  'lib/shared/alerts/data/push_platform.dart':
      'Amazon goes to the Amazon opener; safeSourceUrl ran commissionUrl',
  'lib/features/offers/presentation/offers_screen.dart':
      'Amazon goes to openAmazonLink; the rest are network tracking links, '
      "SHEIN's unpaid pages dropped in offers.dart",
  'lib/features/nearby/presentation/home_deals_carousel.dart':
      "SHEIN's dashboard link only (sheinOffersFromJson)",
  'lib/features/home/presentation/home_shein_strip.dart':
      'links that passed sheinPickLink',
  'lib/features/recipes/presentation/recipe_detail_screen.dart':
      "the dish photo's Pexels credit page (DishPhoto keeps pexels.com only)",
  'lib/features/home/presentation/home_shop_block.dart':
      "the item photos' credit link to pexels.com; shops open through "
      'openAmazonSearch',
  'lib/features/home/presentation/home_picks_strip.dart':
      'social posts only (HomePick keeps youtube, tiktok and instagram)',
  'lib/features/brain/presentation/track_record_screen.dart':
      'a social video (zad_social_picks), not a shop',
  'lib/features/family/presentation/family_chat_extras.dart':
      "the family's own attachment",
  'lib/features/auth/presentation/consent_sheet.dart': 'legal pages',
  'lib/features/support/presentation/terms_screen.dart': 'legal pages',
  'lib/features/support/presentation/help_support_screen.dart': 'support',
  'lib/features/telegram/presentation/telegram_binding.dart': 'the Zad bot',
  'lib/features/maintenance/presentation/trusted_technicians_sheet.dart':
      'a phone call',
  'lib/features/glucose/presentation/glucose_call.dart': 'a phone call',
  'lib/features/emergency/presentation/emergency_card_screen.dart':
      'a phone call to the emergency number',
  'lib/features/pharmacy/presentation/pharmacy_radar_screen.dart':
      'a phone call, a map, or a web page the server filtered of shops',
  'lib/features/nearby/presentation/popular_stores_section.dart':
      'a store home page that passed commissionUrl; Amazon goes to '
      'openAmazonLink',
  'lib/features/pharmacy/presentation/medicine_prices_view.dart':
      'Amazon goes to openAmazonLink; the rest passed the server commissionUrl '
      '(https only, no unapproved SHEIN)',
  'lib/features/paywall/presentation/paywall_cancel_sheet.dart':
      'Google Play subscriptions management page only',
};

final RegExp _launch = RegExp(r'\blaunchUrl(String)?\(');

void main() {
  test('only the listed files open a URL themselves', () {
    final callers = <String>{
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            _launch.hasMatch(f.readAsStringSync()))
          f.path.replaceAll(r'\', '/'),
    };
    expect(
      callers.difference(_openers.keys.toSet()),
      isEmpty,
      reason:
          'A new launchUrl. A shop link goes through openAmazonLink; '
          'anything else is added to _openers with the reason.',
    );
    expect(
      _openers.keys.toSet().difference(callers),
      isEmpty,
      reason: 'A listed file no longer opens URLs — drop it from the list.',
    );
  });
}
