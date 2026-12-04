// SPDX-FileCopyrightText: 2026 ZUPI contributors
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/utils/matrix_sdk_extensions/flutter_matrix_dart_sdk_database/builder.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:matrix/matrix.dart';

/// ZUPI: the server is only a relay and deletes media after one day, so the
/// app saves received images on the phone right away and keeps them for as
/// long as the user chose in the chat settings.
enum MediaKeepDuration {
  none('不保留', '不自動下載，看過的圖片和檔案約 1 小時後從手機刪除'),
  day('1 天', '收到的圖片和檔案自動存到手機，保留 1 天'),
  week('1 週', '收到的圖片和檔案自動存到手機，保留 1 週'),
  month('1 個月', '收到的圖片和檔案自動存到手機，保留 1 個月'),
  year('1 年', '收到的圖片和檔案自動存到手機，保留 1 年'),
  forever('永久', '收到的圖片和檔案自動存到手機，永遠不刪除');

  final String label;
  final String description;
  const MediaKeepDuration(this.label, this.description);

  static MediaKeepDuration get current => MediaKeepDuration.values.firstWhere(
    (d) => d.name == AppSettings.mediaKeepDuration.value,
    orElse: () => MediaKeepDuration.year,
  );

  /// How long a saved file is kept, or null to keep it forever.
  Duration? get keepFor => switch (this) {
    none => const Duration(hours: 1),
    day => const Duration(days: 1),
    week => const Duration(days: 7),
    month => const Duration(days: 30),
    year => const Duration(days: 365),
    forever => null,
  };

  bool get autoDownload => this != none;
}

const _autoDownloadTypes = {
  MessageTypes.Image,
  MessageTypes.Sticker,
  MessageTypes.File,
  MessageTypes.Video,
  MessageTypes.Audio,
};

/// Downloads (and decrypts) the attachment (image or file) and its thumbnail
/// of [event] into the local file store, so it can still be shown after the server deleted it.
Future<void> autoSaveMedia(Event event) async {
  if (!PlatformInfos.isMobile) return;
  if (!MediaKeepDuration.current.autoDownload) return;
  if (event.status.isSending || event.status.isError) return;
  if (event.type != EventTypes.Sticker &&
      !(event.type == EventTypes.Message &&
          _autoDownloadTypes.contains(event.messageType))) {
    return;
  }
  try {
    if (event.hasThumbnail) {
      await event.downloadAndDecryptAttachment(getThumbnail: true);
    }
    await event.downloadAndDecryptAttachment();
    Logs().v('ZUPI: saved media of ${event.eventId} on this device');
  } catch (e, s) {
    Logs().w('ZUPI: could not save media of ${event.eventId}', e, s);
  }
}

/// Deletes saved media older than the chosen keep duration.
Future<void> cleanOldMedia() async {
  final keepFor = MediaKeepDuration.current.keepFor;
  if (keepFor == null) return;
  final dir = await getFileStorageLocation();
  if (dir == null || !await dir.exists()) return;
  final now = DateTime.now();
  var deleted = 0;
  await for (final entity in dir.list()) {
    if (entity is! File) continue;
    try {
      final stat = await entity.stat();
      if (now.difference(stat.modified) > keepFor) {
        await entity.delete();
        deleted++;
      }
    } on FileSystemException {
      // Removed meanwhile, ignore.
    }
  }
  if (deleted > 0) Logs().v('ZUPI: deleted $deleted old media files');
}

DateTime? _lastClean;

/// Runs [cleanOldMedia] at most every 10 minutes.
void cleanOldMediaThrottled() {
  final last = _lastClean;
  final now = DateTime.now();
  if (last != null && now.difference(last) < const Duration(minutes: 10)) {
    return;
  }
  _lastClean = now;
  unawaited(cleanOldMedia());
}
