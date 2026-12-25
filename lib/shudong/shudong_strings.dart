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

  /// Chat list preview of a call ring (the MSC4075 call notification).
  /// [isVideo] null when the ring does not say voice or video.
  String callPreview(bool? isVideo) => switch (isVideo) {
    true => _zh ? '📹 視訊通話' : '📹 Video call',
    false => _zh ? '📞 語音通話' : '📞 Voice call',
    null => _zh ? '📞 通話' : '📞 Call',
  };

  /// Asked before the chat's voice/video button starts a call.
  String callConfirmTitle(bool isVideo) =>
      isVideo ? (_zh ? '視訊通話' : 'Video call') : (_zh ? '語音通話' : 'Voice call');
  String callConfirmMessage(String name, bool isVideo) => isVideo
      ? (_zh ? '要和 $name 視訊通話嗎？' : 'Start a video call with $name?')
      : (_zh ? '要打電話給 $name 嗎？' : 'Start a voice call with $name?');
  String get callConfirmOk => _zh ? '撥打' : 'Call';

  String get cancel => _zh ? '取消' : 'Cancel';

  /// Chat folders (room tags).
  String get newFolder => _zh ? '新增資料夾' : 'New folder';
  String get folderChip => _zh ? '資料夾' : 'Folder';
  String get folderNameHint => _zh ? '例如：家人、工作' : 'e.g. Family, Work';
  String get folderChooseChats => _zh ? '選擇聊天室' : 'Choose chats';
  String get folderRename => _zh ? '重新命名' : 'Rename';
  String get folderDelete => _zh ? '刪除資料夾' : 'Delete folder';
  String folderDeleteConfirm(String name) => _zh
      ? '要刪除「$name」資料夾嗎？裡面的聊天室不會被刪除。'
      : 'Delete the folder "$name"? The chats in it are kept.';
  String folderPickTitle(String name) =>
      _zh ? '要放進「$name」的聊天室' : 'Chats in "$name"';
  String get folderNoChats => _zh ? '還沒有聊天室' : 'No chats yet';
  String folderDone(int n) => _zh ? '完成（$n）' : 'Done ($n)';
  String get folderLongPressHint =>
      _zh ? '長按資料夾可以編輯' : 'Long press a folder to edit it';

  /// File center: photos and files of all chats.
  String get fileCenter => _zh ? '檔案中心' : 'File center';
  String get fileCenterSubtitle =>
      _zh ? '所有聊天室的照片和檔案' : 'Photos and files from all chats';
  String get fileCenterPhotos => _zh ? '照片・影片' : 'Photos & videos';
  String get fileCenterFiles => _zh ? '檔案' : 'Files';
  String get fileCenterNotice => _zh
      ? '聊天裡的照片和檔案只保存 7 天，重要的請存到 Keep（VIP 有更大的空間）。'
      : 'Chat photos and files are kept for 7 days. Save important ones to Keep (VIP has more space).';
  String get fileCenterEmpty => _zh ? '還沒有照片或檔案' : 'No photos or files yet';
  String get fileCenterDownload => _zh ? '下載' : 'Download';
  String get fileCenterGoToChat => _zh ? '前往聊天室' : 'Go to chat';
  String get fileCenterExpired =>
      _zh ? '存不進去，檔案可能已經過期被刪除了' : 'Could not save, the file may have expired';

  // ---- Calendar ----
  String get calendar => _zh ? '行事曆' : 'Calendar';
  String get calendarSubtitle =>
      _zh ? '記下備忘，時間到提醒你' : 'Jot down memos and get reminded';
  String calendarToday(int n) => _zh ? '今天有 $n 件事' : '$n today';
  String get calendarTodayButton => _zh ? '今天' : 'Today';
  List<String> get weekdaysShort => _zh
      ? const ['日', '一', '二', '三', '四', '五', '六']
      : const ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
  String monthTitle(DateTime m) {
    const en = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return _zh ? '${m.year} 年 ${m.month} 月' : '${en[m.month - 1]} ${m.year}';
  }

  String dayTitle(DateTime d) {
    const zhWeek = ['一', '二', '三', '四', '五', '六', '日'];
    const enWeek = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return _zh
        ? '${d.month}月${d.day}日 星期${zhWeek[d.weekday - 1]}'
        : '${enWeek[d.weekday - 1]}, ${d.month}/${d.day}';
  }

  String memoCount(int n) => _zh ? '$n 件' : '$n';
  String get newMemo => _zh ? '新增備忘' : 'New memo';
  String get editMemo => _zh ? '編輯備忘' : 'Edit memo';
  String get memoTitleHint => _zh ? '要記什麼？' : 'What to remember?';
  String get memoNoteHint => _zh ? '補充說明（可不填）' : 'Note (optional)';
  String get memoDate => _zh ? '日期' : 'Date';
  String get memoAllDay => _zh ? '全天' : 'All day';
  String get memoTime => _zh ? '時間' : 'Time';
  String get memoRemind => _zh ? '提醒' : 'Reminder';
  String get memoColor => _zh ? '顏色' : 'Color';
  String get memoSave => _zh ? '儲存' : 'Save';
  String get memoDelete => _zh ? '刪除' : 'Delete';
  String get memoDeleteConfirm => _zh ? '要刪除這筆備忘嗎？' : 'Delete this memo?';
  String get memoTitleNeeded => _zh ? '請輸入備忘內容' : 'Enter something first';
  String get remindNone => _zh ? '不提醒' : 'None';
  String remindLabel(int minutes, bool allDay) => switch ((allDay, minutes)) {
    (true, 0) => _zh ? '當天 9:00' : 'That day 9:00',
    (true, _) => _zh ? '前一天 9:00' : 'Day before 9:00',
    (false, 0) => _zh ? '準時' : 'On time',
    (false, 10) => _zh ? '提前 10 分鐘' : '10 min before',
    (false, 60) => _zh ? '提前 1 小時' : '1 hour before',
    (false, _) => _zh ? '提前 1 天' : '1 day before',
  };
  String remindSummary(int minutes, bool allDay) => _zh
      ? '${remindLabel(minutes, allDay)}${allDay ? ' ' : ''}提醒'
      : 'Remind ${remindLabel(minutes, allDay).toLowerCase()}';
  String get remindPast => _zh
      ? '這個提醒時間已經過了，不會跳通知'
      : 'This reminder time has passed, no notification';
  String get remindWebOnly =>
      _zh ? '提醒通知會在你的 Android 手機上跳出' : 'Reminders pop up on your Android phone';
  String get exactAlarmTitle => _zh ? '讓提醒準時跳出' : 'Get reminders on time';
  String get exactAlarmMessage => _zh
      ? '請在下一個畫面打開「允許設定鬧鐘和提醒」，提醒才會準時跳出。\n\n不打開也可以，只是手機省電時，提醒可能會晚一點。'
      : 'On the next screen, turn on "Allow setting alarms and reminders" so reminders pop up on time.\n\nYou can skip this, but reminders may be late while the phone saves battery.';
  String get exactAlarmGo => _zh ? '去打開' : 'Turn on';
  String get exactAlarmLater => _zh ? '先不要' : 'Not now';
  String get calendarEmptyTitle =>
      _zh ? '把重要的日子交給我吧！' : 'Leave the important days to me!';
  String get calendarEmptySubtitle =>
      _zh ? '點日期，再按＋新增備忘和提醒' : 'Pick a day, then tap + to add a memo';
  String get calendarFirstMemo => _zh ? '新增第一筆備忘' : 'Add your first memo';
  String get calendarFreeDay =>
      _zh ? '這天還沒有安排，放輕鬆～' : 'Nothing planned, take it easy~';

  /// Pinning a message to the top of a chat, like LINE's 置頂.
  String get pinMessage => _zh ? '置頂' : 'Pin to top';
  String get unpinMessage => _zh ? '取消置頂' : 'Unpin';
  String get pinnedMessages => _zh ? '置頂訊息' : 'Pinned messages';
  String get confirmUnpin => _zh ? '要取消置頂這則訊息嗎？' : 'Unpin this message?';
  String get reportMessage => _zh ? '檢舉' : 'Report';

  /// LINE-style voice call screen.
  String get callDialing => _zh ? '正在撥號…' : 'Calling…';
  String get callConnecting => _zh ? '連線中…' : 'Connecting…';
  String get callEncrypted => _zh ? '端對端加密' : 'End-to-end encrypted';
  String get callMute => _zh ? '靜音' : 'Mute';
  String get callSpeaker => _zh ? '擴音' : 'Speaker';
  String get callVideo => _zh ? '視訊' : 'Video';
  String get callEnd => _zh ? '結束' : 'End';
  String get callMinimize => _zh ? '縮小' : 'Minimize';

  /// Call record in a chat, see WumiiCallRecord.
  String get callRecordYou => _zh ? '你' : 'You';
  String callRecord(String who, bool? isVideo) => switch (isVideo) {
    true => _zh ? '$who 撥打了視訊通話' : '$who started a video call',
    false => _zh ? '$who 撥打了語音通話' : '$who started a voice call',
    null => _zh ? '$who 撥打了通話' : '$who started a call',
  };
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
  String themeName(Uri theme) => switch (theme.path) {
    'round' => _zh ? 'Wumii 圓滾滾' : 'Wumii Round Friends',
    'bubble' => _zh ? 'Wumii 對話泡泡' : 'Wumii Chat Bubbles',
    _ => wumiiStarryTheme,
  };
  String themeSubtitle(Uri theme) => switch (theme.path) {
    'round' =>
      _zh
          ? '圓滾滾的小夥伴，薄荷綠和粉紅色的對話泡泡'
          : 'Round little friends, mint and pink bubbles',
    'bubble' =>
      _zh
          ? '對話泡泡小夥伴，淡紫和鵝黃色的對話泡泡'
          : 'Chat bubble friends, lavender and lemon bubbles',
    _ => wumiiStarryThemeSubtitle,
  };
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
  String get forwardAsPictures => _zh ? '轉成圖片後轉發' : 'Forward as pictures';
  String picturesReady(int count) =>
      _zh ? '已做好 $count 張圖片，要傳到哪裡？' : '$count pictures ready. Send to:';
  String get selectBetween =>
      _zh ? '選取中間的所有訊息' : 'Select all messages in between';

  /// Number matching when verifying your own devices.
  String get numberMatchShowTitle =>
      _zh ? '在另一台裝置選出這個數字' : 'Pick this number on your other device';
  String get numberMatchShowHint => _zh
      ? '你另一台已登入的 Wumii 會跳出 3 個數字，選出跟這裡一樣的那個就完成驗證。'
      : 'Your other signed-in Wumii will show 3 numbers. Pick the one shown here to finish.';
  String get numberMatchPickTitle =>
      _zh ? '有裝置要登入你的帳號' : 'A device wants to sign in';
  String get numberMatchPickHint => _zh
      ? '請選出新裝置畫面上顯示的數字。如果不是你本人在登入，請按「都不是」。'
      : 'Pick the number shown on the new device. If this is not you, tap "None of these".';
  String get numberMatchNone => _zh ? '都不是' : 'None of these';
  String get numberMatchUseEmoji =>
      _zh ? '對方顯示的是表情符號？改用表情符號比對' : 'Seeing emoji instead? Compare emoji';
  // Keep
  String get keepTitle => 'Keep';
  String keepUsed(String used, String limit, String plan) => _zh
      ? '已用 $used／$limit（$plan）。存進來的東西會一直保留。'
      : '$used of $limit used ($plan). Things here are kept forever.';
  String get saveToKeep => _zh ? '存到 Keep' : 'Save to Keep';
  String savedToKeep(int n) => _zh ? '已存到 Keep（$n 則）' : 'Saved $n to Keep';
  String get keepFull => _zh
      ? 'Keep 容量已滿，請先刪除一些舊的東西'
      : 'Keep is full. Delete some old items first.';
  String get keepTooLarge =>
      _zh ? '檔案太大，Keep 單一檔案最大 50 MB' : 'File too large (max 50 MB)';
  String get keepSaveFailed => _zh ? '存到 Keep 失敗' : 'Could not save to Keep';
  String get callNoAnswer => _zh ? '對方沒有接聽' : 'No answer';
  String get keepFileFailed =>
      _zh ? '讀取 Keep 檔案失敗' : 'Could not load this file';
  String get vipTitle => _zh ? '方案與升級' : 'Plan & upgrade';
  String vipCurrent(String plan) => _zh ? '目前方案：$plan' : 'Current plan: $plan';
  String vipOffer(String name, String? daily, String keep) => _zh
      ? '$name：${daily != null ? '每日流量 $daily、' : ''}Keep 容量 $keep'
      : '$name: ${daily != null ? '$daily upload per day, ' : ''}$keep Keep storage';
  String vipDaily(String v) => _zh ? '每日流量 $v' : '$v upload per day';
  String vipKeep(String v) => _zh ? 'Keep 容量 $v' : '$v Keep storage';
  String vipUntil(String v) => _zh ? '有效到 $v' : 'Valid until $v';
  String get vipWhat => _zh ? 'VIP 有什麼？' : 'What does VIP give?';
  String get vipWhatBody => _zh
      ? '每天可以傳更多照片、影片和檔案，Keep 也有更大的容量。其他功能大家都一樣，VIP 一樣會看到廣告。'
      : 'More photos, videos and files per day, and more Keep storage. Everything else is the same for everyone; VIP still shows ads.';
  String vipBuy(String price) =>
      _zh ? '訂閱 VIP（每月 $price）' : 'Subscribe to VIP ($price / month)';
  String get vipRestore => _zh ? '恢復購買' : 'Restore purchase';
  String get vipAndroidOnly => _zh
      ? '目前只能在 Android App 裡升級。'
      : 'Upgrading is only available in the Android app for now.';
  String get vipNotYet => _zh ? '付費方案即將推出。' : 'Paid plans are coming soon.';
  String get vipNoProducts => _zh
      ? '暫時無法取得方案價格，請確認這支手機有 Google Play，稍後再試。'
      : 'Could not load prices. Make sure Google Play is available and try again later.';
  String get vipPending => _zh
      ? '付款處理中，完成後會自動升級。'
      : 'Payment pending. You will be upgraded when it completes.';
  String get vipThanks =>
      _zh ? '感謝支持！方案已經更新。' : 'Thank you! Your plan has been updated.';
  String get vipBuyFailed => _zh
      ? '付款沒有完成，請再試一次。'
      : 'The payment did not go through. Please try again.';
  String get vipVerifyFailed => _zh
      ? '付款完成了，但伺服器暫時無法確認。請稍後按「恢復購買」。'
      : 'Payment done, but the server could not confirm it yet. Tap "Restore purchase" later.';
  String get vipInUse => _zh
      ? '這筆訂閱已經用在另一個 Wumii 帳號。'
      : 'This subscription is already used by another Wumii account.';
  String get vipFinePrint => _zh
      ? '訂閱由 Google Play 收費，每月自動續訂，可以隨時在 Google Play 的「付款和訂閱」取消，取消後用到這一期結束。'
      : 'Billed by Google Play and renews monthly. Cancel any time in Google Play under Payments & subscriptions; you keep VIP until the end of the period.';
  String get keepAll => _zh ? '全部' : 'All';
  String get keepPhotos => _zh ? '照片' : 'Photos';
  String get keepLinks => _zh ? '連結' : 'Links';
  String get keepFiles => _zh ? '檔案' : 'Files';
  String get keepTexts => _zh ? '文字' : 'Text';
  String get keepSearch => _zh ? '搜尋 Keep' : 'Search Keep';
  String keepCapacity(String used, String limit) =>
      _zh ? '已用 $used／$limit' : '$used of $limit used';
  String get keepNewNote => _zh ? '新增筆記' : 'New note';
  String get keepNoteHint => _zh ? '寫點什麼…' : 'Write something…';
  String get keepSave => _zh ? '儲存' : 'Save';
  String get keepEdit => _zh ? '編輯' : 'Edit';
  String get keepPin => _zh ? '釘選' : 'Pin';
  String get keepUnpin => _zh ? '取消釘選' : 'Unpin';
  String get keepAddToCollection => _zh ? '加到收藏夾' : 'Add to collection';
  String get keepNewCollection => _zh ? '新增收藏夾' : 'New collection';
  String get keepCollectionName => _zh ? '收藏夾名稱' : 'Collection name';
  String get keepRename => _zh ? '重新命名' : 'Rename';
  String get keepDeleteCollection => _zh ? '刪除收藏夾' : 'Delete collection';
  String get keepDeleteCollectionMessage => _zh
      ? '只會刪除收藏夾，裡面的東西還會留在 Keep。'
      : 'Only the collection is removed; its items stay in Keep.';
  String get keepForward => _zh ? '轉傳到聊天' : 'Forward to a chat';
  String get keepShare => _zh ? '分享到其他 App' : 'Share to other apps';
  String get keepDelete => _zh ? '刪除' : 'Delete';
  String get keepDeleteTitle => _zh ? '從 Keep 刪除？' : 'Delete from Keep?';
  String get keepDeleteMessage => _zh
      ? '刪除後無法復原，照片和檔案會從伺服器刪除並釋放容量。'
      : 'This can\'t be undone. Photos and files are removed and the space is freed.';
  String get keepCancel => _zh ? '取消' : 'Cancel';
  String get keepOk => _zh ? '確定' : 'OK';
  String get keepEmpty => _zh
      ? '這裡還沒有東西。\n在聊天室選取訊息後按「存到 Keep」，或按右下角新增筆記。'
      : 'Nothing here yet.\nSelect messages in a chat and tap "Save to Keep", or write a note.';
  String get keepSticker => _zh ? '貼圖' : 'Sticker';
  String keepFromLabel(String from) => _zh ? '來自 $from' : 'From $from';
  String get keepOpenFailed => _zh ? '打不開 Keep' : 'Could not open Keep';

  String get usageTitle => _zh ? '今日流量' : 'Today\'s usage';
  String usageUsed(String used, String limit) =>
      _zh ? '已用 $used／$limit' : '$used of $limit used';
  String usageUsedNoLimit(String used) => _zh ? '已用 $used' : '$used used';
  String get usageNote => _zh
      ? '圖片、檔案、語音訊息會計入，文字訊息不算。以最近 24 小時計算。'
      : 'Photos, files and voice messages count; text doesn\'t. Counted over the last 24 hours.';
  String usageFull(String time) => _zh
      ? '今日流量已用完，$time 起會陸續恢復。文字訊息照常可以傳。'
      : 'Limit reached. Space frees up from $time. You can still send text.';
  String get backupStatusTitle => _zh ? '訊息備份' : 'Message backup';
  String get backupStatusOk => _zh
      ? '正常。換手機時，用其他已登入的裝置驗證，就能找回以前的訊息'
      : 'Working. On a new phone, verify it with another signed-in device to get your old messages back';
  String get backupStatusMissing => _zh
      ? '這台裝置還沒接上備份，點這裡設定'
      : 'This device isn\'t connected to the backup yet. Tap to set it up';
  String get resetRecoveryKeyTitle => _zh ? '重設恢復金鑰' : 'Reset recovery key';
  String get resetRecoveryKeySubtitle => _zh
      ? '只有在所有裝置都不見、又沒有復原密鑰時才需要'
      : 'Only needed if all your devices are gone and you have no recovery key';
  String get resetRecoveryKeyWarning => _zh
      ? '重設會重新建立你整個帳號的加密身分，所有裝置都會受影響：\n\n'
            '・以前的復原密鑰全部失效\n'
            '・你其他的裝置會變成「未驗證」，要重新驗證\n'
            '・朋友可能會看到你的帳號有安全性變更\n'
            '・換手機時，以前的訊息可能找不回來\n\n'
            '如果你還有其他已登入的裝置，請改用那台來驗證，不要重設。'
      : 'This recreates the encryption identity of your whole account and affects every device:\n\n'
            '- Your old recovery key stops working\n'
            '- Your other devices become unverified and need verifying again\n'
            '- Friends may see a security change on your account\n'
            '- Old messages may not come back on a new phone\n\n'
            'If you still have another signed-in device, verify with it instead of resetting.';
  String get resetRecoveryKeyConfirm => _zh ? '我了解，重設' : 'I understand, reset';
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
