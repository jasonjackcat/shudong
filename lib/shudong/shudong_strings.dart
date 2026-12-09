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

  // Built-in chat themes on the appearance settings page.
  String get chatThemes => _zh ? '聊天主題' : 'Chat themes';
  String get wumiiStarryTheme => _zh ? 'Wumii 星夜' : 'Wumii Starry Night';
  String get wumiiStarryThemeSubtitle => _zh
      ? '紫色極光背景，深色、淺色模式都好閱讀'
      : 'Purple aurora background, easy to read in dark and light mode';
  // Browser notifications (web version).
  String get webNotificationsTitle => _zh ? '網頁通知' : 'Browser notifications';
  String get webNotificationsBanner => _zh
      ? '開啟通知，有新訊息時會提醒你，網頁關掉也收得到。'
      : 'Turn on notifications to hear about new messages, even when Wumii is closed.';
  String get webNotificationsOn => _zh
      ? '已開啟。有新訊息會通知你，網頁關掉也收得到。'
      : 'On. You get notified about new messages, even when Wumii is closed.';
  String get webNotificationsBlocked => _zh
      ? '瀏覽器封鎖了 wumii.app 的通知，請到瀏覽器的網站設定改成「允許」。'
      : 'Your browser blocks notifications from wumii.app. Allow them in the site settings of your browser.';
  String get webNotificationsUnsupported => _zh
      ? '這個瀏覽器不能顯示通知。iPhone（iOS 16.4 以上）請在 Safari 按「分享 → 加入主畫面」，從主畫面的 Wumii 開啟後再開通知。'
      : 'This browser cannot show notifications. On iPhone (iOS 16.4 or later), tap Share → Add to Home Screen in Safari, open Wumii from the home screen, then turn them on.';
  String get turnOnNotifications => _zh ? '開啟通知' : 'Turn on';
  String get notNow => _zh ? '以後再說' : 'Not now';
  // Pictures the server has deleted (kept 7 days).
  String get imageExpired => _zh ? '圖片已過期' : 'Picture expired';
  String get videoExpired => _zh ? '影片已過期' : 'Video expired';
  String get fileExpired => _zh ? '檔案已過期' : 'File expired';
  String get voiceExpired => _zh ? '錄音已過期' : 'Voice message expired';
  String get mediaExpiredMessage => _zh
      ? '已過期：伺服器只保留 7 天，這個檔案已經刪除了。'
      : 'Expired: the server keeps files for 7 days and this one was deleted.';
  String get mediaExpiredHint =>
      _zh ? '伺服器只保留 7 天' : 'The server keeps files for 7 days';
  String get applyTheme => _zh ? '套用' : 'Apply';
  String get themeInUse => _zh ? '使用中' : 'In use';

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

  // Contact cards (contact_card.dart).
  String get contactCard => _zh ? '名片' : 'Contact card';
  String get shareContactCard => _zh ? '分享名片' : 'Share contact';
  String shareContactCardTitle(String name) =>
      _zh ? '分享「$name」的名片' : 'Share $name\'s contact card';
  String get shareContactToChat => _zh ? '傳到 Wumii 聊天' : 'Send to a Wumii chat';
  String get shareContactToOtherApps =>
      _zh ? '分享到其他 App' : 'Share to other apps';
  String get copyContactLink => _zh ? '複製名片連結' : 'Copy contact link';
  String get addFriendOrMessage => _zh ? '加好友／傳訊息' : 'Add friend / message';
  String get viewContactCard => _zh ? '查看' : 'View';
  String contactCardMessage(String name, String userId, String link) =>
      _zh ? '【名片】$name（$userId）\n$link' : '[Contact] $name ($userId)\n$link';
  String contactShareText(String name, String link) =>
      _zh ? '在 Wumii 加「$name」為好友：$link' : 'Add $name on Wumii: $link';
}
