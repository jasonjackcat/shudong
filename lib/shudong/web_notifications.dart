// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/shudong/web_push.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';
import 'package:universal_html/html.dart' as html;

enum WumiiWebNotificationState { unsupported, notAsked, granted, denied }

/// Wumii: browser notification permission for the web version.
///
/// Safari only shows the permission prompt when the user taps a button
/// (asking by itself right after login is silently ignored), and iPhone
/// Safari only has notifications for a web app added to the home screen.
abstract class WumiiWebNotifications {
  static WumiiWebNotificationState get state {
    if (!kIsWeb) return WumiiWebNotificationState.unsupported;
    try {
      if (!html.Notification.supported) {
        return WumiiWebNotificationState.unsupported;
      }
      return switch (html.Notification.permission) {
        'granted' => WumiiWebNotificationState.granted,
        'denied' => WumiiWebNotificationState.denied,
        _ => WumiiWebNotificationState.notAsked,
      };
    } catch (_) {
      return WumiiWebNotificationState.unsupported;
    }
  }

  static bool get granted => state == WumiiWebNotificationState.granted;

  /// Must be called from a button tap. Also turns on pushes (notifications
  /// while Wumii is closed) where the browser has them.
  static Future<WumiiWebNotificationState> request(Client client) async {
    if (state != WumiiWebNotificationState.notAsked) return state;
    if (WumiiWebPush.supported) {
      await WumiiWebPush.enable(client, prompt: true);
      return state;
    }
    try {
      await html.Notification.requestPermission();
    } catch (_) {}
    return state;
  }

  static bool _bannerDismissed = false;
}

/// Banner on top of the chat list (web only) until notifications are on.
class WumiiWebNotificationBanner extends StatefulWidget {
  const WumiiWebNotificationBanner({super.key});

  @override
  State<WumiiWebNotificationBanner> createState() =>
      _WumiiWebNotificationBannerState();
}

class _WumiiWebNotificationBannerState
    extends State<WumiiWebNotificationBanner> {
  @override
  Widget build(BuildContext context) {
    if (!kIsWeb || WumiiWebNotifications._bannerDismissed) {
      return const SizedBox.shrink();
    }
    final state = WumiiWebNotifications.state;
    if (state == WumiiWebNotificationState.granted ||
        state == WumiiWebNotificationState.denied) {
      return const SizedBox.shrink();
    }
    final strings = ShudongStrings.of(context);
    final theme = Theme.of(context);
    final unsupported = state == WumiiWebNotificationState.unsupported;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Material(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notifications_active_outlined,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      unsupported
                          ? strings.webNotificationsUnsupported
                          : strings.webNotificationsBanner,
                      style: TextStyle(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => setState(
                      () => WumiiWebNotifications._bannerDismissed = true,
                    ),
                    child: Text(strings.notNow),
                  ),
                  if (!unsupported)
                    FilledButton(
                      onPressed: () async {
                        await WumiiWebNotifications.request(
                          Matrix.of(context).client,
                        );
                        if (mounted) setState(() {});
                      },
                      child: Text(strings.turnOnNotifications),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Status row for the notification settings page (web only).
class WumiiWebNotificationTile extends StatefulWidget {
  const WumiiWebNotificationTile({super.key});

  @override
  State<WumiiWebNotificationTile> createState() =>
      _WumiiWebNotificationTileState();
}

class _WumiiWebNotificationTileState extends State<WumiiWebNotificationTile> {
  @override
  Widget build(BuildContext context) {
    final strings = ShudongStrings.of(context);
    final state = WumiiWebNotifications.state;
    return ListTile(
      leading: const Icon(Icons.notifications_outlined),
      title: Text(strings.webNotificationsTitle),
      subtitle: Text(switch (state) {
        WumiiWebNotificationState.granted => strings.webNotificationsOn,
        WumiiWebNotificationState.denied => strings.webNotificationsBlocked,
        WumiiWebNotificationState.unsupported =>
          strings.webNotificationsUnsupported,
        WumiiWebNotificationState.notAsked => strings.webNotificationsBanner,
      }),
      trailing: state == WumiiWebNotificationState.notAsked
          ? FilledButton(
              onPressed: () async {
                await WumiiWebNotifications.request(Matrix.of(context).client);
                if (mounted) setState(() {});
              },
              child: Text(strings.turnOnNotifications),
            )
          : null,
    );
  }
}
