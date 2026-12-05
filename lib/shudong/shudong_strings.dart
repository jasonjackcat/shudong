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

  // "Check" link after the unverified devices notice in a chat.
  String get check => _zh ? '查看' : 'Check';

  // Shown when the server refuses a new friend (wumii_friend_limit.py).
  String friendLimitReached(int limit) => _zh
      ? '好友已達上限（$limit 位），無法再加新的好友或接受好友邀請。'
      : "You have reached the friend limit ($limit). You can't add or accept new friends.";

  // About page.
  String aboutTitle(String app) => _zh ? '關於 $app' : 'About $app';
  String get aboutTagline => _zh ? '輕量版聊天軟體' : 'A lightweight chat app';
  String aboutVersion(String version, String build) =>
      _zh ? '版本 $version（$build）' : 'Version $version ($build)';
  String get aboutPrivacySubtitle =>
      _zh ? '我們如何處理你的資料' : 'How we handle your data';
  String get aboutChangelogSubtitle =>
      _zh ? '每個版本改了什麼' : 'What changed in each version';
  String get termsTitle => _zh ? '使用條款' : 'Terms of use';
  String get aboutTermsSubtitle =>
      _zh ? '使用 Wumii 的規則' : 'The rules for using Wumii';
  String get aboutWebsiteTitle => _zh ? '官方網站' : 'Website';
  String recoveryKeyAutoSaved(String path) => _zh
      ? '✓ 已自動存一份到這支手機的「$path」，也存進了這支手機的安全儲存區。手機壞掉或遺失時這兩份都會不見，所以還是要另外備份。'
      : '✓ A copy was saved automatically to "$path" and to this phone\'s secure storage. Both are lost with the phone, so please keep another copy elsewhere.';
  String get forwardToWumiiChat =>
      _zh ? '轉發到 Wumii 聊天' : 'Forward to a Wumii chat';
  String get shareToOtherApps => _zh ? '分享到其他 App' : 'Share to other apps';
  String get keyBackupSubtitle => _zh
      ? '換手機或重裝 App 時，用復原密鑰找回以前的訊息'
      : 'Restore your old messages with your recovery key on a new device';
  String get aboutCreditsTitle => _zh ? '授權與致謝' : 'License & credits';
  String aboutCredits(String app, String source) => _zh
      ? '$app 以開源聊天 App FluffyChat 為基礎修改，依 GNU AGPL v3 或更新版本授權釋出。'
            '感謝原作者 Christian Kußowski 與所有 FluffyChat 貢獻者。\n\n'
            '原始碼：$source'
      : '$app is based on the open source chat app FluffyChat and is released '
            'under the GNU AGPL v3 or later. Thanks to the original author '
            'Christian Kußowski and all FluffyChat contributors.\n\n'
            'Source code: $source';
  String aboutFooter(String app) => _zh
      ? '$app・用心打造的輕量聊天 App'
      : '$app · a lightweight chat app made with care';
}
