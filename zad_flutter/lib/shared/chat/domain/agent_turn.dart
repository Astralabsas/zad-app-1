/// What one turn of the agent came back with.
///
/// The shape is `zad-brain`'s `agent_turn` response, read from the function
/// rather than guessed: `{ok, reply, executed, proposals, specialist,
/// memory_available, …}`.
///
/// The distinction that matters here is between `executed` and `proposals`.
/// The agent's tools run **on the server**, inside the same turn — `executed`
/// is a receipt for writes that have already happened, not an instruction for
/// the client to carry out. A client that re-applied them through its own
/// repositories would write everything twice. `proposals` is the opposite: the
/// server stopped and is waiting to be told yes.
library;

import 'package:zad/shared/chat/domain/agent_screen.dart';

/// A tool the server already ran.
class AgentExecuted {
  /// Creates a receipt.
  const new({
    required this.tool,
    required this.summary,
    this.ok = true,
    this.undoId,
    this.undone = false,
    this.error,
  });

  /// Reads one entry of `executed`.
  static AgentExecuted? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final summary = (raw['summary'] as String?)?.trim();
    if (summary == null || summary.isEmpty) return null;
    return AgentExecuted(
      tool: (raw['tool'] as String?) ?? '',
      summary: summary,
      ok: raw['ok'] as bool? ?? true,
      undoId: raw['undo_id'] as String?,
      undone: raw['undone'] as bool? ?? false,
      error: raw['error'] as String?,
    );
  }

  /// The tool's name, as the server calls it.
  final String tool;

  /// What it did, in the server's words.
  final String summary;

  /// Whether it succeeded.
  final bool ok;

  /// The `agent_actions` row `zad_agent_undo` takes back, when the write was
  /// recorded as one that can be.
  final String? undoId;

  /// Whether the customer has already taken it back.
  final bool undone;

  /// The server's machine-readable refusal (e.g. `card_already_handled`),
  /// shown in the customer's language instead of [summary] when known.
  final String? error;

  /// The same receipt, taken back.
  AgentExecuted asUndone() => AgentExecuted(
    tool: tool,
    summary: summary,
    ok: ok,
    undoId: undoId,
    undone: true,
    error: error,
  );

  /// Whether this tool changed money the rest of the app is showing.
  ///
  /// Used to decide whether the budget and the transactions list need to be
  /// asked again — the server wrote the row, so the screens holding figures
  /// are out of date the moment this turn returns.
  bool get touchedMoney =>
      // «دفعت النت» بيسجّل مصروف (ZAD_PLAN ١٠.٢أ) — الاسم مافيهوش كلمة فلوس.
      tool == 'mark_subscription_paid' ||
      tool == 'reconcile_cash_balance' ||
      tool == 'bundle' ||
      tool.contains('transaction') ||
      tool.contains('expense') ||
      tool.contains('income') ||
      tool.contains('budget') ||
      tool.contains('obligation');

  /// Whether this tool changed the household — the pantry, the shopping
  /// list, the pharmacy or the subscriptions — so those screens are stale
  /// the moment the turn returns, just as the figures are for money.
  bool get touchedHousehold =>
      tool == 'bundle' ||
      tool.contains('inventory') ||
      tool.contains('shopping') ||
      tool.contains('pharmacy') ||
      tool.contains('subscription');

  /// Round-trips through the cache.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'tool': tool,
    'summary': summary,
    'ok': ok,
    'undo_id': ?undoId,
    if (undone) 'undone': true,
    'error': ?error,
  };
}

/// Something the agent wants to do and is waiting to be allowed to.
class AgentProposal {
  /// Creates a proposal.
  const new({
    required this.tool,
    required this.summary,
    this.input = const <String, dynamic>{},
    this.pendingId,
  });

  /// Reads one entry of `proposals`.
  static AgentProposal? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final tool = (raw['tool'] as String?)?.trim();
    if (tool == null || tool.isEmpty) return null;
    return AgentProposal(
      tool: tool,
      summary: (raw['summary'] as String?) ?? '',
      input: switch (raw['input']) {
        final Map<Object?, Object?> m => Map<String, dynamic>.from(m),
        _ => const <String, dynamic>{},
      },
      pendingId: switch (raw['pending_id']) {
        final String id when id.trim().isNotEmpty => id.trim(),
        _ => null,
      },
    );
  }

  /// The server's id for this card (`pending_id`), sent back on confirm so a
  /// card is carried out once. Older servers, and cards cached before they
  /// sent one, have none.
  final String? pendingId;

  /// The tool to run on confirmation.
  final String tool;

  /// What it would do, in the server's words.
  final String summary;

  /// The arguments to hand back untouched.
  ///
  /// Sent back exactly as received. The client does not read or rewrite them:
  /// the server validated this input when it built the proposal, and editing
  /// it here would mean confirming something different from what was shown.
  final Map<String, dynamic> input;

  /// Round-trips through the cache.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'tool': tool,
    'summary': summary,
    'input': input,
    'pending_id': ?pendingId,
  };
}

/// A note the brain had in front of it for this reply.
class AgentMemory {
  /// Creates a memory note.
  const new({required this.note, this.scope = ''});

  /// Reads one entry of `memory_available`.
  static AgentMemory? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final note = (raw['note'] as String?)?.trim();
    if (note == null || note.isEmpty) return null;
    return AgentMemory(note: note, scope: (raw['scope'] as String?) ?? '');
  }

  /// What the brain knows.
  final String note;

  /// Whose it is — personal, family.
  final String scope;

  /// Round-trips through the cache.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'note': note,
    'scope': scope,
  };
}

/// Why the brain did not answer this turn: the customer's attempts ran out
/// (ZAD_PLAN ٢.٨). The server sends it as `entitlement` beside its written
/// reply, so the chat can put the way out under that reply — an ad, the hour
/// the free attempts come back, the plans — instead of words that say «watch
/// an ad» with no button to press.
class AgentLock {
  /// Creates a lock.
  const new({required this.reason, this.cost, this.left, this.refillAt});

  /// Reads the `entitlement` block; null unless it says the turn was refused.
  static AgentLock? fromJson(Object? raw) {
    if (raw is! Map || raw['allowed'] != false) return null;
    final reason = raw['reason'];
    if (reason is! String || reason.isEmpty) return null;
    return AgentLock(
      reason: reason,
      cost: (raw['cost'] as num?)?.toInt(),
      left: (raw['left'] as num?)?.toInt(),
      refillAt: switch (raw['cycle_reset_at']) {
        final String s => DateTime.tryParse(s),
        _ => null,
      },
    );
  }

  /// The server's reason: `quota_exhausted` (a paid plan's month is spent),
  /// `premium_only`, or the free plan's balance being short.
  final String reason;

  /// What the request would have cost, in attempts.
  final int? cost;

  /// What was left.
  final int? left;

  /// When the attempts come back (the free plan's next refill, a paid plan's
  /// next month).
  final DateTime? refillAt;

  /// Whether an ad can buy the attempts back. A paid plan's month and a
  /// premium-only feature are not for sale by ad.
  bool get adCanHelp => reason != 'quota_exhausted' && reason != 'premium_only';

  /// The daily free cap's refusal: HTTP 200 `{rate_limited: true,
  /// needs_ad_credit: true, reply}` with no `entitlement` block
  /// (`zad-brain/index.ts`). An ad is the way out.
  static const String needsAdCredit = 'needs_ad_credit';

  /// Whether this is the daily-cap lock, not an `entitlement` refusal.
  bool get isDailyCap => reason == needsAdCredit;

  /// Round-trips through the cache.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'allowed': false,
    'reason': reason,
    'cost': cost,
    'left': left,
    'cycle_reset_at': refillAt?.toIso8601String(),
  };
}

/// One finished turn.
class AgentTurn {
  /// Creates a turn.
  const new({
    required this.reply,
    this.executed = const <AgentExecuted>[],
    this.proposals = const <AgentProposal>[],
    this.memoryAvailable = const <AgentMemory>[],
    this.specialist,
    this.appCommands = const <AgentAppCommand>[],
    this.lock,
    this.backup = false,
  });

  /// Reads the `agent_turn` response.
  factory fromJson(Map<String, dynamic> json) => AgentTurn(
    reply: (json['reply'] as String?) ?? '',
    executed: _list(json['executed'], AgentExecuted.fromJson),
    proposals: _list(json['proposals'], AgentProposal.fromJson),
    memoryAvailable: _list(json['memory_available'], AgentMemory.fromJson),
    appCommands: _list(json['app_commands'], AgentAppCommand.fromJson),
    backup: json['backup'] == true,
    lock:
        AgentLock.fromJson(json['entitlement']) ??
        (json['needs_ad_credit'] == true
            ? const AgentLock(reason: AgentLock.needsAdCredit)
            : null),
    specialist: switch (json['specialist']) {
      // "general" is the absence of a specialist, not one of them — showing a
      // badge for it would put a label on every ordinary message.
      final String s when s.isNotEmpty && s != 'general' => s,
      _ => null,
    },
  );

  /// What the agent said.
  final String reply;

  /// The backup model wrote the reply, so it is shorter than usual. Absent
  /// from an older server.
  final bool backup;

  /// Why it could not answer, when its attempts ran out.
  final AgentLock? lock;

  /// What it already did.
  final List<AgentExecuted> executed;

  /// What it is asking to do.
  final List<AgentProposal> proposals;

  /// What it had in front of it.
  final List<AgentMemory> memoryAvailable;

  /// Which specialist handled the message, or null for the generalist.
  final String? specialist;

  /// Screens the agent asked the app to open. Acted on once, when the turn
  /// arrives — never kept with the message, so reopening the chat does not
  /// open them again.
  final List<AgentAppCommand> appCommands;

  /// Whether this turn said or did anything at all.
  ///
  /// A turn with no reply, no execution and no proposal is, from the
  /// customer's side, indistinguishable from the agent having fallen over —
  /// so it is treated as a failure rather than shown as an empty bubble.
  bool get isEmpty =>
      reply.trim().isEmpty && executed.isEmpty && proposals.isEmpty;

  /// Whether anything in this turn moved money.
  bool get touchedMoney => executed.any((e) => e.ok && e.touchedMoney);

  /// Whether anything in this turn changed the household screens.
  bool get touchedHousehold => executed.any((e) => e.ok && e.touchedHousehold);

  static List<T> _list<T>(Object? raw, T? Function(Object?) read) =>
      (raw as List<Object?>? ?? const <Object?>[])
          .map(read)
          .whereType<T>()
          .toList();
}
