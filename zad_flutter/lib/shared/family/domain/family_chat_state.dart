/// What the chat shows besides its messages: who was seen when, who is typing,
/// and how far each of my messages got. All of it is the server's answer
/// (`zad_family_chat_state`), already filtered by the visibility matrix — a
/// child's presence and typing reach only their guardians, an adult's
/// last-seen only with their consent. A member the server left out (or sent
/// null) is simply not shown; the screen never guesses «offline».
library;

import 'package:flutter/foundation.dart';

/// How far one of my messages got, WhatsApp's ticks.
enum ReceiptTicks {
  /// Sent: one grey tick.
  sent,

  /// Reached at least one member: two grey ticks.
  delivered,

  /// Every visible recipient read it: two accent ticks.
  read,
}

/// One member's receipt on one of my messages.
@immutable
class MessageReader {
  /// Creates a reader.
  const new({required this.memberId, this.readAt});

  /// Reads one entry of `readers`.
  factory fromJson(Map<String, dynamic> json) => MessageReader(
    memberId: (json['member_id'] as String?) ?? '',
    readAt: DateTime.tryParse((json['read_at'] as String?) ?? ''),
  );

  /// The `family_members` row id.
  final String memberId;

  /// When they read it; null = delivered, not yet read.
  final DateTime? readAt;
}

/// The delivery of one message of mine.
@immutable
class MessageReceipt {
  /// Creates a receipt.
  const new({
    this.recipients = 0,
    this.delivered = 0,
    this.read = 0,
    this.readers = const <MessageReader>[],
  });

  /// Reads one value of `receipts`.
  factory fromJson(Map<String, dynamic> json) => MessageReceipt(
    recipients: (json['recipients'] as num?)?.toInt() ?? 0,
    delivered: (json['delivered'] as num?)?.toInt() ?? 0,
    read: (json['read'] as num?)?.toInt() ?? 0,
    readers: <MessageReader>[
      for (final r in _list(json['readers']))
        if (r is Map) MessageReader.fromJson(Map<String, dynamic>.from(r)),
    ],
  );

  /// Members who could see the message (the server's count, after the
  /// child rule).
  final int recipients;

  /// How many have it.
  final int delivered;

  /// How many opened the chat on it.
  final int read;

  /// Per member.
  final List<MessageReader> readers;

  /// The ticks: read only when everyone who can see it read it.
  ReceiptTicks get ticks {
    if (recipients > 0 && read >= recipients) return ReceiptTicks.read;
    if (delivered > 0) return ReceiptTicks.delivered;
    return ReceiptTicks.sent;
  }
}

/// The chat's side channel, as of the last poll.
@immutable
class FamilyChatState {
  /// Creates a state.
  const new({
    this.lastSeen = const <String, DateTime?>{},
    this.typing = const <String>{},
    this.receipts = const <String, MessageReceipt>{},
  });

  /// Reads the answer of `zad_family_chat_state`.
  factory fromJson(Map<String, dynamic> json) => FamilyChatState(
    lastSeen: <String, DateTime?>{
      for (final p in _list(json['presence']))
        if (p is Map && p['member_id'] is String)
          p['member_id'] as String: DateTime.tryParse(
            (p['last_seen_at'] as String?) ?? '',
          ),
    },
    typing: <String>{
      for (final t in _list(json['typing']))
        if (t is String) t,
    },
    receipts: <String, MessageReceipt>{
      for (final e
          in (json['receipts'] is Map
                  ? json['receipts'] as Map
                  : const <String, dynamic>{})
              .entries)
        if (e.value is Map)
          e.key as String: MessageReceipt.fromJson(
            Map<String, dynamic>.from(e.value as Map),
          ),
    },
  );

  /// Last seen by `family_members.id`; a null value = the server hides it.
  final Map<String, DateTime?> lastSeen;

  /// `family_members.id` of whoever is typing now.
  final Set<String> typing;

  /// My messages' delivery, by message id.
  final Map<String, MessageReceipt> receipts;
}

/// A file attached to a message: the private storage path and what to show.
@immutable
class ChatAttachment {
  /// Creates an attachment.
  const new({
    required this.path,
    required this.name,
    required this.mime,
    required this.size,
  });

  /// Reads a message's metadata; null when it is not a usable attachment.
  static ChatAttachment? fromMeta(Map<String, dynamic> meta) {
    final path = meta['path'];
    final name = meta['name'];
    if (path is! String || path.isEmpty || name is! String || name.isEmpty) {
      return null;
    }
    return ChatAttachment(
      path: path,
      name: name,
      mime: (meta['mime'] as String?) ?? '',
      size: (meta['size'] as num?)?.toInt() ?? 0,
    );
  }

  /// `<family_id>/<user_id>/<file>` in the `family-chat` bucket.
  final String path;

  /// The file name shown.
  final String name;

  /// The content type.
  final String mime;

  /// Bytes.
  final int size;

  /// The server's cap: `family-chat` bucket and the message trigger.
  static const int maxBytes = 10 * 1024 * 1024;
}

List<dynamic> _list(Object? v) => v is List ? v : const <dynamic>[];
