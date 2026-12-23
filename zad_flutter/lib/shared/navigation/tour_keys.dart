/// The controls the guided tour lights, shared by the shell and Home.
library;

import 'package:flutter/widgets.dart';

/// The controls the tour points at, placed where each one is drawn.
abstract final class ZadTourKeys {
  /// الرئيسية.
  static final GlobalKey home = GlobalKey(debugLabel: 'tour-home');

  /// The living house at the top of Home.
  static final GlobalKey scene = GlobalKey(debugLabel: 'tour-scene');

  /// The bar's «القائمة», the way to فلوسي.
  static final GlobalKey menu = GlobalKey(debugLabel: 'tour-menu');

  /// بيتي.
  static final GlobalKey house = GlobalKey(debugLabel: 'tour-house');

  /// عيلتي.
  static final GlobalKey family = GlobalKey(debugLabel: 'tour-family');

  /// المزيد.
  static final GlobalKey more = GlobalKey(debugLabel: 'tour-more');

  /// The way to talk to Zad: the mic orb, or زاد in the middle of the bar.
  static final GlobalKey mic = GlobalKey(debugLabel: 'tour-mic');

  /// The camera button.
  static final GlobalKey camera = GlobalKey(debugLabel: 'tour-camera');

  /// The bell.
  static final GlobalKey bell = GlobalKey(debugLabel: 'tour-bell');
}
