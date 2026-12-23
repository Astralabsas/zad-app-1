/// What the customer reads for a technician's trade.
library;

import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/household/domain/home_emergency.dart';

/// «سباك», "Plumber".
String tradeLabel(ZadL10n l, TechnicianTrade trade) => l.techTrade(trade.wire);
