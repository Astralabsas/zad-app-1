/// How many family-chat messages are new to this person: the incoming ones
/// written after the last time they had the chat open.
///
/// The server keeps read receipts for the sender's messages only, so this is
/// counted on the phone: a `last_read_at` per (person, family chat), kept in
/// the device box (it survives sign-out; the key holds the person). A chat
/// never seen before starts at "now", so the old history is not announced as
/// new. Moving this to the server later changes this file only.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderFamily;
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family_life.dart';

String _key(String userId, String familyId) =>
    'family_chat_read_at:$userId:$familyId';

/// The last-read times of the chats, by key. The state is an in-memory mirror
/// of the device box so a read re-draws the badge at once.
class FamilyChatReadController extends Notifier<Map<String, DateTime>> {
  @override
  Map<String, DateTime> build() => const <String, DateTime>{};

  DateTime? _stored(String key) {
    if (state[key] case final DateTime t) return t;
    final raw = ref.read(localStoreProvider).device.get(key);
    return raw == null ? null : DateTime.tryParse(raw)?.toUtc();
  }

  /// When [userId] last had [familyId]'s chat open, or null if never seen.
  DateTime? lastRead(String userId, String familyId) =>
      _stored(_key(userId, familyId));

  /// Records a read at [at] (never moves backwards).
  Future<void> markRead(String userId, String familyId, DateTime at) async {
    final key = _key(userId, familyId);
    final when = at.toUtc();
    final old = _stored(key);
    if (old != null && !when.isAfter(old)) return;
    state = <String, DateTime>{...state, key: when};
    await ref.read(localStoreProvider).device.put(key, when.toIso8601String());
  }

  /// First sight of a chat: its history counts as read.
  Future<void> ensureBaseline(String userId, String familyId) async {
    if (_stored(_key(userId, familyId)) != null) return;
    await markRead(userId, familyId, ref.read(nowProvider)());
  }
}

/// The last-read times.
final NotifierProvider<FamilyChatReadController, Map<String, DateTime>>
familyChatReadProvider =
    NotifierProvider<FamilyChatReadController, Map<String, DateTime>>(
      FamilyChatReadController.new,
    );

/// Counts the messages in [messages] that [me] has not seen: written by
/// someone else after [lastRead]. A message with no time is not counted.
int unreadFamilyMessages({
  required List<FamilyMessage> messages,
  required String me,
  required DateTime? lastRead,
}) {
  if (lastRead == null) return 0;
  var n = 0;
  for (final m in messages) {
    final at = m.createdAt;
    if (m.senderId == me || at == null) continue;
    if (at.toUtc().isAfter(lastRead)) n++;
  }
  return n;
}

/// The unread count for a person in a family's chat.
final ProviderFamily<int, ({String me, String familyId})>
familyChatUnreadProvider = Provider.autoDispose
    .family<int, ({String me, String familyId})>((ref, who) {
      ref.watch(familyChatReadProvider);
      final messages = ref.watch(
        familyLifeControllerProvider.select((v) => v.messages),
      );
      return unreadFamilyMessages(
        messages: messages,
        me: who.me,
        lastRead: ref
            .read(familyChatReadProvider.notifier)
            .lastRead(who.me, who.familyId),
      );
    });
