// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/app_config.dart';
import 'package:fluffychat/pages/image_viewer/image_viewer.dart';
import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/shudong/wumii_keep.dart';
import 'package:fluffychat/shudong/wumii_keep_page.dart';
import 'package:fluffychat/utils/date_time_extension.dart';
import 'package:fluffychat/utils/matrix_sdk_extensions/event_extension.dart';
import 'package:fluffychat/widgets/future_loading_dialog.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:fluffychat/widgets/mxc_image.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

Future<void> openWumiiFileCenter(BuildContext context) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute(builder: (_) => const WumiiFileCenterPage()));

/// Wumii: every photo, video and file from all chats in one place, with a
/// one-tap "save to Keep" (chat files are deleted after 7 days).
class WumiiFileCenterPage extends StatefulWidget {
  const WumiiFileCenterPage({super.key});

  @override
  State<WumiiFileCenterPage> createState() => _WumiiFileCenterPageState();
}

class _WumiiFileCenterPageState extends State<WumiiFileCenterPage> {
  List<Event>? _media;
  List<Event>? _files;
  Object? _error;

  static bool _isMedia(Event e) =>
      {MessageTypes.Image, MessageTypes.Video}.contains(e.messageType);

  static bool _isFile(Event e) =>
      e.messageType == MessageTypes.File ||
      (e.messageType == MessageTypes.Audio &&
          !e.content.containsKey('org.matrix.msc3245.voice'));

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final client = Matrix.of(context).client;
    final rooms = client.rooms
        .where(
          (r) =>
              !r.isSpace &&
              r.membership == Membership.join &&
              !WumiiKeep.isKeepRoom(r),
        )
        .toList();
    try {
      final results = await Future.wait(
        rooms.map(
          (room) => room
              .searchEvents(
                searchFunc: (e) => !e.redacted && (_isMedia(e) || _isFile(e)),
                limit: 300,
              )
              .then((r) => r.events)
              .catchError((Object e) {
                Logs().w('File center: ${room.id}', e);
                return <Event>[];
              }),
        ),
      );
      final all = results.expand((e) => e).toList()
        ..sort((a, b) => b.originServerTs.compareTo(a.originServerTs));
      if (!mounted) return;
      setState(() {
        _media = all.where(_isMedia).toList();
        _files = all.where(_isFile).toList();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _actions(Event event) async {
    final s = ShudongStrings.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.bookmark_add_outlined),
              title: Text(s.saveToKeep),
              onTap: () => Navigator.pop(context, 'keep'),
            ),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: Text(s.fileCenterDownload),
              onTap: () => Navigator.pop(context, 'download'),
            ),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: Text(s.fileCenterGoToChat),
              onTap: () => Navigator.pop(context, 'chat'),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'keep':
        Object? error;
        final messenger = ScaffoldMessenger.of(context);
        final result = await showFutureLoadingDialog(
          context: context,
          future: () async {
            try {
              return await WumiiKeep.saveEvents(event.room.client, [event]);
            } catch (e) {
              error = e;
              return 0;
            }
          },
        );
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              error is WumiiKeepFullException
                  ? s.keepFull
                  : error is WumiiKeepTooLargeException
                  ? s.keepTooLarge
                  : error != null
                  ? s.fileCenterExpired
                  : s.savedToKeep(result.result ?? 0),
            ),
          ),
        );
      case 'download':
        await event.saveFile(context);
      case 'chat':
        Navigator.of(context).pop();
        if (mounted) {
          GoRouter.of(context).go(
            '/rooms/${event.room.id}?event=${Uri.encodeComponent(event.eventId)}',
          );
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.fileCenter),
          bottom: TabBar(
            tabs: [
              Tab(text: s.fileCenterPhotos),
              Tab(text: s.fileCenterFiles),
            ],
          ),
        ),
        body: Column(
          children: [
            Material(
              color: theme.colorScheme.secondaryContainer,
              child: InkWell(
                onTap: () => openWumiiKeep(context),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          s.fileCenterNotice,
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: _error != null
                  ? Center(child: Text(_error.toString()))
                  : _media == null
                  ? const Center(child: CircularProgressIndicator.adaptive())
                  : TabBarView(children: [_mediaGrid(s), _fileList(s, theme)]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(ShudongStrings s) => Center(
    child: Text(
      s.fileCenterEmpty,
      style: TextStyle(color: Theme.of(context).colorScheme.outline),
    ),
  );

  Widget _mediaGrid(ShudongStrings s) {
    final media = _media!;
    if (media.isEmpty) return _empty(s);
    final radius = BorderRadius.circular(AppConfig.borderRadius / 2);
    return GridView.builder(
      padding: const EdgeInsets.all(4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      itemCount: media.length,
      itemBuilder: (context, i) {
        final event = media[i];
        return Material(
          clipBehavior: Clip.hardEdge,
          borderRadius: radius,
          child: InkWell(
            onTap: event.messageType == MessageTypes.Video
                ? () => _actions(event)
                : () => showDialog(
                    context: context,
                    builder: (_) => ImageViewer(event, outerContext: context),
                  ),
            onLongPress: () => _actions(event),
            child: Stack(
              fit: StackFit.expand,
              children: [
                MxcImage(
                  event: event,
                  width: 128,
                  height: 128,
                  fit: BoxFit.cover,
                  isThumbnail: true,
                ),
                if (event.messageType == MessageTypes.Video)
                  const Center(
                    child: Icon(
                      Icons.play_circle_fill,
                      color: Colors.white70,
                      size: 36,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _fileList(ShudongStrings s, ThemeData theme) {
    final files = _files!;
    if (files.isEmpty) return _empty(s);
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: files.length,
      itemBuilder: (context, i) {
        final event = files[i];
        final name =
            event.content.tryGet<String>('filename') ??
            event.content.tryGet<String>('body') ??
            '';
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: theme.colorScheme.primaryContainer,
            foregroundColor: theme.colorScheme.onPrimaryContainer,
            child: const Icon(Icons.insert_drive_file_outlined),
          ),
          title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${event.room.getLocalizedDisplayname()}・'
            '${event.originServerTs.localizedTime(context)}'
            '${event.sizeString == null ? '' : '・${event.sizeString}'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.more_vert),
          onTap: () => _actions(event),
        );
      },
    );
  }
}
