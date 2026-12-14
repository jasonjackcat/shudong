// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/utils/date_time_extension.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

/// Wumii: call records in a chat. Every call starts with a ring
/// (the MSC4075 call notification event), so the ring is shown in the chat
/// as "Nicole 撥打了視訊通話 · 21:29".
extension WumiiCallRecordEvent on Event {
  bool get isWumiiCallRecord => type == RtcNotificationContent.eventType;

  /// true = video, false = voice, null = not said in the ring.
  bool? get wumiiCallIsVideo =>
      switch (content.tryGet<String>('m.call.intent')) {
        'video' => true,
        'audio' || 'voice' => false,
        _ => null,
      };
}

class WumiiCallRecord extends StatelessWidget {
  final Event event;

  const WumiiCallRecord(this.event, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = ShudongStrings.of(context);
    final isVideo = event.wumiiCallIsVideo;
    final own = event.senderId == event.room.client.userID;
    final who = own
        ? strings.callRecordYou
        : event.senderFromMemoryOrFallback.calcDisplayname();
    final text =
        '${strings.callRecord(who, isVideo)} · '
        '${event.originServerTs.localizedTimeShort(context)}';
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Material(
          color: theme.colorScheme.surfaceContainerHigh,
          shape: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isVideo == true
                      ? Icons.videocam_outlined
                      : Icons.call_outlined,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
