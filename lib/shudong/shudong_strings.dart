// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

/// Small set of strings used only by Wumii's own screens. Kept outside the
/// ARB files so upstream translation merges stay simple.
class ShudongStrings {
  final bool _zh;

  ShudongStrings._(this._zh);

  static ShudongStrings of(BuildContext context) =>
      ShudongStrings._(Localizations.localeOf(context).languageCode == 'zh');

  String get friendsTab => _zh ? '好友' : 'Friends';
  String get chatsTab => _zh ? '聊天' : 'Chats';
  String get settingsTab => _zh ? '設定' : 'Settings';
  String get addFriend => _zh ? '加好友' : 'Add friend';
  String get newGroup => _zh ? '建立群組' : 'New group';
  String get friends => _zh ? '好友' : 'Friends';
  String get groups => _zh ? '群組' : 'Groups';
  String get invites => _zh ? '邀請' : 'Invitations';
  String members(int n) => _zh ? '$n 位成員' : '$n members';
  String get noFriendsYet =>
      _zh ? '還沒有好友，點右上角加好友吧！' : 'No friends yet. Tap + to add one!';

  // Sample chat bubbles on the appearance settings page.
  String get previewSentMessage => _zh
      ? '今天晚上一起吃飯嗎？我知道一家新開的拉麵店，聽說很好吃！'
      : 'Dinner tonight? I found a new ramen place that is supposed to be great!';
  String get previewReceivedMessage => _zh ? '好啊，幾點見？' : 'Sure, what time?';
}
