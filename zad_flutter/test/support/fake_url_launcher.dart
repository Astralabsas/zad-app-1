// Records every link the app hands to the system, instead of opening it.

import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class FakeUrlLauncher extends UrlLauncherPlatform
    with MockPlatformInterfaceMixin {
  /// What was launched, in order.
  final List<(String, PreferredLaunchMode)> launched =
      <(String, PreferredLaunchMode)>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add((url, options.mode));
    return true;
  }
}

/// Installs a recorder as the platform's launcher.
FakeUrlLauncher fakeUrlLauncher() =>
    UrlLauncherPlatform.instance = FakeUrlLauncher();
