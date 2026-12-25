// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/matrix_live_kit_calls/matrix_live_kit_call.dart';
import 'package:fluffychat/widgets/avatar.dart';
import 'package:fluffychat/widgets/pulsating_widget.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

class IncomingCallDialog extends StatefulWidget {
  final Event event;
  const IncomingCallDialog({required this.event, super.key});

  @override
  State<IncomingCallDialog> createState() => _IncomingCallDialogState();
}

class _IncomingCallDialogState extends State<IncomingCallDialog> {
  final AudioPlayer _player = AudioPlayer();

  StreamSubscription? _onSync;

  @override
  void initState() {
    _initAudioPlayer();
    // Wumii: also check every 2 seconds, not only after a sync, and always
    // look at the chat as it is now (client.getRoomById), so ringing stops
    // as soon as the call is answered on another device.
    _onSync = widget.event.room.client.onSync.stream.listen((_) => _check());
    _checkTimer = Timer.periodic(const Duration(seconds: 2), (_) => _check());
    final timeout =
        widget.event.tryParseRtcNotificationContent()?.lifetime ??
        RtcNotificationContent.defaultLifetime;
    Future.delayed(timeout).then((_) {
      if (!mounted) return;
      _close();
    });
    super.initState();
  }

  bool _closed = false;
  Timer? _checkTimer;
  bool _sawActiveCall = false;
  final DateTime _ringStarted = DateTime.now();

  void _check() {
    if (!mounted || _closed) return;
    final client = widget.event.room.client;
    final room = client.getRoomById(widget.event.roomId!) ?? widget.event.room;
    if (!room.hasActiveMatrixRtcCall) {
      // Wumii: the caller's call member event can arrive after the ring, so
      // only stop ringing once the call was seen, or after a grace period.
      if (!_sawActiveCall &&
          DateTime.now().difference(_ringStarted) <
              const Duration(seconds: 15)) {
        return;
      }
      Logs().i('The other party has ended the call');
      _close();
      return;
    }
    _sawActiveCall = true;
    if (room.getActiveMatrixRtcMembers().any(
      (member) =>
          member.senderId == client.userID &&
          member.deviceId != client.deviceID,
    )) {
      Logs().i('User has accepted the call on a different device');
      _close();
    }
  }

  /// Wumii: stop the ring sound right away. The dialog (and the sound with
  /// it) only goes away after its closing animation, and a browser tab in
  /// the background draws no animation, so the web kept ringing after the
  /// call was answered on the phone.
  void _close([bool? joinCall]) {
    if (_closed) return;
    _closed = true;
    _onSync?.cancel();
    _checkTimer?.cancel();
    _player.stop();
    // Close this dialog, not whatever is on top: with two ring dialogs open,
    // pop() closed the other one and this one stayed on screen.
    final route = ModalRoute.of(context);
    if (route == null || route.isCurrent) {
      Navigator.of(context).pop(joinCall);
    } else if (route.isActive) {
      Navigator.of(context).removeRoute(route);
    }
  }

  Future<void> _initAudioPlayer() async {
    await _player.setAsset('assets/sounds/call_ring.mp3');
    await _player.setLoopMode(.one);
    if (_closed) return;
    await _player.play();
  }

  @override
  void dispose() {
    _onSync?.cancel();
    _checkTimer?.cancel();
    _player.stop();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayname = widget.event.room.getLocalizedDisplayname();
    final avatar = widget.event.room.avatar;
    final theme = Theme.of(context);
    return AlertDialog(
      title: Center(child: Text(L10n.of(context).incomingCall)),
      content: Column(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          PulsatingWidget(
            spreadRadius: 10.0,
            color: theme.colorScheme.primary,
            child: Avatar(mxContent: avatar, name: displayname),
          ),
          Text(displayname, textAlign: .center),
        ],
      ),
      actionsAlignment: .spaceEvenly,
      actions: [
        IconButton(
          style: IconButton.styleFrom(
            fixedSize: Size.fromRadius(24),
            elevation: theme.appBarTheme.elevation ?? 4,
            shadowColor: theme.appBarTheme.shadowColor,
            backgroundColor: Colors.red.shade700,
            foregroundColor: Colors.white,
          ),
          icon: Icon(Icons.call_end_outlined),
          onPressed: () => _close(false),
        ),
        IconButton(
          style: IconButton.styleFrom(
            fixedSize: Size.fromRadius(24),
            elevation: theme.appBarTheme.elevation ?? 4,
            shadowColor: theme.appBarTheme.shadowColor,
            backgroundColor: Colors.green.shade700,
            foregroundColor: Colors.white,
          ),
          icon: Icon(Icons.call_outlined),
          onPressed: () => _close(true),
        ),
      ],
    );
  }
}
