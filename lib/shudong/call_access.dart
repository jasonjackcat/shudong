// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:fluffychat/utils/matrix_live_kit_calls/matrix_live_kit_call.dart';
import 'package:matrix/matrix.dart';

/// Wumii: asks our call server whether this user may start calls.
///
/// The server decides (calls switched off, VIP only, or everyone), so the
/// app only shows the call button when the answer is yes. Anyone can still
/// answer a call they receive from a VIP member.
abstract class WumiiCallAccess {
  static ({String roomId, MatrixRtcCallIntent intent})? _directStart;

  /// Wumii: the chat's voice/video buttons call right away (like LINE),
  /// without the camera preview screen. The call page picks this up once.
  static void requestDirectStart(String roomId, MatrixRtcCallIntent intent) =>
      _directStart = (roomId: roomId, intent: intent);

  static MatrixRtcCallIntent? takeDirectStart(String roomId) {
    final start = _directStart;
    _directStart = null;
    return start?.roomId == roomId ? start?.intent : null;
  }

  static const Duration _cacheTime = Duration(minutes: 5);
  static final Map<String, ({DateTime at, bool allowed})> _cache = {};

  static Future<bool> canStartCalls(Client client) async {
    final userId = client.userID;
    if (userId == null) return false;
    final cached = _cache[userId];
    if (cached != null && DateTime.now().difference(cached.at) < _cacheTime) {
      return cached.allowed;
    }

    var allowed = false;
    try {
      final urls = await client.getLiveKitServiceUrls();
      if (urls.isNotEmpty) {
        final openId = await client.requestOpenIdToken(userId, {});
        for (final url in urls) {
          try {
            final response = await client.httpClient.post(
              Uri.parse('${url.replaceAll(RegExp(r'/+$'), '')}/wumii/can-call'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'openid_token': openId.toJson()}),
            );
            if (response.statusCode != 200) continue;
            final json = jsonDecode(utf8.decode(response.bodyBytes));
            allowed = json is Map && json['can_call'] == true;
            break;
          } catch (e) {
            Logs().d('Wumii: unable to ask $url about calls', e);
          }
        }
      }
    } catch (e) {
      Logs().d('Wumii: unable to check call access', e);
    }
    _cache[userId] = (at: DateTime.now(), allowed: allowed);
    return allowed;
  }
}
