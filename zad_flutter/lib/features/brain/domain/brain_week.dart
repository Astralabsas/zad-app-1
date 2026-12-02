/// What `zad_view_brain_week` says about the last days: what Zad learned about
/// the customer, and the decisions it took, each with whether the server will
/// take it back. The server classifies and decides `undoable`; this only reads.
library;

import 'package:flutter/foundation.dart';
import 'package:zad/features/brain/domain/agent_action.dart';

/// One learned fact or one decision.
@immutable
class BrainWeekItem {
  /// Creates an item.
  const new({
    required this.id,
    required this.toolName,
    required this.source,
    required this.status,
    required this.createdAt,
    required this.undoable,
    this.summary,
    this.targetTable,
  });

  /// Reads one entry of the view.
  factory fromJson(Map<String, dynamic> json) => BrainWeekItem(
    id: json['id'] as String,
    toolName: (json['tool_name'] as String?) ?? '',
    source: (json['source'] as String?) ?? '',
    status: (json['status'] as String?) ?? '',
    createdAt: switch (json['created_at']) {
      final String s => DateTime.parse(s).toUtc(),
      _ => DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    },
    undoable: json['undoable'] == true,
    summary: json['summary'] as String?,
    targetTable: json['target_table'] as String?,
  );

  /// The `agent_actions` row id (what `zad_agent_undo` takes).
  final String id;

  /// The tool that ran.
  final String toolName;

  /// Which door it came in by.
  final String source;

  /// `applied` or `undone`.
  final String status;

  /// When.
  final DateTime createdAt;

  /// The server's verdict: it will try to take this back.
  final bool undoable;

  /// Zad's own one-line account.
  final String? summary;

  /// The table written, so the right screen can look again after an undo.
  final String? targetTable;

  /// Whether it was already taken back.
  bool get isUndone => status == 'undone';

  /// The same row as the action log reads it, for the shared undo.
  AgentAction toAction() => AgentAction(
    id: id,
    toolName: toolName,
    source: source,
    status: status,
    createdAt: createdAt,
    targetTable: targetTable,
    resultSummary: summary,
  );
}

/// The view.
@immutable
class BrainWeek {
  /// Creates a view.
  const new({required this.learned, required this.decisions});

  /// Reads the RPC's answer. A refusal (`ok: false`) is an empty week.
  factory fromJson(Map<String, dynamic> json) => BrainWeek(
    learned: _items(json['learned']),
    decisions: _items(json['decisions']),
  );

  /// Nothing yet.
  static const BrainWeek empty = BrainWeek(
    learned: <BrainWeekItem>[],
    decisions: <BrainWeekItem>[],
  );

  /// What Zad learned, newest first.
  final List<BrainWeekItem> learned;

  /// Decisions taken, newest first.
  final List<BrainWeekItem> decisions;

  static List<BrainWeekItem> _items(Object? raw) => raw is List
      ? <BrainWeekItem>[
          for (final row in raw)
            if (row is Map)
              BrainWeekItem.fromJson(Map<String, dynamic>.from(row)),
        ]
      : const <BrainWeekItem>[];
}
