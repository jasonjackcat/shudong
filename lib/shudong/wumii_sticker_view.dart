// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:fluffychat/shudong/wumii_stickers.dart';
import 'package:material_ui/material_ui.dart';

/// Wumii: shows a code sticker, downloading it to the device if needed.
class WumiiStickerView extends StatefulWidget {
  final WumiiSticker sticker;
  final double size;
  final bool thumb;

  const WumiiStickerView(
    this.sticker, {
    this.size = 160,
    this.thumb = false,
    super.key,
  });

  @override
  State<WumiiStickerView> createState() => _WumiiStickerViewState();
}

class _WumiiStickerViewState extends State<WumiiStickerView> {
  late Future<Uint8List?> _data;

  @override
  void initState() {
    super.initState();
    _data = WumiiStickers.bytes(widget.sticker, thumb: widget.thumb);
  }

  @override
  void didUpdateWidget(WumiiStickerView old) {
    super.didUpdateWidget(old);
    if (old.sticker.key != widget.sticker.key || old.thumb != widget.thumb) {
      _data = WumiiStickers.bytes(widget.sticker, thumb: widget.thumb);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox.square(
      dimension: widget.size,
      child: FutureBuilder<Uint8List?>(
        future: _data,
        builder: (context, snap) {
          final data = snap.data;
          if (data != null) {
            return Image.memory(
              data,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              semanticLabel: widget.sticker.body,
            );
          }
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
              child: SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator.adaptive(strokeWidth: 2),
              ),
            );
          }
          // Offline and never downloaded: show the words instead.
          return Center(
            child: Text(
              widget.sticker.body,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          );
        },
      ),
    );
  }
}
