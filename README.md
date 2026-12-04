<!--
SPDX-FileCopyrightText: 2019-Present Christian Kußowski
SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat

SPDX-License-Identifier: AGPL-3.0-or-later
-->

<img src="assets/logo/mini/logo_mini.png" width="96" alt="Wumii">

# Wumii

**輕量版聊天軟體** ・ 官網：[wumii.app](https://wumii.app)

Wumii 是一款開源的輕量聊天 App，使用 [Matrix](https://matrix.org) 通訊協定，訊息端對端加密，伺服器由 Wumii 團隊營運。
沒有分析追蹤。基本聊天功能免費，未來可能推出 VIP 等付費加值服務；依照 AGPL 授權，原始碼會持續公開在這個儲存庫。

## 功能

- 💬 一對一聊天、群組聊天、加好友
- 📷 傳送照片、影片、檔案和語音訊息
- 🔒 端對端加密，只有聊天的人看得到內容
- 😺 自訂貼圖和表情符號（支援透明背景與動圖）
- 🔔 推播通知
- 👥 好友上限：一般帳號 100 位，VIP 500 位
- 🇹🇼 全繁體中文介面

## 加入方式

Wumii 目前採**邀請制**，提供 Android 版。請向已經在使用的朋友索取安裝檔和邀請碼，註冊時需要可以收信的電子郵件。

## 隱私與條款

- [隱私說明](PRIVACY.md)
- [使用條款](TERMS.md)
- [變更日誌](WUMII_CHANGELOG.md)

App 裡「設定 → 關於」顯示的也是這幾份文件。

## 與 FluffyChat 的差異

Wumii 是 [FluffyChat](https://github.com/krille-chan/fluffychat) 的分支（fork），主要差異：

- 名稱、圖示與配色（暖橘色主題）
- 手機上的「好友／聊天／設定」分頁與好友頁
- 介面中文一律使用繁體中文（台灣用語）
- 登入與註冊改用 Wumii 伺服器的 Matrix Authentication Service（信箱認證碼＋邀請碼）
- 推播通知改用自己的推播閘道（Sygnal）＋ Firebase Cloud Messaging
- 好友上限（一般帳號 100 位，VIP 500 位），由伺服器端控管
- 自己的「關於」頁、隱私說明、使用條款與變更日誌

## 開發

需要 [Flutter](https://flutter.dev) 與 [Rust](https://www.rust-lang.org/tools/install)。

```sh
git clone https://github.com/jasonjackcat/shudong.git
cd shudong
flutter run
```

建置 Android 正式版：

```sh
flutter build apk --release --split-per-abi
```

正式版的簽名金鑰不在這個儲存庫裡（`android/key.properties` 不會進 git）。

## 授權與致謝

Wumii 依照 **GNU AGPL v3 或更新版本** 授權釋出，詳見 [LICENSE](LICENSE)。

- 原作者 Christian Kußowski 與所有 FluffyChat 貢獻者
- Fabiyamada：FluffyChat 原本的 Logo 與橫幅設計
- [Matrix.org Foundation](https://matrix.org)：通訊協定，以及表情符號驗證用的 [emoji 翻譯](https://github.com/matrix-org/matrix-spec/blob/main/data-definitions/sas-emoji.json)（Apache 2.0）
- FluffyChat 的翻譯者與測試者，以及 MTRNord、Sorunome、Advocatux
