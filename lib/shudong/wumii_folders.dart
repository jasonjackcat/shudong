// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:collection/collection.dart';
import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/shudong/wumii_keep.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_modal_action_popup.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_text_input_dialog.dart';
import 'package:fluffychat/widgets/avatar.dart';
import 'package:fluffychat/widgets/future_loading_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

/// Wumii: chat folders. A folder is a Matrix room tag (`u.NAME`), so it
/// follows the account to every device.
abstract class WumiiFolders {
  static const _prefix = 'u.';

  static String nameOf(String tag) => tag.replaceFirst(_prefix, '');

  static List<Room> _chats(Client client) =>
      client.rooms
          .where(
            (r) =>
                !r.isSpace &&
                r.membership == Membership.join &&
                !WumiiKeep.isKeepRoom(r),
          )
          .toList()
        ..sort(
          (a, b) => a.getLocalizedDisplayname().compareTo(
            b.getLocalizedDisplayname(),
          ),
        );

  /// "+ 資料夾": ask for a name, then which chats go in.
  static Future<String?> create(BuildContext context, Client client) async {
    final s = ShudongStrings.of(context);
    final name = (await showTextInputDialog(
      context: context,
      title: s.newFolder,
      hintText: s.folderNameHint,
      maxLength: 20,
    ))?.trim();
    if (name == null || name.isEmpty || !context.mounted) return null;
    final tag = '$_prefix$name';
    final picked = await _pickChats(context, client, name, const {});
    if (picked == null || picked.isEmpty || !context.mounted) return null;
    await showFutureLoadingDialog(
      context: context,
      future: () => Future.wait(picked.map((r) => r.addTag(tag))),
    );
    return tag;
  }

  /// Long press on a folder: choose chats, rename, delete.
  static Future<void> manage(
    BuildContext context,
    Client client,
    String tag,
  ) async {
    final s = ShudongStrings.of(context);
    final name = nameOf(tag);
    final action = await showModalActionPopup<String>(
      context: context,
      title: name,
      cancelLabel: s.cancel,
      actions: [
        AdaptiveModalAction(label: s.folderChooseChats, value: 'chats'),
        AdaptiveModalAction(label: s.folderRename, value: 'rename'),
        AdaptiveModalAction(
          label: s.folderDelete,
          value: 'delete',
          isDestructive: true,
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    final inFolder = client.rooms.where((r) => r.tags.containsKey(tag));
    switch (action) {
      case 'chats':
        final before = inFolder.map((r) => r.id).toSet();
        final picked = await _pickChats(context, client, name, before);
        if (picked == null || !context.mounted) return;
        final after = picked.map((r) => r.id).toSet();
        await showFutureLoadingDialog(
          context: context,
          future: () => Future.wait([
            for (final r in picked)
              if (!before.contains(r.id)) r.addTag(tag),
            for (final r in client.rooms)
              if (before.contains(r.id) && !after.contains(r.id))
                r.removeTag(tag),
          ]),
        );
      case 'rename':
        final newName = (await showTextInputDialog(
          context: context,
          title: s.folderRename,
          hintText: s.folderNameHint,
          initialText: name,
          maxLength: 20,
        ))?.trim();
        if (newName == null ||
            newName.isEmpty ||
            newName == name ||
            !context.mounted) {
          return;
        }
        final rooms = inFolder.toList();
        await showFutureLoadingDialog(
          context: context,
          future: () async {
            for (final r in rooms) {
              await r.addTag('$_prefix$newName');
              await r.removeTag(tag);
            }
          },
        );
      case 'delete':
        final ok = await showOkCancelAlertDialog(
          context: context,
          title: s.folderDelete,
          message: s.folderDeleteConfirm(name),
          okLabel: s.folderDelete,
          cancelLabel: s.cancel,
          isDestructive: true,
        );
        if (ok != OkCancelResult.ok || !context.mounted) return;
        final rooms = inFolder.toList();
        await showFutureLoadingDialog(
          context: context,
          future: () => Future.wait(rooms.map((r) => r.removeTag(tag))),
        );
    }
  }

  static Future<List<Room>?> _pickChats(
    BuildContext context,
    Client client,
    String folderName,
    Set<String> selected,
  ) {
    final chats = _chats(client);
    final chosen = {...selected};
    final s = ShudongStrings.of(context);
    return showDialog<List<Room>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(s.folderPickTitle(folderName)),
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          content: SizedBox(
            width: 360,
            height: 420,
            child: chats.isEmpty
                ? Center(child: Text(s.folderNoChats))
                : ListView.builder(
                    itemCount: chats.length,
                    itemBuilder: (context, i) {
                      final room = chats[i];
                      return CheckboxListTile(
                        value: chosen.contains(room.id),
                        onChanged: (v) => setState(
                          () => v == true
                              ? chosen.add(room.id)
                              : chosen.remove(room.id),
                        ),
                        secondary: Avatar(
                          mxContent: room.avatar,
                          name: room.getLocalizedDisplayname(),
                          size: 36,
                        ),
                        title: Text(
                          room.getLocalizedDisplayname(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(
                chosen
                    .map((id) => chats.firstWhereOrNull((r) => r.id == id))
                    .nonNulls
                    .toList(),
              ),
              child: Text(s.folderDone(chosen.length)),
            ),
          ],
        ),
      ),
    );
  }
}
