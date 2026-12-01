/// SHEIN's links open in the SHEIN app (`com.zzkko`), the way Amazon's do:
/// an Android intent aimed at the app's package (`MainActivity`, channel
/// `zad/amazon_app`, method `openShein`). The caller falls back to the link
/// itself when this answers false.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('zad/amazon_app');

final RegExp _onelink = RegExp(r'^https://onelink\.shein\.com/\d+/');

/// True when the SHEIN app took [url]. False on iPhone and anywhere else (the
/// universal link opens the app there), when the app is not installed or does
/// not take the link, or when [url] is not a dashboard link.
Future<bool> openInSheinApp(String url) async {
  if (!_onelink.hasMatch(url)) return false;
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    return await _channel.invokeMethod<bool>('openShein', <String, String>{
          'url': url,
        }) ??
        false;
  } on Object catch (e) {
    debugPrint('shein app not opened: $e');
    return false;
  }
}
