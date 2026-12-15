// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/pages/settings/settings.dart';
import 'package:fluffychat/shudong/chat_theme.dart';
import 'package:fluffychat/shudong/friends_page.dart';
import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/shudong/wumii_ads.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum ShudongTab { friends, chats, settings }

/// One-column (phone portrait) home screen with a LINE-style bottom tab bar.
/// Wide screens keep FluffyChat's two-column layout instead.
class ShudongHome extends StatelessWidget {
  /// Which tab the current route shows. `/rooms/settings` always passes
  /// [ShudongTab.settings]; `/rooms` passes the last chosen of friends/chats.
  final ShudongTab tab;
  final Widget chatList;

  const ShudongHome({required this.tab, required this.chatList, super.key});

  /// Remembers whether `/rooms` should show friends or chats.
  static final ValueNotifier<ShudongTab> lastRoomsTab = ValueNotifier(
    ShudongTab.chats,
  );

  static void select(BuildContext context, ShudongTab tab) {
    if (tab == ShudongTab.settings) {
      context.go('/rooms/settings');
      return;
    }
    lastRoomsTab.value = tab;
    context.go('/rooms');
  }

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final body = switch (tab) {
      ShudongTab.friends => FriendsPage(
        onOpenProfile: () => select(context, ShudongTab.settings),
      ),
      ShudongTab.chats => chatList,
      ShudongTab.settings => const Settings(),
    };
    // The settings tab is its own page on top of the friends/chats page.
    // Pages are see-through for the app-wide background, so paint the
    // background here too: the page below never shows through.
    return WumiiAppBackground(
      child: Scaffold(
        body: body,
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const WumiiAdBanner(),
            NavigationBar(
              height: 64,
              selectedIndex: tab.index,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (i) =>
                  select(context, ShudongTab.values[i]),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.people_outline),
                  selectedIcon: const Icon(Icons.people),
                  label: s.friendsTab,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.chat_bubble_outline),
                  selectedIcon: const Icon(Icons.chat_bubble),
                  label: s.chatsTab,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.settings_outlined),
                  selectedIcon: const Icon(Icons.settings),
                  label: s.settingsTab,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Rebuilds [ShudongHome] when the friends/chats choice changes while
/// staying on `/rooms`.
class ShudongRoomsHome extends StatelessWidget {
  final Widget chatList;

  const ShudongRoomsHome({required this.chatList, super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: ShudongHome.lastRoomsTab,
    builder: (context, tab, _) => ShudongHome(tab: tab, chatList: chatList),
  );
}
