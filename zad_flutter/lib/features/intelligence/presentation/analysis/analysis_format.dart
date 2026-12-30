/// How the analysis page writes a figure, a day and an area.
library;

import 'package:flutter/painting.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/domain/analysis_view.dart';

/// A whole figure with its thousands.
String figure(num value) => NumberFormat('#,##0', 'en').format(value.round());

/// A figure with the account's currency.
String amount(num value, String currency) =>
    '${figure(value)} $currency'.trim();

/// «23/9».
String shortDay(DateTime day) => '${day.day}/${day.month}';

/// The weekday of an ISO number, Monday 1.
String weekdayName(ZadL10n l, num isodow) =>
    l.irWeekdayCasual('d${isodow.round()}');

/// An area's name.
String areaName(ZadL10n l, AnalysisArea area) => switch (area) {
  AnalysisArea.money => l.anAreaMoney,
  AnalysisArea.house => l.anAreaHouse,
  AnalysisArea.health => l.anAreaHealth,
  AnalysisArea.family => l.anAreaFamily,
  AnalysisArea.zad => l.anAreaZad,
};

/// An area's colour.
Color areaColor(AnalysisArea area) => switch (area) {
  AnalysisArea.money => ZadWorldColors.areaMoney,
  AnalysisArea.house => ZadWorldColors.areaHouse,
  AnalysisArea.health => ZadWorldColors.areaHealth,
  AnalysisArea.family => ZadWorldColors.areaFamily,
  AnalysisArea.zad => ZadWorldColors.areaZad,
};
