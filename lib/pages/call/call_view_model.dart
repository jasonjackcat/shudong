// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/shudong/call_access.dart';
import 'package:fluffychat/utils/error_reporter.dart';
import 'package:fluffychat/utils/matrix_live_kit_calls/call_keys_event_content.dart';
import 'package:fluffychat/utils/matrix_live_kit_calls/matrix_live_kit_call.dart';
import 'package:fluffychat/utils/matrix_live_kit_calls/matrix_live_kit_call_member.dart';
import 'package:fluffychat/utils/notifications/call_kit_params.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/utils/position_from_build_context.dart';
import 'package:fluffychat/widgets/future_loading_dialog.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:just_audio/just_audio.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Wumii: camera resolution for calls (see the room options below).
const _wumiiCameraOptions = lk.CameraCaptureOptions(
  params: lk.VideoParametersPresets.h540_169,
);

class CallViewModelState {
  lk.Room? room;
  lk.LocalVideoTrack? localVideoTrack;
  bool startWithAudio = true;
  bool isLoading = false;
  Object? error;
  String? focusedTrack;
}

class CallViewModel extends ValueNotifier<CallViewModelState> {
  final Room room;
  Timeline? timeline;
  final AudioPlayer _audioPlayer = AudioPlayer();
  DateTime? startTime;
  StreamSubscription? _onCallEncryptionKeysSub, _onCallMembersChanged;
  Timer? _resendCallMemberState;
  bool waitForOtherSide = false;

  /// Wumii: set once the other person of a one-to-one call has hung up, so
  /// the call screen can end the call here too.
  bool _otherSideHungUp = false;

  /// Wumii: the call ended because nobody answered.
  bool noAnswer = false;
  bool _autoHangUpTaken = false;
  String? callKitId;

  Set<String> _lastSharedParticipants = {};
  DateTime? _keyCreatedAt;
  Uint8List? _lastKey;

  lk.BaseKeyProvider? _keyProvider;

  CallViewModel({required this.room}) : super(CallViewModelState()) {
    _init();
  }

  void setFocusedTrack(String trackId) {
    Logs().d('Set focus on', trackId);
    if (value.focusedTrack == trackId) {
      value.focusedTrack = null;
    } else {
      value.focusedTrack = trackId;
    }
    notifyListeners();
  }

  Future<void> _onCallEncryptionKeys(CallKeysEvent event) async {
    final callKeys = event.callKeysContent;
    final keyProvider = _keyProvider;
    if (keyProvider == null) {
      ErrorReporter(
        null,
        'Received a new key but the keyProvider is not ready yet!',
      ).onErrorCallback(Exception(), StackTrace.current);
      return;
    }
    final knownCallId = room.ownMatrixRtcMembership?.callId;
    if (callKeys.roomId != room.id ||
        (knownCallId != null && callKeys.session.callId != knownCallId)) {
      Logs().d('Received call key for wrong group call.');
      return;
    }

    await keyProvider.setRawKey(
      base64Decode(callKeys.keys.key),
      participantId: '${event.sender}:${callKeys.member.claimedDeviceId}',
      keyIndex: callKeys.keys.index,
    );
  }

  Future<void> _createKeyAndShare() async {
    final liveKitRoom = value.room;
    if (liveKitRoom == null) return;

    final ownMemberId = '${room.client.userID}:${room.client.deviceID}';

    final currentParticipants =
        room
            .getActiveMatrixRtcMembers()
            .map((member) => member.membershipId)
            .whereType<String>()
            .toSet()
          ..remove(ownMemberId);

    if (setEquals(currentParticipants, _lastSharedParticipants) &&
        currentParticipants.isNotEmpty) {
      Logs().d(
        'Participant list has not changed. No need to share keys again!',
      );
      return;
    }

    var index = liveKitRoom.roomOptions.encryption!.keyProvider.getLatestIndex(
      ownMemberId,
    );

    final keyCreatedAt = _keyCreatedAt;
    final canJustForwardToNewUsers =
        keyCreatedAt != null &&
        DateTime.now().difference(keyCreatedAt).inSeconds < 15 &&
        _lastSharedParticipants.difference(currentParticipants).isEmpty;

    late final Uint8List key;
    if (_lastKey == null || !canJustForwardToNewUsers) {
      // Key generation
      final rng = Random.secure();
      key = Uint8List(16);
      key.setAll(0, Iterable.generate(key.length, (i) => rng.nextInt(256)));
      if (_lastKey != null) index = (index + 1) % 256;

      await liveKitRoom.roomOptions.encryption!.keyProvider.setRawKey(
        key,
        keyIndex: index,
        participantId: ownMemberId,
      );
      _keyCreatedAt = DateTime.now();
      _lastKey = key;
      if (_lastKey != null) {
        await liveKitRoom.e2eeManager?.setKeyIndex(
          index,
          participantIdentity: ownMemberId,
        );
      }
    } else {
      key = _lastKey!;
    }

    final forwardParticipants = canJustForwardToNewUsers
        ? currentParticipants.difference(_lastSharedParticipants)
        : currentParticipants;
    final deviceKeys = <DeviceKeys>[];
    for (final membershipId in forwardParticipants) {
      final membershipParts = membershipId.split(':');
      final deviceId = membershipParts.removeLast();
      final userId = membershipParts.join(':');
      final keys = room.client.userDeviceKeys[userId]?.deviceKeys[deviceId];
      if (keys == null) {
        Logs().w('No device keys found for $membershipId');
        continue;
      }
      deviceKeys.add(keys);
    }

    _lastSharedParticipants = currentParticipants;
    await room.shareMatrixRtcCallKey(
      key: key,
      index: index,
      memberId: ownMemberId,
      deviceKeys: deviceKeys,
    );
  }

  Future<void> _init() async {
    _onCallEncryptionKeysSub = room.client.onCallEncryptionKeys.listen(
      _onCallEncryptionKeys,
    );

    await WakelockPlus.enable();
    await lk.LiveKitClient.initialize();

    // kHKDF matches the key derivation used by element-web's LiveKit JS SDK
    final keyProviderOptions = rtc.KeyProviderOptions(
      sharedKey: false,
      ratchetSalt: Uint8List.fromList('LKFrameEncryptionKey'.codeUnits),
      ratchetWindowSize: 0,
      discardFrameWhenCryptorNotReady: true,
      keyDerivationAlgorithm: rtc.KeyDerivationAlgorithm.kHKDF,
      keyRingSize: 255,
    );
    final nativeKeyProvider = await rtc.frameCryptorFactory
        .createDefaultKeyProvider(keyProviderOptions);
    final baseKeyProvider = _keyProvider = lk.BaseKeyProvider(
      nativeKeyProvider,
      keyProviderOptions,
    );

    final liveKitRoom = value.room = lk.Room(
      roomOptions: lk.RoomOptions(
        adaptiveStream: true,
        dynacast: true,
        defaultAudioCaptureOptions: lk.AudioCaptureOptions(
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true,
          highPassFilter: true,
        ),
        defaultScreenShareCaptureOptions: lk.ScreenShareCaptureOptions(
          useiOSBroadcastExtension: PlatformInfos.isIOS,
        ),
        // Wumii: no speakerOn here. LiveKit applies it on connect and it
        // overrode the earpiece chosen for voice calls in connect().
        // Wumii: one-to-one calls, mostly on mobile data. The default sends
        // three copies of the camera (180p + 360p + 720p, about 2.3 Mbps),
        // which clogs the upload, so video stutters and the voice lags
        // behind. Send 540p (max 700 kbps) plus one small 180p copy for
        // weak connections.
        defaultCameraCaptureOptions: _wumiiCameraOptions,
        defaultVideoPublishOptions: const lk.VideoPublishOptions(
          simulcast: true,
          videoEncoding: lk.VideoEncoding(
            maxBitrate: 700 * 1000,
            maxFramerate: 24,
          ),
          videoSimulcastLayers: [lk.VideoParametersPresets.h180_169],
        ),
        encryption: lk.E2EEOptions(keyProvider: baseKeyProvider),
      ),
    );

    liveKitRoom.events.on<lk.ParticipantConnectedEvent>((event) async {
      if (event.participant.identity ==
          liveKitRoom.localParticipant?.identity) {
        return;
      }
      if (waitForOtherSide) {
        waitForOtherSide = false;
        await _audioPlayer.stop();
        final callKitId = this.callKitId;
        if (callKitId != null) {
          await FlutterCallkitIncoming.setCallConnected(callKitId);
        }
        _keepTelecomOnSpeaker();
      }
      _playJoinSound();
    });

    liveKitRoom.events.on<lk.ParticipantDisconnectedEvent>((event) {
      _playLeaveSound();
      _hangUpWhenOtherSideLeft();
    });

    liveKitRoom.events.on<lk.TrackE2EEStateEvent>((event) {
      if (event.state == .kOk || event.state == .kNew) {
        Logs().i(
          'E2EE event from ${event.participant} (${event.publication})',
          event.state,
        );
        return;
      }
      if (event.state == .kMissingKey) {
        Logs().d('Waiting for call key...', event);
        return;
      }
      Logs().e('LiveKit E2EE Error', event);
    });

    liveKitRoom.addListener(notifyListeners);

    final directIntent = WumiiCallAccess.takeDirectStart(room.id);
    if (room.isDirectChat && room.hasActiveMatrixRtcCall) {
      await connect();
    } else if (directIntent != null) {
      // Wumii: voice or video button in the chat, call right away.
      if (directIntent == .video) {
        value.localVideoTrack = await _tryCreateCameraTrack();
        value.localVideoTrack?.addListener(notifyListeners);
      }
      await connect();
    } else {
      value.localVideoTrack = await _tryCreateCameraTrack();
      if (room.getActiveMatrixRtcMembers().firstOrNull?.callIntent == .voice) {
        value.localVideoTrack?.mute();
      }
      value.localVideoTrack?.addListener(notifyListeners);
      notifyListeners();
    }
  }

  Future<void> togglePreviewCamera() async {
    final track = value.localVideoTrack;
    if (track == null) return;
    if (!track.muted) {
      await track.mute();
      return;
    }
    track.removeListener(notifyListeners);
    await track.stop();
    value.localVideoTrack = await _tryCreateCameraTrack();
    value.localVideoTrack?.addListener(notifyListeners);

    notifyListeners();
  }

  void togglePreviewMic() {
    value.startWithAudio = !value.startWithAudio;
    notifyListeners();
  }

  bool participantRaisedHand(String matrixId) {
    final timeline = this.timeline;
    if (timeline == null) return false;
    return room.participantRaisedHandInMatrixRtcCall(matrixId, timeline);
  }

  Future<void> _onNewTimelineEvent(int i) async {
    final event = timeline?.events[i];
    if (event == null) return;
    switch (event.type) {
      case 'io.element.call.reaction':
        Logs().d(
          'Call reactions are not yet handled',
          event.content.tryGet<String>('emoji'),
        );
        // TODO: handle reaction
        break;
      case EventTypes.Reaction:
        final reactedEvent = await timeline!.getEventById(
          event.relationshipEventId!,
        );
        if (reactedEvent != null &&
            reactedEvent.type == MatrixRtcCallMember.eventType &&
            event.senderId == reactedEvent.senderId &&
            event.content
                    .tryGetMap<String, Object?>('m.relates_to')
                    ?.tryGet<String>('key') ==
                '🖐️') {
          Logs().d('User raised hand!');
          _playRaiseHandSound();
          notifyListeners();
        }
        break;
      case EventTypes.Redaction:
        notifyListeners();
        break;
    }
  }

  /// Returns null when no camera is available, so calls still work audio-only.
  Future<lk.LocalVideoTrack?> _tryCreateCameraTrack() async {
    try {
      return await lk.LocalVideoTrack.createCameraTrack(_wumiiCameraOptions);
    } on lk.TrackCreateException catch (e) {
      Logs().w('Unable to create camera track', e);
      return null;
    }
  }

  Future<void> connect() async {
    try {
      value.isLoading = true;
      notifyListeners();
      final playWaitingSound =
          !room.hasActiveMatrixRtcCall && room.isDirectChat;

      final intent =
          room.getActiveMatrixRtcMembers().firstOrNull?.callIntent ??
          (value.localVideoTrack?.muted == false ? .video : .voice);
      if (PlatformInfos.isMobile) {
        // Wumii: voice calls start on the earpiece like a normal phone call
        // (both for the caller and for the person who answers), video calls
        // on the loudspeaker. The screen turns off at the ear, and the
        // speaker button switches to the loudspeaker. Wired and Bluetooth
        // headsets still come first.
        await lk.AudioManager.instance.setSpeakerOutputPreferred(
          intent == .video,
        );
        _updateProximity();
      }

      timeline = await room.getTimeline(onInsert: _onNewTimelineEvent);
      final credentials = await room.joinMatrixRtcCall(intent: intent);
      _onCallMembersChanged = room.client.onSync.stream
          .where(
            (syncUpdate) => [
              ...?syncUpdate.rooms?.join?[room.id]?.timeline?.events,
              ...?syncUpdate.rooms?.join?[room.id]?.state,
            ].any((event) => event.type == MatrixRtcCallMember.eventType),
          )
          .listen((_) {
            notifyListeners();
            _createKeyAndShare();
          });
      await _createKeyAndShare();

      final startWithVideo =
          !(value.localVideoTrack?.muted ?? intent == .voice);
      final startWithAudio = value.startWithAudio;
      await value.localVideoTrack?.stop();
      await value.localVideoTrack?.dispose();
      value.localVideoTrack = null;
      final liveKitRoom = value.room;
      // Call was hung up while we were connecting.
      if (liveKitRoom == null) return;
      await liveKitRoom.connect(
        credentials.url,
        credentials.jwt,
        fastConnectOptions: lk.FastConnectOptions(
          microphone: lk.TrackOption(
            track: startWithAudio ? await lk.LocalAudioTrack.create() : null,
          ),
          camera: lk.TrackOption(
            track: startWithVideo ? await _tryCreateCameraTrack() : null,
          ),
        ),
      );

      _resendCallMemberState?.cancel();
      _resendCallMemberState = Timer.periodic(const Duration(hours: 1), (_) {
        final ownMembership = room.ownMatrixRtcMembership;
        if (ownMembership == null) {
          _resendCallMemberState?.cancel();
          return;
        }
        room.setMatrixRtcMembershipState(
          ownMembership.fociPreferred,
          intent: intent,
        );
      });
      _keepDelayedLeave(intent);
      startTime = DateTime.now();

      if (PlatformInfos.isMobile) {
        // Wumii: a call left over from a crash can still be in this list
        // for the same room, and picking it meant the speaker could not be
        // switched on for the call that was really answered. Take the
        // newest one, preferring a call that was answered.
        final roomCalls = (await FlutterCallkitIncoming.activeCalls())
            .where(
              (call) =>
                  call.extra?['roomId'] == room.id &&
                  call.extra?['clientName'] == room.client.clientName,
            )
            .toList();
        callKitId =
            (roomCalls.lastWhereOrNull((call) => call.isAccepted) ??
                    roomCalls.lastOrNull)
                ?.id;
        if (callKitId == null) {
          final params = await buildFluffyChatCallKitParams(
            room,
            intent: intent,
          );
          await FlutterCallkitIncoming.startCall(params);
          callKitId = params.id;
        }
      }
      if (playWaitingSound) {
        waitForOtherSide = true;
        _playWaitingSound();
        // Wumii: the other phone stops ringing after the ring's lifetime
        // (30 s), but the caller kept "calling" forever. Give up a little
        // after that, like a normal phone.
        Future.delayed(
          RtcNotificationContent.defaultLifetime + const Duration(seconds: 5),
          () {
            if (!waitForOtherSide || value.room == null || _otherSideHungUp) {
              return;
            }
            Logs().i('Nobody answered, ending the call');
            noAnswer = true;
            _otherSideHungUp = true;
            notifyListeners();
          },
        );
      } else {
        final callKitId = this.callKitId;
        if (callKitId != null) {
          await FlutterCallkitIncoming.setCallConnected(callKitId);
        }
        _keepTelecomOnSpeaker();
        _playJoinSound();
      }

      notifyListeners();
    } catch (e, s) {
      Logs().e('Error while connecting', e, s);
      value.error = e;
      // Camera or microphone permission denied by the user.
      if (e is String && e.contains('NotAllowedError')) return;
      ErrorReporter(null, 'Unable to connect').onErrorCallback(e, s);
    } finally {
      value.isLoading = false;
      notifyListeners();
    }
  }

  /// Wumii: loudspeaker on/off from the voice call screen.
  bool get speakerOn => lk.AudioManager.instance.isSpeakerOutputPreferred;

  Future<void> toggleSpeaker() async {
    final on = !speakerOn;
    await lk.AudioManager.instance.setSpeakerOutputPreferred(on);
    await _setTelecomSpeaker(on);
    _updateProximity();
    notifyListeners();
  }

  bool _proximityOn = false;

  /// Wumii: screen off at the ear while a voice call is on the earpiece.
  void _updateProximity({bool callEnded = false}) {
    if (!PlatformInfos.isAndroid) return;
    final cameraOn =
        value.room?.localParticipant?.isCameraEnabled() ??
        (value.localVideoTrack?.muted == false);
    final on = !callEnded && !speakerOn && !cameraOn;
    if (on == _proximityOn) return;
    _proximityOn = on;
    _callAudioChannel
        .invokeMethod('setProximityScreenOff', {'on': on})
        .catchError((_) => null);
  }

  static const _callAudioChannel = MethodChannel(
    'com.jasonjackcat.wumii/call_audio',
  );

  /// Wumii: an answered call is an Android Telecom call, and Telecom moves
  /// its sound to the earpiece once it is connected, so the person who
  /// answered heard the other side much quieter than the caller. Move it
  /// back to the loudspeaker (a headset or Bluetooth stays as it is).
  /// Telecom may switch a moment later, so check again a few times.
  void _keepTelecomOnSpeaker() {
    if (!PlatformInfos.isAndroid) return;
    for (final delay in const [0, 800, 2000, 4000]) {
      Future.delayed(Duration(milliseconds: delay), () {
        if (callKitId == null || !speakerOn) return;
        _setTelecomSpeaker(true, onlyFromEarpiece: true);
      });
    }
  }

  Future<void> _setTelecomSpeaker(
    bool on, {
    bool onlyFromEarpiece = false,
  }) async {
    final callKitId = this.callKitId;
    if (!PlatformInfos.isAndroid || callKitId == null) return;
    try {
      await _callAudioChannel.invokeMethod('setSpeaker', {
        'callId': callKitId,
        'on': on,
        'onlyFromEarpiece': onlyFromEarpiece,
      });
    } catch (e, s) {
      Logs().w('Unable to set the call audio route', e, s);
    }
  }

  /// Wumii: the server removes our call membership by itself if we stop
  /// confirming that we are still here (the app was killed, the phone lost
  /// its connection). Otherwise the other side kept seeing us in the call
  /// for hours, and opening the chat joined an empty call.
  static const _delayedLeaveAfter = Duration(seconds: 20);
  static const _delayedLeaveRestartEvery = Duration(seconds: 6);
  Timer? _delayedLeaveTimer;
  String? _delayedLeaveId;
  List<MatrixRtcFocusPreferred>? _ownFoci;

  Future<void> _keepDelayedLeave(MatrixRtcCallIntent intent) async {
    _delayedLeaveTimer?.cancel();
    _delayedLeaveId = await room.scheduleMatrixRtcLeave(_delayedLeaveAfter);
    if (_delayedLeaveId == null) return; // Server does not support it.
    var busy = false;
    _delayedLeaveTimer = Timer.periodic(_delayedLeaveRestartEvery, (_) async {
      if (busy || value.room == null) return;
      busy = true;
      try {
        final own = room.ownMatrixRtcMembership;
        if (own != null) _ownFoci = own.fociPreferred;
        final id = _delayedLeaveId;
        if (id == null) return;
        try {
          await room.client.ensureNotSoftLoggedOut();
          await room.client.manageDelayedEvent(id, DelayedEventAction.restart);
        } catch (e) {
          // The leave was already sent (e.g. the connection was gone for a
          // while): join the call again and schedule a new one.
          Logs().w('Restarting the delayed call leave failed', e);
          final foci = _ownFoci;
          if (value.room == null || foci == null) return;
          await room.setMatrixRtcMembershipState(foci, intent: intent);
          _delayedLeaveId = await room.scheduleMatrixRtcLeave(
            _delayedLeaveAfter,
          );
        }
      } finally {
        busy = false;
      }
    });
  }

  void _stopDelayedLeave() {
    _delayedLeaveTimer?.cancel();
    _delayedLeaveTimer = null;
    final id = _delayedLeaveId;
    _delayedLeaveId = null;
    if (id == null) return;
    room.client
        .manageDelayedEvent(id, DelayedEventAction.send)
        .catchError((_) {});
  }

  /// Wumii: in a one-to-one call, end the call when the other person hung
  /// up. Before, the person left behind stayed alone in the call until they
  /// pressed hang up themselves. Wait a moment first, because a participant
  /// who only lost the connection briefly comes back on their own.
  void _hangUpWhenOtherSideLeft() {
    if (!room.isDirectChat) return;
    Future.delayed(const Duration(seconds: 1), () {
      final liveKitRoom = value.room;
      if (liveKitRoom == null || startTime == null || _otherSideHungUp) return;
      if (liveKitRoom.remoteParticipants.isNotEmpty) return;
      Logs().i('The other side hung up, ending the call');
      _otherSideHungUp = true;
      notifyListeners();
    });
  }

  /// True once, when the call screen should end the call because the other
  /// person hung up.
  bool takeAutoHangUp() {
    if (!_otherSideHungUp || _autoHangUpTaken) return false;
    _autoHangUpTaken = true;
    return true;
  }

  Future<void> close(BuildContext context) async {
    _playLeaveSound();
    final liveKitRoom = value.room;
    if (liveKitRoom != null) {
      liveKitRoom.removeListener(notifyListeners);
      await showFutureLoadingDialog(
        context: context,
        future: () async {
          if (liveKitRoom.connectionState != lk.ConnectionState.disconnected) {
            await liveKitRoom.disconnect();
          }
          await liveKitRoom.dispose();
          value.room = null;
          _stopDelayedLeave();
          if (room.ownMatrixRtcMembership != null) {
            await room.leaveMatrixRtcCall();
          }
        },
      );
    }
    if (context.mounted) {
      Matrix.of(context).activeCallRoomId.value = null;
    }
  }

  @override
  void notifyListeners() {
    if (!_disposed) _updateProximity();
    super.notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _updateProximity(callEnded: true);
    _stopDelayedLeave();
    _onCallEncryptionKeysSub?.cancel();
    _onCallMembersChanged?.cancel();
    _resendCallMemberState?.cancel();
    timeline?.cancelSubscriptions();
    value.localVideoTrack?.dispose();
    final callKitId = this.callKitId;
    if (callKitId != null) {
      FlutterCallkitIncoming.endCall(callKitId);
    }
    final liveKitRoom = value.room;
    if (liveKitRoom != null) {
      liveKitRoom.removeListener(notifyListeners);
      if (liveKitRoom.connectionState != lk.ConnectionState.disconnected) {
        liveKitRoom.disconnect();
      }
      liveKitRoom.dispose();
      room.leaveMatrixRtcCall();
    }
    _audioPlayer.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _playSoundIndex(
    AudioSource audioSource, {
    LoopMode loopMode = .off,
  }) async {
    if (_audioPlayer.playing) await _audioPlayer.stop();
    await _audioPlayer.setAudioSource(audioSource);
    if (_audioPlayer.loopMode != loopMode) {
      await _audioPlayer.setLoopMode(loopMode);
    }
    try {
      await _audioPlayer.play();
    } catch (e) {
      Logs().w('Unable to start audio player. Try again...', e);
      await Future.delayed(const Duration(milliseconds: 300));
      await _audioPlayer.play();
    }
  }

  final _joinSource = AudioSource.asset('assets/sounds/call_join.mp3');
  final _leaveSource = AudioSource.asset('assets/sounds/call_leave.mp3');
  final _raiseHandSource = AudioSource.asset(
    'assets/sounds/call_attention.mp3',
  );
  final _waitSource = AudioSource.asset('assets/sounds/call_wait.mp3');

  Future<void> _playJoinSound() => _playSoundIndex(_joinSource);

  Future<void> _playLeaveSound() => _playSoundIndex(_leaveSource);

  Future<void> _playRaiseHandSound() => _playSoundIndex(_raiseHandSource);

  Future<void> _playWaitingSound() =>
      _playSoundIndex(_waitSource, loopMode: .all);

  Future<lk.MediaDevice?> _selectMediaDevice(
    BuildContext context,
    List<lk.MediaDevice> devices,
    String? activeDeviceId,
  ) async {
    if (!context.mounted) return null;
    return await showMenu<lk.MediaDevice>(
      context: context,
      position: context.position,
      items: devices.isEmpty
          ? [
              PopupMenuItem(
                enabled: false,
                child: Text(L10n.of(context).noDevicesFound),
              ),
            ]
          : devices
                .map(
                  (device) => PopupMenuItem(
                    value: device,
                    child: Row(
                      mainAxisSize: .min,
                      spacing: 12,
                      children: [
                        Icon(
                          device.deviceId == activeDeviceId
                              ? Icons.check_circle_outlined
                              : Icons.circle_outlined,
                        ),
                        Expanded(
                          child: Text(
                            device.label,
                            maxLines: 1,
                            overflow: .ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
    );
  }

  Future<void> selectCamera(BuildContext context) async {
    final devices = await lk.Hardware.instance.videoInputs();
    if (!context.mounted) return;
    final source = await _selectMediaDevice(
      context,
      devices,
      value.room?.selectedVideoInputDeviceId,
    );
    if (source == null) return;
    await value.room?.setVideoInputDevice(source);
  }

  Future<void> selectMicrophone(BuildContext context) async {
    final devices = await lk.Hardware.instance.audioInputs();
    if (!context.mounted) return;
    final source = await _selectMediaDevice(
      context,
      devices,
      value.room?.selectedAudioInputDeviceId,
    );
    if (source == null) return;
    await value.room?.setAudioInputDevice(source);
  }

  Future<void> selectSpeaker(BuildContext context) async {
    final devices = await lk.Hardware.instance.audioOutputs();
    if (!context.mounted) return;
    if (devices.isEmpty && PlatformInfos.isMobile) {
      final preferSpeaker = lk.AudioManager.instance.isSpeakerOutputPreferred;
      final toggle = await showMenu<bool>(
        context: context,
        position: context.position,
        items: [
          PopupMenuItem(
            value: true,
            child: Row(
              mainAxisSize: .min,
              spacing: 12,
              children: [
                Icon(
                  preferSpeaker
                      ? Icons.check_circle_outlined
                      : Icons.circle_outlined,
                ),
                Expanded(
                  child: Text(
                    L10n.of(context).preferSpeaker,
                    maxLines: 1,
                    overflow: .ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
      if (toggle == null) return;
      await lk.AudioManager.instance.setSpeakerOutputPreferred(!preferSpeaker);
      await _setTelecomSpeaker(!preferSpeaker);
      return;
    }
    final source = await _selectMediaDevice(
      context,
      devices,
      value.room?.selectedAudioOutputDeviceId,
    );
    if (source == null) return;
    await value.room?.setAudioOutputDevice(source);
  }
}
