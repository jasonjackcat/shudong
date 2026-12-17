// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:fluffychat/shudong/wumii_stickers.dart';
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart';

/// Wumii Keep: a private, encrypted room only the owner is in.
///
/// Text and stickers in Keep are ordinary messages (they never expire).
/// Photos and files are NOT stored with chat media (which the server deletes
/// after 7 days without views): they are encrypted on the phone and uploaded
/// to the server's separate Keep storage (`/_synapse/client/wumii/keep`).
/// The message only carries the file's id and its decryption key, under
/// [fileKey]. Keep has its own capacity, set by the user's plan.
abstract class WumiiKeep {
  /// Account data that remembers which room is Keep.
  static const String accountDataType = 'app.wumii.keep';

  /// Message content field for a file stored in Keep storage.
  static const String fileKey = 'app.wumii.keep_file';

  /// Message content field saying where a saved message came from.
  static const String fromKey = 'app.wumii.keep_from';

  static String? roomIdOf(Client client) {
    final id = client.accountData[accountDataType]?.content['room_id'];
    return id is String ? id : null;
  }

  static bool isKeepRoom(Room room) => roomIdOf(room.client) == room.id;

  static Map<String, Object?>? fileOf(Event event) {
    final f = event.content[fileKey];
    return f is Map ? Map<String, Object?>.from(f) : null;
  }

  /// The Keep room, created the first time it is needed.
  static Future<Room> room(Client client) async {
    final id = roomIdOf(client);
    if (id != null) {
      final existing = client.getRoomById(id);
      if (existing != null && existing.membership == Membership.join) {
        return existing;
      }
    }
    final roomId = await client.createRoom(
      name: 'Keep',
      preset: CreateRoomPreset.privateChat,
      initialState: [
        StateEvent(
          type: EventTypes.Encryption,
          stateKey: '',
          content: {'algorithm': AlgorithmTypes.megolmV1AesSha2},
        ),
      ],
    );
    await client.setAccountData(client.userID!, accountDataType, {
      'room_id': roomId,
    });
    if (client.getRoomById(roomId) == null) {
      await client.waitForRoomInSync(roomId, join: true);
    }
    final room = client.getRoomById(roomId)!;
    // Keep sits at the top of the chat list.
    try {
      await room.addTag(TagType.favourite);
    } catch (e, s) {
      Logs().w('Could not pin Keep', e, s);
    }
    return room;
  }

  /// Loads Keep's whole history into a timeline. The returned items are the
  /// current version of each message (edits applied), newest first.
  static Future<Timeline> timeline(
    Room keep, {
    void Function()? onUpdate,
  }) async {
    final timeline = await keep.getTimeline(onUpdate: onUpdate);
    var guard = 0;
    while (timeline.canRequestHistory && guard++ < 50) {
      await timeline.requestHistory(historyCount: 100);
    }
    return timeline;
  }

  static List<Event> items(Timeline timeline) => timeline.events
      .where(
        (e) =>
            e.type == EventTypes.Message &&
            !e.redacted &&
            e.relationshipType != RelationshipTypes.edit,
      )
      .map((e) => e.getDisplayEvent(timeline))
      .toList();

  /// Deletes a Keep item: its file (if any) and the message.
  static Future<void> deleteItem(Room keep, Event event) async {
    if (fileOf(event) != null) await deleteFile(keep.client, event);
    await event.redactEvent();
    final meta = WumiiKeepMeta.of(keep);
    if (meta.pinned.contains(event.eventId) ||
        meta.collections.any((c) => c.items.contains(event.eventId))) {
      meta.removeItem(event.eventId);
      await meta.save(keep);
    }
  }

  /// A Keep item turned into something the forward dialog can send: files
  /// are downloaded and decrypted (Keep storage is private), text is copied.
  static Future<Object> forwardable(Client client, Event event) async {
    if (fileOf(event) != null) {
      final bytes = await download(client, event);
      final info = event.content['info'];
      return MatrixFile.fromMimeType(
        bytes: bytes,
        name: event.body,
        mimeType: info is Map ? info['mimetype'] as String? : null,
      );
    }
    return Map<String, Object?>.from(event.content)
      ..remove('m.relates_to')
      ..remove('m.new_content')
      ..remove(fromKey);
  }

  // ---------- server ----------

  static Uri _uri(Client client, String path) =>
      client.homeserver!.resolve('/_synapse/client/wumii/$path');

  static Map<String, String> _auth(Client client) => {
    'Authorization': 'Bearer ${client.accessToken}',
  };

  static Future<String> _upload(Client client, Uint8List data) async {
    final resp = await client.httpClient.post(
      _uri(client, 'keep/upload'),
      headers: {..._auth(client), 'Content-Type': 'application/octet-stream'},
      body: data,
    );
    if (resp.statusCode == 413) {
      final code = _errcode(resp);
      throw code == 'WUMII_KEEP_FULL'
          ? const WumiiKeepFullException()
          : const WumiiKeepTooLargeException();
    }
    if (resp.statusCode != 200) {
      throw Exception('Keep upload failed (${resp.statusCode})');
    }
    return (jsonDecode(resp.body) as Map)['id'] as String;
  }

  static String? _errcode(http.Response resp) {
    try {
      return (jsonDecode(resp.body) as Map)['errcode'] as String?;
    } catch (_) {
      return null;
    }
  }

  static final Map<String, Uint8List> _cache = {};

  /// Downloads and decrypts a Keep file. Kept in memory for this app run.
  static Future<Uint8List> download(Client client, Event event) async {
    final f = fileOf(event)!;
    final id = f['id'] as String;
    final cached = _cache[id];
    if (cached != null) return cached;
    final resp = await client.httpClient.get(
      _uri(client, 'keep/file/$id'),
      headers: _auth(client),
    );
    if (resp.statusCode != 200) {
      throw Exception('Keep download failed (${resp.statusCode})');
    }
    final plain = await client.nativeImplementations.decryptFile(
      EncryptedFile(
        data: resp.bodyBytes,
        k: f['k'] as String,
        iv: f['iv'] as String,
        sha256: f['sha256'] as String,
      ),
    );
    if (plain == null) throw Exception('Keep file is damaged');
    if (plain.length < 8 * 1024 * 1024) {
      if (_cache.length > 40) _cache.remove(_cache.keys.first);
      _cache[id] = plain;
    }
    return plain;
  }

  /// Deletes a Keep file from the server (frees capacity).
  static Future<void> deleteFile(Client client, Event event) async {
    final id = fileOf(event)?['id'];
    if (id is! String) return;
    final resp = await client.httpClient.delete(
      _uri(client, 'keep/file/$id'),
      headers: _auth(client),
    );
    if (resp.statusCode != 200 && resp.statusCode != 404) {
      throw Exception('Keep delete failed (${resp.statusCode})');
    }
    _cache.remove(id);
  }

  // ---------- sending ----------

  /// Puts a file into Keep: encrypts it here, uploads it to Keep storage and
  /// sends a message pointing to it.
  static Future<void> sendFile(
    Room keep,
    MatrixFile file, {
    Map<String, Object?>? extraContent,
  }) async {
    final client = keep.client;
    final encrypted = await encryptFile(file.bytes);
    final id = await _upload(client, encrypted.data);
    await keep.sendEvent({
      'msgtype': file.msgType,
      'body': file.name,
      'filename': file.name,
      'info': {...file.info, 'size': file.bytes.length},
      ...?extraContent,
      fileKey: {
        'id': id,
        'k': encrypted.k,
        'iv': encrypted.iv,
        'sha256': encrypted.sha256,
      },
    });
  }

  /// Saves chat messages into Keep, oldest first. Returns how many.
  static Future<int> saveEvents(Client client, List<Event> events) async {
    final keep = await room(client);
    final sorted = [...events]
      ..sort((a, b) => a.originServerTs.compareTo(b.originServerTs));
    var saved = 0;
    for (final event in sorted) {
      if (event.redacted) continue;
      final from = {
        'sender': event.senderFromMemoryOrFallback.calcDisplayname(),
        'room': event.room.getLocalizedDisplayname(),
        'ts': event.originServerTs.millisecondsSinceEpoch,
      };
      if (fileOf(event) != null) {
        // Already a Keep file (e.g. saved again): copy as is.
        await keep.sendEvent(_plainContent(event)..[fromKey] = from);
      } else if (event.hasAttachment && WumiiStickers.of(event) == null) {
        final file = await event.downloadAndDecryptAttachment();
        final mime = event.attachmentMimetype;
        await sendFile(
          keep,
          MatrixFile.fromMimeType(
            bytes: file.bytes,
            name: _fileName(event, mime),
            mimeType: mime.isEmpty ? null : mime,
          ),
          extraContent: {
            if (event.content['info'] is Map)
              'info': {
                ...Map<String, Object?>.from(event.content['info'] as Map)
                  ..remove('thumbnail_file')
                  ..remove('thumbnail_url')
                  ..remove('thumbnail_info'),
                'size': file.bytes.length,
              },
            fromKey: from,
          },
        );
      } else {
        await keep.sendEvent(_plainContent(event)..[fromKey] = from);
      }
      saved++;
    }
    return saved;
  }

  /// The original file name, or a made-up one when the message has none.
  static String _fileName(Event event, String mime) {
    for (final key in ['filename', 'body']) {
      final v = event.content[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    final ext = mime.contains('/') ? mime.split('/').last : 'bin';
    final ts = event.originServerTs;
    final stamp =
        '${ts.year}${ts.month.toString().padLeft(2, '0')}'
        '${ts.day.toString().padLeft(2, '0')}-'
        '${ts.hour.toString().padLeft(2, '0')}'
        '${ts.minute.toString().padLeft(2, '0')}';
    return 'wumii-$stamp.$ext';
  }

  static Map<String, Object?> _plainContent(Event event) {
    final content = Map<String, Object?>.from(event.content)
      ..remove('m.relates_to')
      ..remove('m.new_content');
    // Drop the "> quoted reply" lines the reply fallback adds.
    if (event.inReplyToEventId() != null) {
      final body = content['body'];
      if (body is String) {
        content['body'] = body
            .split('\n')
            .skipWhile((l) => l.startsWith('>'))
            .skipWhile((l) => l.isEmpty)
            .join('\n');
      }
      content.remove('format');
      content.remove('formatted_body');
    }
    return content;
  }
}

/// Keep's pins and collections, stored as the Keep room's account data
/// (private to the owner; it holds only item ids and collection names).
class WumiiKeepMeta {
  static const String type = 'app.wumii.keep_meta';

  final List<String> pinned;
  final List<WumiiKeepCollection> collections;

  WumiiKeepMeta({required this.pinned, required this.collections});

  factory WumiiKeepMeta.of(Room keep) {
    final c = keep.roomAccountData[type]?.content ?? const {};
    final pinned = c['pinned'];
    final cols = c['collections'];
    return WumiiKeepMeta(
      pinned: pinned is List ? pinned.whereType<String>().toList() : [],
      collections: cols is List
          ? cols
                .whereType<Map>()
                .map(
                  (m) => WumiiKeepCollection(
                    id: '${m['id']}',
                    name: '${m['name']}',
                    items: m['items'] is List
                        ? (m['items'] as List).whereType<String>().toList()
                        : [],
                  ),
                )
                .toList()
          : [],
    );
  }

  Map<String, Object?> toJson() => {
    'pinned': pinned,
    'collections': [
      for (final c in collections)
        {'id': c.id, 'name': c.name, 'items': c.items},
    ],
  };

  Future<void> save(Room keep) async {
    final json = toJson();
    // Show the change right away; the server copy comes back with the sync.
    keep.roomAccountData[type] = BasicEvent(type: type, content: json);
    await keep.client.setAccountDataPerRoom(
      keep.client.userID!,
      keep.id,
      type,
      json,
    );
  }

  /// Forget a deleted item.
  void removeItem(String eventId) {
    pinned.remove(eventId);
    for (final c in collections) {
      c.items.remove(eventId);
    }
  }
}

class WumiiKeepCollection {
  final String id;
  String name;
  final List<String> items;

  WumiiKeepCollection({
    required this.id,
    required this.name,
    required this.items,
  });
}

/// What kind of Keep item, for the category tabs.
enum WumiiKeepKind { photo, link, file, text, other }

extension WumiiKeepItem on Event {
  WumiiKeepKind get keepKind {
    if (WumiiStickers.of(this) != null) return WumiiKeepKind.other;
    switch (messageType) {
      case MessageTypes.Image:
      case MessageTypes.Video:
        return WumiiKeepKind.photo;
      case MessageTypes.File:
      case MessageTypes.Audio:
        return WumiiKeepKind.file;
      case MessageTypes.Text:
      case MessageTypes.Notice:
      case MessageTypes.Emote:
        return _linkPattern.hasMatch(body)
            ? WumiiKeepKind.link
            : WumiiKeepKind.text;
    }
    return WumiiKeepKind.other;
  }

  /// Where a saved message came from, if it was saved from a chat.
  String? get keepFrom {
    final f = content[WumiiKeep.fromKey];
    if (f is! Map) return null;
    final sender = f['sender'];
    final room = f['room'];
    if (sender is String && room is String && sender != room) {
      return '$sender · $room';
    }
    return sender is String ? sender : null;
  }

  /// When it was first put into Keep (or the original time for saved
  /// messages).
  DateTime get keepTime {
    final f = content[WumiiKeep.fromKey];
    final ts = f is Map ? f['ts'] : null;
    return ts is int ? DateTime.fromMillisecondsSinceEpoch(ts) : originServerTs;
  }
}

final RegExp _linkPattern = RegExp(r'https?://\S+', caseSensitive: false);

class WumiiKeepFullException implements Exception {
  const WumiiKeepFullException();
}

class WumiiKeepTooLargeException implements Exception {
  const WumiiKeepTooLargeException();
}

/// The user's plan as the server sees it.
class WumiiPlan {
  final String plan;
  final String planName;
  final DateTime? expires;
  final int keepUsed;
  final int keepLimit;
  final int? dailyLimit;

  /// Plans the app sells (from the server, so numbers follow wumii-plans.json).
  final List<({String name, int keepLimit, int? dailyLimit})> offers;

  const WumiiPlan({
    required this.plan,
    required this.planName,
    required this.expires,
    required this.keepUsed,
    required this.keepLimit,
    required this.dailyLimit,
    this.offers = const [],
  });

  /// Null when the server has no plans module (older server) or fails.
  static Future<WumiiPlan?> fetch(Client client) async {
    try {
      final resp = await client.httpClient
          .get(WumiiKeep._uri(client, 'plan'), headers: WumiiKeep._auth(client))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final j = jsonDecode(resp.body) as Map;
      final exp = j['expires_ts'];
      return WumiiPlan(
        plan: j['plan'] as String,
        planName: j['plan_name'] as String? ?? j['plan'] as String,
        expires: exp is int ? DateTime.fromMillisecondsSinceEpoch(exp) : null,
        keepUsed: (j['keep_used'] as num?)?.toInt() ?? 0,
        keepLimit: (j['keep_limit'] as num?)?.toInt() ?? 0,
        dailyLimit: (j['daily_limit'] as num?)?.toInt(),
        offers: [
          for (final o in (j['offers'] as List? ?? const []))
            if (o is Map)
              (
                name: o['name'] as String? ?? o['id'] as String? ?? '',
                keepLimit: (o['keep_bytes'] as num?)?.toInt() ?? 0,
                dailyLimit: (o['daily_bytes'] as num?)?.toInt(),
              ),
        ],
      );
    } catch (e) {
      Logs().w('Could not load Wumii plan', e);
      return null;
    }
  }
}
