/// One row of `agent_actions`: something زاد did to the customer's data, and
/// whether it can be taken back.
///
/// Every write tool in `zad-brain` records one (`audit.ts`'s `recordAction`),
/// whichever door the turn came in by — the app chat, Telegram, a voice note,
/// a confirmed proposal, the daily review. This list is the customer's view of
/// that log: what زاد touched, in words, and an undo where the server can
/// actually perform one.
library;

import 'package:flutter/foundation.dart';
import 'package:zad/core/l10n/l10n.dart';

/// The tables `zad_agent_undo` knows how to restore — the seven read off the
/// deployed function on 2026-09-21, plus the seven trash tables added by
/// `20261121140000_undo_knows_every_trash_table` (ZAD_OR_PLAN M1.6). Any other
/// table answers `table_not_undoable`, so offering the button for it would
/// only ever end in an apology.
const Set<String> kUndoableTables = <String>{
  'zad_transactions',
  'zad_inventory',
  'zad_pharmacy_items',
  'zad_pharmacy_doses',
  'zad_shopping_list',
  'zad_obligations',
  'zad_subscriptions',
  'zad_debts',
  'zad_maintenance_items',
  'zad_documents',
  'zad_appointments',
  'zad_memory',
  'zad_category_budgets',
  'zad_users',
};

/// An action.
@immutable
class AgentAction {
  /// Creates an action.
  const new({
    required this.id,
    required this.toolName,
    required this.source,
    required this.status,
    required this.createdAt,
    this.targetTable,
    this.targetId,
    this.resultSummary,
  });

  /// Reads a row.
  factory fromJson(Map<String, dynamic> json) => AgentAction(
    id: json['id'] as String,
    toolName: (json['tool_name'] as String?) ?? '',
    source: (json['source'] as String?) ?? '',
    status: (json['status'] as String?) ?? '',
    createdAt: switch (json['created_at']) {
      final String s => DateTime.parse(s).toUtc(),
      _ => DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    },
    targetTable: json['target_table'] as String?,
    targetId: json['target_id'] as String?,
    resultSummary: json['result_summary'] as String?,
  );

  /// The row id.
  final String id;

  /// The tool the brain ran, e.g. `log_transaction`.
  final String toolName;

  /// Which door the turn came in by.
  final String source;

  /// `applied`, `undone` or `rejected`.
  final String status;

  /// When it happened.
  final DateTime createdAt;

  /// The table it wrote, when it wrote one row.
  final String? targetTable;

  /// The row it wrote.
  final String? targetId;

  /// The brain's own one-line account of what it did.
  final String? resultSummary;

  /// Whether the server can take it back: it happened, it wrote one known row,
  /// and that row's table is one `zad_agent_undo` restores.
  bool get isUndoable =>
      status == 'applied' &&
      targetId != null &&
      kUndoableTables.contains(targetTable);

  /// Round-trips through the cache.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'tool_name': toolName,
    'source': source,
    'status': status,
    'created_at': createdAt.toIso8601String(),
    'target_table': targetTable,
    'target_id': targetId,
    'result_summary': resultSummary,
  };
}

/// What the customer reads for a tool name.
///
/// Covers every tool `zad-brain` declares that can write. A name missing here
/// reads as a plain "a change by زاد" rather than the raw identifier — Kotlin
/// fell back to the identifier, and five tools that do run on the live project
/// (`add_obligation`, `add_appointment`, …) showed up as English snake case.
///
/// Arabic when no [l] is given.
String agentToolLabel(String tool, [ZadL10n? l]) {
  final t = l ?? zadL10nArabic;
  return switch (tool) {
    'family_chore_plan_apply' => t.agentToolFamilyChorePlanApply,
    'stock_suggestion_add' => t.agentToolStockSuggestionAdd,
    'set_app_setting' => t.agentToolSetAppSetting,
    'delete_memory' => t.agentToolDeleteMemory,
    'restore_deleted' => t.agentToolRestoreDeleted,
    'mark_subscription_paid' => t.agentToolMarkSubscriptionPaid,
    'add_shortages_to_shopping' => t.agentToolAddShortages,
    'snooze_pharmacy_dose' => t.agentToolSnoozeDose,
    'report_price' => t.agentToolReportPrice,
    'clear_place_visits' => t.agentToolClearPlaceVisits,
    'rate_recipe' => t.agentToolRateRecipe,
    'dismiss_insight' => t.agentToolDismissInsight,
    'log_transaction' => t.brToolLogTransaction,
    'update_transaction' => t.brToolUpdateTransaction,
    'delete_transaction' => t.brToolDeleteTransaction,
    'set_transaction_category' => t.brToolSetTransactionCategory,
    'merge_duplicate_expense' => t.brToolMergeDuplicateExpense,
    'reconcile_cash_balance' => t.brToolReconcileCashBalance,
    'parse_notification_payload' => t.brToolParseNotificationPayload,
    'set_monthly_limit' => t.brToolSetMonthlyLimit,
    'confirm_cycle_start' => t.brToolConfirmCycleStart,
    'set_market' => t.brToolSetMarket,
    'add_obligation' => t.brToolAddObligation,
    'confirm_obligation' => t.brToolConfirmObligation,
    'update_obligation' => t.brToolUpdateObligation,
    'delete_obligation' => t.brToolDeleteObligation,
    'add_subscription' => t.brToolAddSubscription,
    'update_subscription' => t.brToolUpdateSubscription,
    'delete_subscription' => t.brToolDeleteSubscription,
    'add_debt' => t.brToolAddDebt,
    'update_debt' => t.brToolUpdateDebt,
    'delete_debt' => t.brToolDeleteDebt,
    'add_inventory_item' => t.brToolAddInventoryItem,
    'update_inventory_qty' => t.brToolUpdateInventoryQty,
    'delete_inventory_item' => t.brToolDeleteInventoryItem,
    'add_shopping_item' => t.brToolAddShoppingItem,
    'complete_shopping_item' => t.brToolCompleteShoppingItem,
    'delete_shopping_item' => t.brToolDeleteShoppingItem,
    'add_pharmacy_item' => t.brToolAddPharmacyItem,
    'update_pharmacy_item' => t.brToolUpdatePharmacyItem,
    'delete_pharmacy_item' => t.brToolDeletePharmacyItem,
    'log_pharmacy_dose' => t.brToolLogPharmacyDose,
    'add_maintenance_item' => t.brToolAddMaintenanceItem,
    'update_maintenance_item' => t.brToolUpdateMaintenanceItem,
    'delete_maintenance_item' => t.brToolDeleteMaintenanceItem,
    'save_document' => t.brToolSaveDocument,
    'delete_document' => t.brToolDeleteDocument,
    'add_gathering_to_list' => t.brToolAddGatheringToList,
    'add_appointment' => t.brToolAddAppointment,
    'update_appointment' => t.brToolUpdateAppointment,
    'add_place_reminder' => t.brToolAddPlaceReminder,
    'cancel_place_reminder' => t.brToolCancelPlaceReminder,
    'schedule_task' => t.brToolScheduleTask,
    'remember' => t.brToolRemember,
    'link_memory' => t.brToolLinkMemory,
    'update_customer_profile' => t.brToolUpdateCustomerProfile,
    'set_life_goal' => t.brToolSetLifeGoal,
    'set_broke_mode' => t.brToolSetBrokeMode,
    'start_savings_challenge' => t.brToolStartSavingsChallenge,
    'stop_savings_challenge' => t.brToolStopSavingsChallenge,
    'update_emergency_fund_balance' => t.brToolUpdateEmergencyFundBalance,
    'allocate_income' => t.brToolAllocateIncome,
    'set_sleep_window' => t.brToolSetSleepWindow,
    'learn_skill' => t.brToolLearnSkill,
    'save_trusted_technician' => t.brToolSaveTrustedTechnician,
    'open_support_ticket' => t.brToolOpenSupportTicket,
    'answer_same_product' => t.brToolAnswerSameProduct,
    _ => t.brToolOther,
  };
}

/// Which door the turn came in by, in words.
String agentSourceLabel(String source, [ZadL10n? l]) {
  final t = l ?? zadL10nArabic;
  return switch (source) {
    'app_chat' => t.brSourceChat,
    'telegram' => t.brSourceTelegram,
    'voice' => t.brSourceVoice,
    'confirm' => t.brSourceConfirm,
    'daily' => t.brSourceDaily,
    'event' => t.brSourceEvent,
    _ => t.appTitle,
  };
}

/// Why an undo did not happen, as `zad_agent_undo` answers it.
enum UndoFailure {
  /// Something newer changed the same row; that has to go first.
  newerActionExists,

  /// Already taken back.
  alreadyUndone,

  /// It was refused when it ran, so nothing happened to take back.
  neverApplied,

  /// The server has no way to restore it.
  notUndoable,

  /// A chore assignment the assignee already answered, or that is done.
  choreAnswered,

  /// Accepting or declining a chore is final.
  choreResponseFinal,

  /// The row it wrote is gone.
  targetMissing,

  /// The session or the ownership check failed.
  notAllowed,

  /// No answer at all.
  offline,

  /// Anything else.
  unknown;

  /// What the customer reads, in their language.
  String text(ZadL10n l) => switch (this) {
    newerActionExists => l.brUndoNewer,
    alreadyUndone => l.brUndoAlready,
    neverApplied => l.brUndoNever,
    notUndoable => l.brUndoNot,
    choreAnswered => l.undoChoreAnswered,
    choreResponseFinal => l.undoChoreFinal,
    targetMissing => l.brUndoMissing,
    notAllowed => l.brUndoNotAllowed,
    offline => l.brUndoOffline,
    unknown => l.brUndoUnknown,
  };

  /// Reads the function's `error` code.
  static UndoFailure fromCode(String? code) => switch (code) {
    'newer_action_exists' => newerActionExists,
    'already_undone' => alreadyUndone,
    'chore_already_answered' || 'chore_completed' => choreAnswered,
    'chore_response_final' => choreResponseFinal,
    'action_never_applied' => neverApplied,
    'action_not_undoable' ||
    'table_not_undoable' ||
    'profile_delete_refused' ||
    'nothing_to_restore' => notUndoable,
    'target_row_missing' || 'no_action_to_undo' => targetMissing,
    'not_authenticated' || 'ownership_mismatch' => notAllowed,
    _ => unknown,
  };
}
