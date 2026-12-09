// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

/// Wumii: the server deletes pictures, files and voice messages after a
/// day without use (media_retention). Downloading one then fails with
/// M_NOT_FOUND; remember it so the message shows "已過期".
abstract class WumiiMediaExpiry {
  static final ValueNotifier<Set<String>> expired = ValueNotifier({});

  static String? _key(Event event) => event.attachmentMxcUrl?.toString();

  static bool isExpired(Event event) =>
      expired.value.contains(_key(event) ?? '');

  static bool isExpiredError(Object error) =>
      error is MatrixException && error.error == MatrixError.M_NOT_FOUND;

  static void markExpired(Event event) {
    final key = _key(event);
    if (key == null || expired.value.contains(key)) return;
    expired.value = {...expired.value, key};
  }

  /// Downloads like [download], but turns a deleted file into
  /// [WumiiMediaExpiredException] (shown as "已過期").
  static Future<T> guard<T>(Event event, Future<T> Function() download) async {
    try {
      return await download();
    } catch (e) {
      if (isExpiredError(e)) {
        markExpired(event);
        throw WumiiMediaExpiredException();
      }
      rethrow;
    }
  }
}

class WumiiMediaExpiredException implements Exception {}

/// Row shown instead of a deleted file or voice message.
class WumiiExpiredMediaTile extends StatelessWidget {
  final String label;
  final Color color;

  const WumiiExpiredMediaTile({
    required this.label,
    required this.color,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final strings = ShudongStrings.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          CircleAvatar(
            backgroundColor: color.withAlpha(32),
            child: Icon(Icons.hide_source_outlined, color: color),
          ),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
                Text(
                  strings.mediaExpiredHint,
                  style: TextStyle(color: color, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
