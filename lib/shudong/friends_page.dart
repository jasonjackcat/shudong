// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/shudong/chat_theme.dart';
import 'package:fluffychat/shudong/contact_card.dart';
import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/shudong/wumii_calendar_page.dart';
import 'package:fluffychat/shudong/wumii_file_center.dart';
import 'package:fluffychat/shudong/wumii_keep.dart';
import 'package:fluffychat/shudong/wumii_keep_page.dart';
import 'package:fluffychat/utils/matrix_sdk_extensions/matrix_locals.dart';
import 'package:fluffychat/utils/stream_extension.dart';
import 'package:fluffychat/widgets/avatar.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

/// LINE-style friend list: my profile on top, then groups, then friends
/// (everyone I have a direct chat with).
class FriendsPage extends StatelessWidget {
  final VoidCallback onOpenProfile;

  const FriendsPage({required this.onOpenProfile, super.key});

  @override
  Widget build(BuildContext context) {
    final client = Matrix.of(context).client;
    final s = ShudongStrings.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(s.friendsTab),
        actions: [
          IconButton(
            tooltip: s.newGroup,
            icon: const Icon(Icons.group_add_outlined),
            onPressed: () => context.go('/rooms/newgroup'),
          ),
          IconButton(
            tooltip: s.addFriend,
            icon: const Icon(Icons.person_add_alt_1_outlined),
            onPressed: () => context.go('/rooms/newprivatechat'),
          ),
        ],
      ),
      body: StreamBuilder(
        key: ValueKey(client.userID.toString()),
        stream: client.onSync.stream
            .where((s) => s.hasRoomUpdate)
            .rateLimit(const Duration(seconds: 1)),
        builder: (context, _) {
          final locals = MatrixLocals(L10n.of(context));
          String nameOf(Room r) => r.getLocalizedDisplayname(locals);
          int byName(Room a, Room b) =>
              nameOf(a).toLowerCase().compareTo(nameOf(b).toLowerCase());

          final rooms = client.rooms.where((r) => !r.isSpace).toList();
          final invites = rooms
              .where((r) => r.membership == Membership.invite)
              .toList();
          final joined = rooms.where((r) => r.membership == Membership.join);
          final friends = joined.where((r) => r.isDirectChat).toList()
            ..sort(byName);
          final groups =
              joined
                  .where((r) => !r.isDirectChat && !WumiiKeep.isKeepRoom(r))
                  .toList()
                ..sort(byName);

          return ListView(
            children: [
              _MyProfileTile(client: client, onTap: onOpenProfile),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.bookmarks_outlined),
                ),
                title: const Text('Keep'),
                trailing: const Icon(Icons.chevron_right_outlined),
                onTap: () => openWumiiKeep(context),
              ),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.perm_media_outlined),
                ),
                title: Text(s.fileCenter),
                trailing: const Icon(Icons.chevron_right_outlined),
                onTap: () => openWumiiFileCenter(context),
              ),
              const WumiiCalendarTile(avatar: true),
              const Divider(height: 1),
              if (invites.isNotEmpty) ...[
                _SectionHeader('${s.invites} ${invites.length}'),
                for (final room in invites) _RoomTile(room, nameOf(room)),
              ],
              if (groups.isNotEmpty) ...[
                _SectionHeader('${s.groups} ${groups.length}'),
                for (final room in groups) _RoomTile(room, nameOf(room)),
              ],
              _SectionHeader('${s.friends} ${friends.length}'),
              if (friends.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    s.noFriendsYet,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.outline),
                  ),
                ),
              for (final room in friends) _RoomTile(room, nameOf(room)),
              const WumiiListFooter(characters: [2, 1, 4]),
            ],
          );
        },
      ),
    );
  }
}

class _MyProfileTile extends StatelessWidget {
  final Client client;
  final VoidCallback onTap;

  const _MyProfileTile({required this.client, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Profile>(
      future: client.fetchOwnProfile(),
      builder: (context, snapshot) {
        final mxid = client.userID ?? '';
        final name =
            snapshot.data?.displayName ?? client.userID?.localpart ?? mxid;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: Avatar(
            mxContent: snapshot.data?.avatarUrl,
            name: name,
            size: 56,
          ),
          title: Text(
            name,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          subtitle: Text(mxid),
          trailing: IconButton(
            tooltip: ShudongStrings.of(context).shareContactCard,
            icon: Icon(Icons.adaptive.share),
            onPressed: () => ContactCard.showShareSheet(
              context,
              snapshot.data ?? Profile(userId: mxid),
            ),
          ),
          onTap: onTap,
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;

  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.outline,
        ),
      ),
    );
  }
}

class _RoomTile extends StatelessWidget {
  final Room room;
  final String name;

  const _RoomTile(this.room, this.name);

  @override
  Widget build(BuildContext context) {
    final dmUser = room.directChatMatrixID;
    return ListTile(
      leading: Avatar(
        mxContent: room.avatar,
        name: name,
        presenceUserId: dmUser,
      ),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: room.isDirectChat
          ? null
          : Text(
              ShudongStrings.of(
                context,
              ).members(room.summary.mJoinedMemberCount ?? 0),
              maxLines: 1,
            ),
      onTap: () => context.go('/rooms/${room.id}'),
    );
  }
}
