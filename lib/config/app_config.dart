// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui';

abstract class AppConfig {
  static const Color primaryColor = Color(0xFFB8452F);

  static const Color chatColor = primaryColor;
  static const double messageFontSize = 16.0;
  static const bool allowOtherHomeservers = true;
  static const bool enableRegistration = true;
  static const bool hideTypingUsernames = false;

  static const String inviteLinkPrefix = 'https://matrix.to/#/';
  static const String deepLinkPrefix = 'im.fluffychat://chat/';
  static const String schemePrefix = 'matrix:';
  static const String pushNotificationsChannelId = 'fluffychat_push';
  static const String pushNotificationsAppId = 'com.jasonjackcat.wumii';
  static const double borderRadius = 18.0;
  static const double spaceBorderRadius = 11.0;
  static const double columnWidth = 360.0;

  static const String enablePushTutorial =
      'https://github.com/jasonjackcat/shudong#readme';
  static const String encryptionTutorial =
      'https://github.com/jasonjackcat/shudong#readme';
  static const String howDoIGetStickersTutorial =
      'https://github.com/jasonjackcat/shudong#readme';
  static const String appId = 'com.jasonjackcat.wumii';
  static const String appOpenUrlScheme = 'im.fluffychat';
  // Wumii: must be wumii.app reversed (client_uri host), or the account
  // service (MAS) rejects the app's login registration.
  static const String appSsoUrlScheme = 'app.wumii';
  // Identifies the notification activation callback on Windows. Never change!
  static const String windowsNotificationGuid =
      '4894dfda-c70a-4ebc-b139-acae55f3988d';

  // Wumii's official website (served by Caddy on the homeserver domain).
  static const String websiteUrl = 'https://wumii.app';
  static const String sourceCodeUrl = 'https://github.com/jasonjackcat/shudong';
  static const String supportUrl =
      'https://github.com/jasonjackcat/shudong/issues';
  static const String changelogUrl =
      'https://github.com/jasonjackcat/shudong/releases';
  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/jasonjackcat/shudong/releases/latest';
  static const String helpUrl =
      'https://github.com/jasonjackcat/shudong#readme';

  static const Set<String> defaultReactions = {'👍', '❤️', '😂', '😮', '😢'};

  static final Uri newIssueUrl = Uri(
    scheme: 'https',
    host: 'github.com',
    path: '/jasonjackcat/shudong/issues/new',
  );

  static final Uri homeserverList = Uri(
    scheme: 'https',
    host: 'raw.githubusercontent.com',
    path: 'krille-chan/fluffychat/refs/heads/main/recommended_homeservers.json',
  );

  static final Uri crashReportEndpoint = Uri(
    scheme: 'https',
    host: 'crash.fluffy.chat',
  );

  static const String mainIsolatePortName = 'main_isolate';
  static const String pushIsolatePortName = 'push_isolate';
  static const String pushHelperCrashReportKey = 'push_helper_crash_report';

  static const String vodozemacVersion = '0.10.0';
}
