// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:matrix/matrix.dart';

extension OtherPartyCanReceiveExtension on Room {
  bool get otherPartyCanReceiveMessages {
    if (!encrypted) return true;
    final users = getParticipants()
        .map((u) => u.id)
        .where((userId) => userId != client.userID)
        .toSet();
    if (users.isEmpty) return true;

    for (final userId in users) {
      if (client.userDeviceKeys[userId]?.deviceKeys.values.isNotEmpty == true) {
        return true;
      }
    }
    return false;
  }

  /// Wumii: like [otherPartyCanReceiveMessages], but waits for the device
  /// list first. Right after the app starts the list is still being read from
  /// the database, so the other side looked "not logged in" and a message
  /// shared from another app (LINE, Facebook, ...) was dropped the first time.
  Future<bool> waitOtherPartyCanReceiveMessages() async {
    if (otherPartyCanReceiveMessages) return true;
    try {
      await client.userDeviceKeysLoading;
    } catch (e, s) {
      Logs().w('Unable to load the device list', e, s);
    }
    if (otherPartyCanReceiveMessages) return true;
    // Still nothing: ask the server once before giving up.
    try {
      await client
          .updateUserDeviceKeys(
            additionalUsers: getParticipants()
                .map((u) => u.id)
                .where((userId) => userId != client.userID)
                .toSet(),
          )
          .timeout(const Duration(seconds: 10));
    } catch (e, s) {
      Logs().w('Unable to update the device list', e, s);
    }
    return otherPartyCanReceiveMessages;
  }
}

class OtherPartyCanNotReceiveMessages implements Exception {}
