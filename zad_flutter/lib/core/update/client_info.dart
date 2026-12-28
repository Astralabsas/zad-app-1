/// What each request says about the copy of the app sending it.
library;

import 'package:package_info_plus/package_info_plus.dart';

/// Says if Google Play installed it: a copy from an APK file never updates.
String clientInfo(PackageInfo info, {required String system}) {
  // A character a header cannot carry makes Dart throw on every request.
  String safe(String value) => Uri.encodeFull(value).replaceAll('%20', ' ');
  final store = info.installerStore == 'com.android.vending' ? 'play' : 'file';
  return 'zad/${safe(info.version)}+${safe(info.buildNumber)}; store=$store; '
      'platform=Android; platform-version=${safe(system)}';
}
