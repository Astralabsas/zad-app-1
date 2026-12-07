/// Whether the support-only tools are drawn: «تشخيص الأتمتة», and the bank
/// parser test with its technical output. Customers never see them. The app
/// has no version line to hide a gesture on, so the gate is the debug build.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// True in a debug build only; tests override it to draw the customer's view.
final supportToolsProvider = Provider<bool>((ref) => kDebugMode);
