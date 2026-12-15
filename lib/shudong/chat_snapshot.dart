// SPDX-FileCopyrightText: 2026 Wumii
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fluffychat/shudong/chat_theme.dart';
import 'package:fluffychat/shudong/wumii_stickers.dart';
import 'package:fluffychat/utils/account_config.dart';
import 'package:fluffychat/utils/client_download_content_extension.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

/// Wumii: one message to draw into a chat picture.
class SnapshotMessage {
  final String sender;
  final bool own;
  final DateTime time;
  final String text;

  /// A photo or sticker (already decoded), drawn instead of [text].
  final ui.Image? image;

  /// A sticker is drawn on its own, without a bubble around it.
  final bool sticker;

  const SnapshotMessage({
    required this.sender,
    required this.own,
    required this.time,
    required this.text,
    this.image,
    this.sticker = false,
  });
}

/// Wumii: draws selected chat messages as pictures of a fixed size
/// ([width] × [height]). When the messages don't fit on one picture they
/// continue on the next one; a very long message is split between lines.
abstract class ChatSnapshot {
  static const double width = 1080;
  static const double height = 1920;

  static const double _pad = 56;
  static const double _headerH = 120;
  static const double _footerH = 90;
  static const double _bubbleMaxW = 780;
  static const double _bubblePadH = 36;
  static const double _bubblePadV = 26;
  static const double _gap = 34;
  static const double _nameGap = 10;
  static const double _timeGap = 8;
  static const double _maxImageH = 900;
  static const double _stickerMax = 360;
  static const double _textSize = 42;

  static double get _contentTop => _headerH;
  static double get _contentBottom => height - _footerH;
  static double get _contentH => _contentBottom - _contentTop;

  /// Loads photos/stickers of [events] and turns them into
  /// [SnapshotMessage]s, oldest first.
  static Future<List<SnapshotMessage>> messagesFrom({
    required List<Event> events,
    required String? ownUserId,
    required String Function(Event) textOf,
  }) async {
    final sorted = [...events]
      ..sort((a, b) => a.originServerTs.compareTo(b.originServerTs));
    final messages = <SnapshotMessage>[];
    for (final event in sorted) {
      ui.Image? image;
      final code = WumiiStickers.of(event);
      final sticker =
          code != null ||
          event.type == EventTypes.Sticker ||
          event.messageType == MessageTypes.Sticker;
      if (code != null) {
        final data = await WumiiStickers.bytes(code);
        if (data != null) {
          try {
            final codec = await ui.instantiateImageCodec(data);
            image = (await codec.getNextFrame()).image;
          } catch (e, s) {
            Logs().w('Wumii: could not draw a sticker', e, s);
          }
        }
      } else if (sticker || event.messageType == MessageTypes.Image) {
        try {
          final file = await event.downloadAndDecryptAttachment(
            getThumbnail: event.hasThumbnail,
          );
          final codec = await ui.instantiateImageCodec(file.bytes);
          image = (await codec.getNextFrame()).image;
        } catch (e, s) {
          Logs().w('Wumii: could not load a photo for the chat picture', e, s);
        }
      }
      messages.add(
        SnapshotMessage(
          sender: event.senderFromMemoryOrFallback.calcDisplayname(),
          own: event.senderId == ownUserId,
          time: event.originServerTs,
          text: code != null ? code.body : textOf(event),
          image: image,
          sticker: sticker && image != null,
        ),
      );
    }
    return messages;
  }

  /// The chat background the user picked (a Wumii theme or an uploaded
  /// picture), or the Starry Night background when none is set.
  static Future<({ui.Image? image, double strength})> loadWallpaper(
    Client client,
  ) async {
    final config = client.applicationAccountConfig;
    final uri = config.wallpaperUrl;
    final strength = uri == null ? 0.5 : (config.wallpaperOpacity ?? 0.5);
    Future<ui.Image> decode(Uint8List bytes) async =>
        (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;
    try {
      final asset = WumiiChatThemes.assetFor(uri, Brightness.light);
      if (asset == null && uri != null && uri.scheme == 'mxc') {
        final bytes = await client.downloadMxcCached(
          uri,
          width: width,
          height: height,
        );
        return (image: await decode(bytes), strength: strength);
      }
      final data = await rootBundle.load(
        asset ??
            WumiiChatThemes.assetFor(WumiiChatThemes.starry, Brightness.light)!,
      );
      return (
        image: await decode(data.buffer.asUint8List()),
        strength: strength,
      );
    } catch (e, s) {
      Logs().w('Wumii: could not load the chat background', e, s);
      return (image: null, strength: strength);
    }
  }

  /// Draws [messages] into PNG pictures. [title] (the chat name) goes on
  /// top of every picture; [style] gives the bubble colors of the chat
  /// theme, or null for the normal Wumii colors.
  static Future<List<Uint8List>> render({
    required List<SnapshotMessage> messages,
    required String title,
    WumiiBubbleStyle? style,
    ui.Image? wallpaper,
    double wallpaperStrength = 0.5,
  }) async {
    final bubbles =
        style ??
        const WumiiBubbleStyle(
          own: Color(0xFF7C4BDA),
          onOwn: Color(0xFFFFFFFF),
          other: Color(0xFFFFFFFF),
          onOther: Color(0xFF1E1633),
          outline: Color(0x00000000),
        );
    if (kIsWeb) {
      // On the web, fonts for Chinese and emoji are downloaded the first
      // time they are needed. Lay the text out once so they start loading,
      // and give them a moment before drawing, or the characters would show
      // up as empty boxes.
      _layout(messages, bubbles);
      await Future.delayed(const Duration(milliseconds: 2500));
    }
    final pages = _layout(messages, bubbles);
    final result = <Uint8List>[];
    for (var i = 0; i < pages.length; i++) {
      result.add(
        await _paintPage(
          pages[i],
          title: title,
          pageNumber: i + 1,
          pageCount: pages.length,
          outline: style != null,
          bubbles: bubbles,
          wallpaper: wallpaper,
          wallpaperStrength: wallpaperStrength,
        ),
      );
    }
    return result;
  }

  // ---------------------------------------------------------------- layout

  static TextPainter _text(
    String text,
    double size,
    Color color, {
    FontWeight weight = FontWeight.normal,
    double maxWidth = double.infinity,
    bool halo = false,
  }) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: size,
        color: color,
        fontWeight: weight,
        height: 1.35,
        // A soft white glow keeps names and times readable on top of the
        // chat background.
        shadows: halo
            ? const [
                Shadow(color: Color(0xFFFFFFFF), blurRadius: 6),
                Shadow(color: Color(0xFFFFFFFF), blurRadius: 12),
              ]
            : null,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);

  static String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static String _date(DateTime t) => '${t.year}/${t.month}/${t.day}';

  static List<List<_Block>> _layout(
    List<SnapshotMessage> messages,
    WumiiBubbleStyle bubbles,
  ) {
    final pages = <List<_Block>>[];
    var page = <_Block>[];
    var y = _contentTop;
    String? lastSender;
    String? lastDate;

    void newPage() {
      pages.add(page);
      page = <_Block>[];
      y = _contentTop;
      lastSender = null;
    }

    void place(_Block block) {
      if (y + block.height > _contentBottom && page.isNotEmpty) newPage();
      block.top = y;
      page.add(block);
      y += block.height + _gap;
    }

    for (final m in messages) {
      final date = _date(m.time);
      if (date != lastDate) {
        lastDate = date;
        place(_DateBlock(_text(date, 28, const Color(0xFF6B6280))));
        lastSender = null;
      }
      final showName = !m.own && m.sender != lastSender;
      lastSender = m.sender;
      final name = showName
          ? _text(
              m.sender,
              30,
              const Color(0xFF4B4260),
              weight: FontWeight.bold,
              maxWidth: _bubbleMaxW,
              halo: true,
            )
          : null;
      final time = _text(
        _hhmm(m.time),
        26,
        const Color(0xFF4B4260),
        halo: true,
      );
      final extra =
          (name == null ? 0.0 : name.height + _nameGap) +
          time.height +
          _timeGap;

      final image = m.image;
      if (image != null) {
        final maxW = m.sticker ? _stickerMax : _bubbleMaxW;
        final maxH = math.min(
          m.sticker ? _stickerMax : _maxImageH,
          _contentH - extra,
        );
        final scale = math
            .min(maxW / image.width, maxH / image.height)
            .clamp(0.0, m.sticker ? 4.0 : 1.0);
        place(
          _ImageBlock(
            own: m.own,
            name: name,
            time: time,
            image: image,
            w: image.width * scale,
            h: image.height * scale,
            sticker: m.sticker,
          ),
        );
        continue;
      }

      // Text: split into pieces that fit the space left on the page.
      final color = bubbles.onFill(m.own);
      final full = _text(
        m.text,
        _textSize,
        color,
        maxWidth: _bubbleMaxW - 2 * _bubblePadH,
      );
      final lines = _lines(full, m.text);
      var start = 0;
      var first = true;
      while (start < lines.length) {
        final room = (_contentBottom - y) - 2 * _bubblePadV - extra;
        var take = 0;
        var used = 0.0;
        while (start + take < lines.length &&
            used + lines[start + take].height <= room) {
          used += lines[start + take].height;
          take++;
        }
        if (take == 0) {
          if (page.isNotEmpty) {
            newPage();
            continue;
          }
          take = 1; // A single line taller than a page: draw it anyway.
        }
        final end = start + take;
        final last = end >= lines.length;
        final piece = m.text
            .substring(lines[start].from, lines[end - 1].to)
            .trimRight();
        place(
          _TextBlock(
            own: m.own,
            name: first ? name : null,
            time: last ? time : null,
            text: _text(
              piece,
              _textSize,
              color,
              maxWidth: _bubbleMaxW - 2 * _bubblePadH,
            ),
          ),
        );
        first = false;
        start = end;
        if (!last) newPage();
      }
    }
    if (page.isNotEmpty || pages.isEmpty) pages.add(page);
    return pages;
  }

  static List<_Line> _lines(TextPainter painter, String text) {
    final lines = <_Line>[];
    for (final metric in painter.computeLineMetrics()) {
      final mid = metric.baseline - metric.ascent / 2;
      final pos = painter.getPositionForOffset(Offset(1, mid));
      final range = painter.getLineBoundary(pos);
      lines.add(
        _Line(
          from: range.start.clamp(0, text.length),
          to: range.end.clamp(0, text.length),
          height: metric.height,
        ),
      );
    }
    if (lines.isEmpty) {
      lines.add(_Line(from: 0, to: text.length, height: painter.height));
    }
    // Make the pieces touch each other so no character is lost.
    for (var i = 0; i < lines.length; i++) {
      final from = i == 0 ? 0 : lines[i - 1].to;
      final to = i == lines.length - 1
          ? text.length
          : math.max(from, lines[i].to);
      lines[i] = _Line(from: from, to: to, height: lines[i].height);
    }
    return lines;
  }

  // ---------------------------------------------------------------- paint

  static Future<Uint8List> _paintPage(
    List<_Block> blocks, {
    required String title,
    required int pageNumber,
    required int pageCount,
    required bool outline,
    required WumiiBubbleStyle bubbles,
    ui.Image? wallpaper,
    double wallpaperStrength = 0.5,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const page = Rect.fromLTWH(0, 0, width, height);
    canvas.drawRect(page, Paint()..color = const Color(0xFFFFFBFF));
    if (wallpaper != null) {
      // Like BoxFit.cover: fill the page, cut off what sticks out.
      final iw = wallpaper.width.toDouble();
      final ih = wallpaper.height.toDouble();
      final scale = math.max(width / iw, height / ih);
      final sw = width / scale;
      final sh = height / scale;
      canvas.drawImageRect(
        wallpaper,
        Rect.fromLTWH((iw - sw) / 2, (ih - sh) / 2, sw, sh),
        page,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(0, 0, 0, wallpaperStrength.clamp(0.0, 1.0)),
      );
    }

    // Header: chat name.
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, width, _headerH - 24),
      Paint()..color = const Color(0xEEE6DCFF),
    );
    final head = _text(
      title,
      38,
      const Color(0xFF241650),
      weight: FontWeight.bold,
      maxWidth: width - 2 * _pad,
    );
    head.paint(canvas, Offset(_pad, (_headerH - 24 - head.height) / 2));

    for (final block in blocks) {
      block.paint(canvas, bubbles, outline);
    }

    // Footer: page number.
    final foot = _text(
      pageCount > 1 ? 'Wumii  ·  $pageNumber / $pageCount' : 'Wumii',
      28,
      const Color(0xFF8A80A0),
    );
    foot.paint(
      canvas,
      Offset((width - foot.width) / 2, height - _footerH / 2 - foot.height / 2),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), height.toInt());
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return data!.buffer.asUint8List();
  }
}

class _Line {
  final int from;
  final int to;
  final double height;
  const _Line({required this.from, required this.to, required this.height});
}

abstract class _Block {
  double top = 0;
  double get height;
  void paint(Canvas canvas, WumiiBubbleStyle bubbles, bool outline);
}

class _DateBlock extends _Block {
  final TextPainter label;
  _DateBlock(this.label);

  @override
  double get height => label.height + 16;

  @override
  void paint(Canvas canvas, WumiiBubbleStyle bubbles, bool outline) {
    final w = label.width + 40;
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH((ChatSnapshot.width - w) / 2, top, w, height),
      Radius.circular(height / 2),
    );
    canvas.drawRRect(rect, Paint()..color = const Color(0xFFE6DCFF));
    label.paint(
      canvas,
      Offset((ChatSnapshot.width - label.width) / 2, top + 8),
    );
  }
}

abstract class _BubbleBlock extends _Block {
  final bool own;
  final TextPainter? name;
  final TextPainter? time;
  _BubbleBlock({required this.own, this.name, this.time});

  double get boxW;
  double get boxH;

  @override
  double get height =>
      (name == null ? 0 : name!.height + ChatSnapshot._nameGap) +
      boxH +
      (time == null ? 0 : time!.height + ChatSnapshot._timeGap);

  void paintContent(Canvas canvas, Rect box);

  /// Whether a bubble is drawn around the content (not for stickers).
  bool get hasBubble => true;

  @override
  void paint(Canvas canvas, WumiiBubbleStyle bubbles, bool outline) {
    var y = top;
    const pad = ChatSnapshot._pad;
    final left = own ? ChatSnapshot.width - pad - boxW : pad;
    if (name != null) {
      _paintChip(canvas, name!, Offset(pad + 8, y));
      y += name!.height + ChatSnapshot._nameGap;
    }
    final box = Rect.fromLTWH(left, y, boxW, boxH);
    final rrect = RRect.fromRectAndRadius(box, const Radius.circular(34));
    if (hasBubble) {
      canvas.drawRRect(rrect, Paint()..color = bubbles.fill(own));
    }
    if (outline && hasBubble) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = bubbles.outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    paintContent(canvas, box);
    y += boxH + ChatSnapshot._timeGap;
    if (time != null) {
      final x = own ? ChatSnapshot.width - pad - time!.width : pad + 8;
      _paintChip(canvas, time!, Offset(x, y));
    }
  }

  /// Names and times sit on the chat wallpaper, whose characters can cover
  /// them, so they get a soft white rounded backing (like the date chips).
  static void _paintChip(Canvas canvas, TextPainter text, Offset at) {
    const padX = 10.0, padY = 2.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          at.dx - padX,
          at.dy - padY,
          text.width + padX * 2,
          text.height + padY * 2,
        ),
        Radius.circular(text.height / 2 + padY),
      ),
      Paint()..color = const Color(0xD9FFFFFF),
    );
    text.paint(canvas, at);
  }
}

class _TextBlock extends _BubbleBlock {
  final TextPainter text;
  _TextBlock({required super.own, super.name, super.time, required this.text});

  @override
  double get boxW => text.width + 2 * ChatSnapshot._bubblePadH;
  @override
  double get boxH => text.height + 2 * ChatSnapshot._bubblePadV;

  @override
  void paintContent(Canvas canvas, Rect box) => text.paint(
    canvas,
    box.topLeft +
        const Offset(ChatSnapshot._bubblePadH, ChatSnapshot._bubblePadV),
  );
}

class _ImageBlock extends _BubbleBlock {
  final ui.Image image;
  final double w;
  final double h;
  _ImageBlock({
    required super.own,
    super.name,
    super.time,
    required this.image,
    required this.w,
    required this.h,
    this.sticker = false,
  });

  final bool sticker;

  double get _inset => sticker ? 0 : 10;

  @override
  bool get hasBubble => !sticker;

  @override
  double get boxW => w + 2 * _inset;
  @override
  double get boxH => h + 2 * _inset;

  @override
  void paintContent(Canvas canvas, Rect box) {
    final dst = box.deflate(_inset);
    canvas.save();
    if (!sticker) {
      canvas.clipRRect(RRect.fromRectAndRadius(dst, const Radius.circular(26)));
    }
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }
}
