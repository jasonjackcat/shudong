// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/utils/fluffy_share.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/utils/show_scaffold_dialog.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/user_dialog.dart';
import 'package:fluffychat/widgets/avatar.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:fluffychat/widgets/share_scaffold_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

/// Wumii contact cards ("名片").
///
/// A card is a normal text message (so other Matrix apps still show a
/// readable text with a link) plus an extra [contactCardKey] field that
/// Wumii draws as a card with the person's picture and name.
abstract class ContactCard {
  /// Extra field in the message content that marks it as a contact card.
  static const String contactCardKey = 'app.wumii.contact';

  /// Server whose users get short `wumii.app/u/NAME` links.
  static const String linkHost = 'wumii.app';

  // Allowed characters of a Matrix user name (without '/').
  static final RegExp _localpart = RegExp(r'^[a-z0-9._=+\-]+$');

  /// The link that opens this person's card: `https://wumii.app/u/NAME` for
  /// Wumii users, a matrix.to link for anyone else.
  static String linkFor(String userId) {
    final localpart = userId.localpart;
    if (userId.domain == linkHost &&
        localpart != null &&
        _localpart.hasMatch(localpart)) {
      return 'https://$linkHost/u/$localpart';
    }
    return 'https://matrix.to/#/$userId';
  }

  /// Turns a `https://wumii.app/u/NAME` link (or just its path `/u/NAME`,
  /// which is what the app gets when Android opens the link) back into a
  /// user ID. Returns null for any other link.
  static String? userIdFromLink(Uri uri) {
    if (uri.host.isNotEmpty && uri.host != linkHost) return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length != 2 || segments.first != 'u') return null;
    final localpart = segments[1].toLowerCase();
    if (!_localpart.hasMatch(localpart)) return null;
    return '@$localpart:$linkHost';
  }

  /// The user ID stored in a card message, or null if [event] is not a card.
  static String? userIdOf(Event event) {
    final card = event.content.tryGetMap<String, Object?>(contactCardKey);
    final userId = card?.tryGet<String>('user_id');
    if (userId == null ||
        !userId.isValidMatrixIdStrict() ||
        userId.sigil != '@') {
      return null;
    }
    return userId;
  }

  static Map<String, Object?> messageContent(
    Profile profile,
    ShudongStrings s,
  ) {
    final name = _nameOf(profile);
    return {
      'msgtype': MessageTypes.Text,
      'body': s.contactCardMessage(
        name,
        profile.userId,
        linkFor(profile.userId),
      ),
      contactCardKey: {
        'user_id': profile.userId,
        if (profile.displayName != null) 'displayname': profile.displayName,
        if (profile.avatarUrl != null)
          'avatar_url': profile.avatarUrl.toString(),
      },
    };
  }

  static String _nameOf(Profile profile) =>
      profile.displayName ?? profile.userId.localpart ?? profile.userId;

  /// Asks where to share [profile]'s card: to a Wumii chat, or to another
  /// app through the phone's share menu.
  static Future<void> showShareSheet(
    BuildContext context,
    Profile profile,
  ) async {
    final s = ShudongStrings.of(context);
    final choice = await showModalBottomSheet<_ShareTarget>(
      context: context,
      useRootNavigator: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                s.shareContactCardTitle(_nameOf(profile)),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: Text(s.shareContactToChat),
              onTap: () => Navigator.of(context).pop(_ShareTarget.chat),
            ),
            ListTile(
              leading: Icon(
                PlatformInfos.isMobile ? Icons.adaptive.share : Icons.link,
              ),
              title: Text(
                PlatformInfos.isMobile
                    ? s.shareContactToOtherApps
                    : s.copyContactLink,
              ),
              onTap: () => Navigator.of(context).pop(_ShareTarget.otherApps),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    switch (choice) {
      case _ShareTarget.chat:
        await showScaffoldDialog(
          context: context,
          builder: (context) => ShareScaffoldDialog(
            items: [ContentShareItem(messageContent(profile, s))],
          ),
        );
      case _ShareTarget.otherApps:
        await FluffyShare.share(
          s.contactShareText(_nameOf(profile), linkFor(profile.userId)),
          context,
        );
    }
  }
}

enum _ShareTarget { chat, otherApps }

/// Draws a contact card message in the chat.
class ContactCardBubble extends StatelessWidget {
  final Event event;
  final String userId;
  final Color textColor;

  const ContactCardBubble({
    required this.event,
    required this.userId,
    required this.textColor,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final client = Matrix.of(context).client;
    final card = event.content.tryGetMap<String, Object?>(
      ContactCard.contactCardKey,
    );
    // What the sender wrote into the card. Only used until the real profile
    // has been loaded from the server, so a card can't fake someone's name.
    final cardProfile = Profile(
      userId: userId,
      displayName: card?.tryGet<String>('displayname'),
      avatarUrl: Uri.tryParse(card?.tryGet<String>('avatar_url') ?? ''),
    );
    final isMe = userId == client.userID;

    return FutureBuilder<Profile>(
      future: client.getProfileFromUserId(userId),
      builder: (context, snapshot) {
        final profile = snapshot.data ?? cardProfile;
        final name = ContactCard._nameOf(profile);
        return InkWell(
          onTap: () => UserDialog.show(context: context, profile: profile),
          child: SizedBox(
            width: 240,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.contact_page_outlined,
                        size: 16,
                        color: textColor.withAlpha(180),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        s.contactCard,
                        style: TextStyle(
                          fontSize: 12,
                          color: textColor.withAlpha(180),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Avatar(
                        mxContent: profile.avatarUrl,
                        name: name,
                        size: 44,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textColor,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              userId,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textColor.withAlpha(180),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: textColor,
                        side: BorderSide(color: textColor.withAlpha(120)),
                      ),
                      onPressed: () =>
                          UserDialog.show(context: context, profile: profile),
                      child: Text(
                        isMe ? s.viewContactCard : s.addFriendOrMessage,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
