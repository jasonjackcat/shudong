// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:matrix/matrix.dart';

/// Block / unblock without waiting for the SDK's full cache reset.
///
/// The SDK's ignoreUser/unignoreUser save the list and then await
/// clearCache(), which stops sync and wipes the local database. On the web
/// that never finished, so the loading dialog spun forever even though the
/// list was already saved. Here we only save the list (the server applies it
/// right away), and on mobile reset the cache in the background.
///
/// Blocking no longer leaves the direct chat, so unblocking shows it again.
class WumiiBlock {
  static Future<void> _save(Client client, Iterable<String> users) =>
      client.setAccountData(client.userID!, 'm.ignored_user_list', {
        'ignored_users': {for (final u in users) u: <String, Object?>{}},
      });

  static void _refresh(Client client) {
    if (kIsWeb) return;
    unawaited(
      client.clearCache().catchError(
        (Object e, StackTrace s) => Logs().w('clearCache after block', e, s),
      ),
    );
  }

  static Future<void> block(Client client, String userId) async {
    if (!userId.isValidMatrixIdStrict()) {
      throw Exception('$userId is not a valid mxid!');
    }
    // Decline their pending invites, but keep the direct chat (like LINE):
    // the server already hides everything they send while they're blocked,
    // and unblocking brings the same chat back.
    for (final room in client.rooms.toList()) {
      final isInviteFromUser =
          room.membership == Membership.invite &&
          room.getState(EventTypes.RoomMember, client.userID!)?.senderId ==
              userId;
      if (isInviteFromUser) {
        try {
          await room.leave();
        } catch (e, s) {
          Logs().w('Unable to decline invite from blocked user $userId', e, s);
        }
      }
    }
    await _save(client, {...client.ignoredUsers, userId});
    _refresh(client);
  }

  static Future<void> unblock(Client client, String userId) async {
    await _save(client, client.ignoredUsers.where((u) => u != userId));
    await _restoreChat(client, userId);
    _refresh(client);
  }

  /// Older versions left the direct chat when blocking. Bring it back: rejoin
  /// the old room if the server lets us, otherwise start a new direct chat.
  static Future<void> _restoreChat(Client client, String userId) async {
    if (client.getDirectChatFromUserId(userId) != null) return;
    final old = client.directChats[userId] ?? const <String>[];
    for (final id in old.reversed) {
      try {
        await client.joinRoomById(id);
        return;
      } catch (e) {
        Logs().v('Could not rejoin old direct chat $id', e);
      }
    }
    try {
      await client.startDirectChat(userId);
    } catch (e, s) {
      Logs().w('Could not restart direct chat with $userId', e, s);
    }
  }
}
