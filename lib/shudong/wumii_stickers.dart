// SPDX-License-Identifier: AGPL-3.0-or-later
//
// Wumii: built-in animated stickers sent as a code.
//
// The pictures live on https://wumii.app/stickers/ and are downloaded to the
// device the first time they are needed. A message only carries the code
// (pack + id) plus a text fallback, so sending is instant, nothing is
// uploaded and the sticker never expires. Other Matrix apps and old Wumii
// versions show the text "[貼圖] 嗨～".
//
// Codes are permanent: once a sticker is published its pack/id must never be
// renamed or removed, old messages rely on it.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart';
import 'package:path_provider/path_provider.dart';

class WumiiSticker {
  final String pack;
  final String id;
  final String body;
  const WumiiSticker(this.pack, this.id, this.body);

  String get key => '$pack/$id';
}

typedef WumiiStickerPack = ({
  String id,
  String name,
  List<WumiiSticker> stickers,
});

abstract class WumiiStickers {
  /// Key in the message content that holds the code.
  static const contentKey = 'app.wumii.sticker';
  static const size = 320;
  static final _base = Uri.parse('https://wumii.app/stickers/');

  static List<WumiiStickerPack>? _packs;
  static Future<void>? _loading;
  static final Map<String, Future<Uint8List?>> _bytes = {};

  /// The content of a message that sends [sticker].
  static Map<String, Object?> messageContent(WumiiSticker sticker) => {
    'msgtype': MessageTypes.Text,
    'body': '[貼圖] ${sticker.body}',
    contentKey: {'pack': sticker.pack, 'id': sticker.id, 'body': sticker.body},
  };

  /// The sticker code of [event], if it is a Wumii sticker message.
  static WumiiSticker? of(Event event) {
    if (event.type != EventTypes.Message || event.redacted) return null;
    final code = event.content.tryGetMap<String, Object?>(contentKey);
    final pack = code?.tryGet<String>('pack');
    final id = code?.tryGet<String>('id');
    if (pack == null || id == null || !_safe(pack) || !_safe(id)) return null;
    return WumiiSticker(pack, id, code?.tryGet<String>('body') ?? '');
  }

  static bool _safe(String s) => RegExp(r'^[a-z0-9_]{1,40}$').hasMatch(s);

  /// All packs, from memory, the device, or the server (in that order).
  /// A saved list is refreshed from the server in the background.
  static Future<List<WumiiStickerPack>> packs() async {
    if (_packs == null) await (_loading ??= _loadPacks());
    return _packs ?? const [];
  }

  static Future<void> _loadPacks() async {
    final saved = await _readFile('index.json');
    if (saved != null) {
      _packs = _parse(saved);
      _refresh(); // keep the saved list, update it for next time
      return;
    }
    await _refresh();
    if (_packs == null) _loading = null; // offline: try again next time
  }

  static Future<void> _refresh() async {
    try {
      final res = await http.get(_base.resolve('index.json'));
      if (res.statusCode != 200) return;
      final packs = _parse(res.bodyBytes);
      if (packs.isEmpty) return;
      _packs = packs;
      await _writeFile('index.json', res.bodyBytes);
    } catch (e) {
      Logs().w('Wumii stickers: unable to load the list', e);
    }
  }

  static List<WumiiStickerPack> _parse(Uint8List data) {
    try {
      final json = jsonDecode(utf8.decode(data)) as Map<String, Object?>;
      final packs = <WumiiStickerPack>[];
      for (final p in (json['packs'] as List).cast<Map<String, Object?>>()) {
        final packId = p['id'] as String;
        if (!_safe(packId)) continue;
        packs.add((
          id: packId,
          name: p['name'] as String? ?? packId,
          stickers: [
            for (final s
                in (p['stickers'] as List).cast<Map<String, Object?>>())
              if (_safe(s['id'] as String))
                WumiiSticker(packId, s['id'] as String, s['body'] as String),
          ],
        ));
      }
      return packs;
    } catch (e) {
      Logs().w('Wumii stickers: bad list', e);
      return const [];
    }
  }

  /// The animated picture, or the small still picture for the picker when
  /// [thumb] is true. Downloaded once, then kept on the device.
  static Future<Uint8List?> bytes(WumiiSticker sticker, {bool thumb = false}) {
    final path = '${sticker.pack}/${thumb ? 'thumbs/' : ''}${sticker.id}.webp';
    return _bytes[path] ??= _fetch(path).then((data) {
      if (data == null) _bytes.remove(path); // try again next time
      return data;
    });
  }

  static Future<Uint8List?> _fetch(String path) async {
    final saved = await _readFile(path);
    if (saved != null) return saved;
    try {
      final res = await http.get(_base.resolve(path));
      if (res.statusCode != 200) return null;
      await _writeFile(path, res.bodyBytes);
      return res.bodyBytes;
    } catch (e) {
      Logs().w('Wumii stickers: unable to download $path', e);
      return null;
    }
  }

  /// Downloads every picture in the background, so stickers show up at once
  /// later on.
  static Future<void> preload() async {
    for (final pack in await packs()) {
      for (final s in pack.stickers) {
        await bytes(s, thumb: true);
        await bytes(s);
      }
    }
  }

  // The browser keeps its own copy (HTTP cache), so files are only used on
  // phones and computers.
  static Future<File?> _file(String path) async {
    if (kIsWeb) return null;
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/wumii_stickers/$path');
  }

  static Future<Uint8List?> _readFile(String path) async {
    try {
      final file = await _file(path);
      if (file == null || !await file.exists()) return null;
      return await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeFile(String path, Uint8List data) async {
    try {
      final file = await _file(path);
      if (file == null) return;
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data);
    } catch (e) {
      Logs().w('Wumii stickers: unable to save $path', e);
    }
  }
}
