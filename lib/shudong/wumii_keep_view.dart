// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/shudong/wumii_keep.dart';
import 'package:fluffychat/shudong/wumii_keep_page.dart';
import 'package:fluffychat/shudong/wumii_usage_tile.dart';
import 'package:fluffychat/utils/matrix_sdk_extensions/matrix_file_extension.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

/// A photo or file stored in Keep storage (see [WumiiKeep]).
class WumiiKeepFileView extends StatefulWidget {
  final Event event;
  final Color textColor;

  const WumiiKeepFileView(this.event, {required this.textColor, super.key});

  @override
  State<WumiiKeepFileView> createState() => _WumiiKeepFileViewState();
}

class _WumiiKeepFileViewState extends State<WumiiKeepFileView> {
  Future<Uint8List>? _image;

  bool get _isImage =>
      widget.event.messageType == MessageTypes.Image ||
      (widget.event.content['info'] is Map &&
          '${(widget.event.content['info'] as Map)['mimetype']}'.startsWith(
            'image/',
          ));

  @override
  void initState() {
    super.initState();
    if (_isImage) {
      _image = WumiiKeep.download(widget.event.room.client, widget.event);
    }
  }

  Future<MatrixFile> _file() async {
    final bytes = await WumiiKeep.download(
      widget.event.room.client,
      widget.event,
    );
    final info = widget.event.content['info'];
    final mime = info is Map ? info['mimetype'] as String? : null;
    return MatrixFile.fromMimeType(
      bytes: bytes,
      name: widget.event.body,
      mimeType: mime,
    );
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = ShudongStrings.of(context).keepFileFailed;
    try {
      final file = await _file();
      if (!mounted) return;
      await file.save(context);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  void _openImage(Uint8List bytes) {
    showDialog(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(child: Image.memory(bytes)),
              ),
            ),
            SafeArea(
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(
                      Icons.download_outlined,
                      color: Colors.white,
                    ),
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image != null) {
      return FutureBuilder<Uint8List>(
        future: image,
        builder: (context, snap) {
          final bytes = snap.data;
          if (bytes == null) {
            return SizedBox(
              width: 200,
              height: 160,
              child: Center(
                child: snap.hasError
                    ? Icon(Icons.broken_image_outlined, color: widget.textColor)
                    : const CircularProgressIndicator.adaptive(),
              ),
            );
          }
          return InkWell(
            onTap: () => _openImage(bytes),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 256, maxHeight: 320),
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          );
        },
      );
    }
    final info = widget.event.content['info'];
    final size = info is Map ? info['size'] : null;
    return InkWell(
      onTap: _save,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.insert_drive_file_outlined, color: widget.textColor),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.event.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: widget.textColor),
                  ),
                  if (size is int)
                    Text(
                      WumiiUsage.formatBytes(size),
                      style: TextStyle(
                        color: widget.textColor.withAlpha(180),
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.download_outlined, color: widget.textColor),
          ],
        ),
      ),
    );
  }
}

/// Settings row: Keep with its capacity; opens the Keep chat.
class WumiiKeepTile extends StatefulWidget {
  const WumiiKeepTile({super.key});

  @override
  State<WumiiKeepTile> createState() => _WumiiKeepTileState();
}

class _WumiiKeepTileState extends State<WumiiKeepTile> {
  late Future<WumiiPlan?> _plan;

  @override
  void initState() {
    super.initState();
    _plan = WumiiPlan.fetch(Matrix.of(context).client);
  }

  Future<void> _open() async {
    await openWumiiKeep(context);
    if (mounted) {
      setState(() => _plan = WumiiPlan.fetch(Matrix.of(context).client));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    return FutureBuilder<WumiiPlan?>(
      future: _plan,
      builder: (context, snap) {
        final plan = snap.data;
        // Older server without Keep: hide.
        if (snap.connectionState == ConnectionState.done && plan == null) {
          return const SizedBox.shrink();
        }
        return ListTile(
          leading: const Icon(Icons.bookmarks_outlined),
          title: Text(s.keepTitle),
          subtitle: plan == null
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.keepUsed(
                        WumiiUsage.formatBytes(plan.keepUsed),
                        WumiiUsage.formatBytes(plan.keepLimit),
                        plan.planName,
                      ),
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: plan.keepLimit == 0
                          ? 0
                          : (plan.keepUsed / plan.keepLimit).clamp(0.0, 1.0),
                    ),
                  ],
                ),
          trailing: const Icon(Icons.chevron_right_outlined),
          onTap: _open,
        );
      },
    );
  }
}
