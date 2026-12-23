/// Kotlin's `generateSmartNotifications`: after the notifications load, the
/// four local checks that write `app_notifications` rows for this account
/// (the bell reads them back like any other):
///
/// 1. «⚠️ تنبيه الميزانية — N%» at 85% of the monthly ceiling (unless the
///    customer turned «تنبيهات تخطي الميزانية» off);
/// 2. «🔔 تجديد X قريب!» for a renewal within three days;
/// 3. «📦 مخزون منخفض» for up to three low items (unless the customer
///    turned «تنبيهات نقص المخزون» off);
/// 4. «🤔 هل خلص X؟» for up to two items the learner thinks ran out.
///
/// Each is skipped while an unread one like it is already there, exactly as
/// Kotlin checks. All local — no model call.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/data/pantry_learning.dart';
import 'package:zad/shared/inventory/data/restock_cycles.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/necessity.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/notifications/domain/app_notification.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';
import 'package:zad/shared/worlds/zad_world.dart';

String _money(double v, String currency) =>
    '${formatMoney(v, currency)} $currency'.trim();

/// «⚠️ تنبيه الميزانية — N%» once [spent] reaches 85% of [limit], or null:
/// no ceiling, under 85%, one already unread, or the switch
/// «تنبيهات تخطي الميزانية» off. That switch used to be read by nothing —
/// the alert came whatever it said (owner, 2026-10-01: «تفعيلها وهمي»).
(String, String)? budgetAlert({
  required double spent,
  required double? limit,
  required bool enabled,
  required String currency,
  required bool Function(String title) alreadyUnread,
  ZadL10n? l10n,
}) {
  final l = l10n ?? zadL10nArabic;
  if (!enabled || limit == null || limit <= 0 || spent < limit * 0.85) {
    return null;
  }
  final pct = (spent / limit * 100).toInt();
  final title = l.smartBudgetTitle(pct);
  if (alreadyUnread(title)) return null;
  return (
    title,
    l.smartBudgetBody(_money(spent, currency), _money(limit, currency)),
  );
}

/// Whether [title] carries the heading [head] in any of the app's languages:
/// an unread row may have been written before the customer switched.
bool _headed(String title, String Function(ZadL10n l) head) => ZadL10n
    .supportedLocales
    .any((locale) => title.contains(head(lookupZadL10n(locale))));

/// The up to three items the low-stock alert names: essential ones first,
/// occasional ones never.
List<InventoryItem> lowStockAlertItems(
  List<InventoryItem> items,
  Set<String> essential,
) {
  final low = <InventoryItem>[
    for (final i in items)
      if (i.isLowStock && !i.isOccasional) i,
  ];
  bool first(InventoryItem i) =>
      necessityOf(i, essential) == Necessity.essential;
  return <InventoryItem>[
    ...low.where(first),
    ...low.where((i) => !first(i)),
  ].take(3).toList();
}

/// Writes the alerts that are due. Returns how many were written.
Future<int> generateSmartNotifications(
  Ref ref,
  List<AppNotification> existing,
) async {
  final client = ref.read(supabaseClientProvider);
  final userId = client.auth.currentUser?.id;
  if (userId == null) return 0;
  final l = ref.read(zadL10nProvider);

  final unread = existing.where((n) => !n.isRead).toList();
  bool unreadWith(bool Function(String title) test) =>
      unread.any((n) => test(n.title));
  final currency = ref.read(shownCurrencyProvider);
  final zone = tz.getLocation(ref.read(accountTimeZoneProvider));
  final local = tz.TZDateTime.from(ref.read(nowProvider)().toUtc(), zone);
  final today = DateTime.utc(local.year, local.month, local.day);
  final alerts = <(String, String, ZadWorld)>[];

  // 1. The budget at 85%, on the server's own cycle and balance. Adding up
  // the calendar month here said «454%» to an account the server had at 0%.
  final budget = ref.read(budgetControllerProvider).snapshot;
  final remaining = budget?.remaining;
  if (budget != null &&
      remaining != null &&
      budget.coversNow(ref.read(nowProvider)())) {
    final alert = budgetAlert(
      spent: budget.spent,
      limit: budget.spent + remaining,
      enabled: ref
          .read(alertPrefsProvider)
          .isEnabledUnlessOff(AlertPrefs.budgetOverrun),
      currency: currency,
      alreadyUnread: (_) =>
          unreadWith((t) => _headed(t, (l) => l.smartBudgetHead)),
      l10n: l,
    );
    if (alert != null) alerts.add((alert.$1, alert.$2, ZadWorld.budget));
  }

  // 2. A renewal within three days.
  for (final sub in ref.read(subscriptionsControllerProvider).items) {
    final raw = sub.renewalDate;
    if (!sub.isActive || raw == null || raw.length < 10) continue;
    final date = DateTime.tryParse(raw.substring(0, 10));
    if (date == null) continue;
    final days = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(today).inDays;
    if (days < 0 || days > 3) continue;
    if (unreadWith((t) => t.contains(sub.title))) continue;
    alerts.add((
      l.smartRenewTitle(sub.title),
      l.smartRenewBody(sub.title, _money(sub.amount, currency), days),
      ZadWorld.subs,
    ));
  }

  // 3. Low stock (the pantry already puts shortages on the list). The
  // server's essential set is waited for; the read never throws.
  await ref.read(itemCyclesProvider.future);
  final low = lowStockAlertItems(
    ref.read(pantryControllerProvider).items,
    ref.read(essentialItemsProvider),
  );
  if (low.isNotEmpty &&
      ref
          .read(alertPrefsProvider)
          .isEnabledUnlessOff(AlertPrefs.lowInventory) &&
      !unreadWith((t) => _headed(t, (l) => l.smartLowTitle))) {
    alerts.add((
      l.smartLowTitle,
      l.smartLowBody(low.map((i) => i.itemName).join(l.listSeparator)),
      ZadWorld.inv,
    ));
  }

  // 4. The server's check-in (zad_pantry_learning). Waited for: read cold,
  // the reading is still on its way and would say nothing.
  try {
    await ref.read(pantryLearningProvider.future);
  } on Object {
    // No reading, no question.
  }
  for (final c in ref.read(checkInCandidatesProvider).take(2)) {
    final name = c.item.itemName;
    if (unreadWith((t) => t.contains(name))) continue;
    alerts.add((l.smartCheckTitle(name), l.smartCheckBody(name), ZadWorld.inv));
  }

  var written = 0;
  for (final (title, message, world) in alerts) {
    try {
      await client.from('app_notifications').insert(<String, dynamic>{
        'user_id': userId,
        'title': title,
        'message': message,
        'is_read': false,
        // The bell's colour: the words no longer say it in every language.
        'source': world.name,
      });
      written++;
    } on Object catch (e) {
      debugPrint('smart notification not written: $e');
    }
  }
  return written;
}
