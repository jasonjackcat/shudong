// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:ui' as ui;

import 'package:fluffychat/pages/call/call_view_model.dart';
import 'package:fluffychat/pages/call/utils/get_call_tiles.dart';
import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/widgets/avatar.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

/// Wumii: a one-to-one voice call, laid out like LINE: the other person's
/// picture and name in the middle, the call time under it, and big round
/// buttons with labels at the bottom.
class WumiiVoiceCallView extends StatelessWidget {
  final Room room;
  final CallViewModel viewModel;

  const WumiiVoiceCallView({
    super.key,
    required this.room,
    required this.viewModel,
  });

  static const _bgTop = Color(0xFF1B1238);
  static const _bgBottom = Color(0xFF0E0A1F);

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final liveKitRoom = viewModel.value.room;
    final local = liveKitRoom?.localParticipant;
    final connected = local != null && viewModel.startTime != null;
    final otherId =
        room.directChatMatrixID ??
        room
            .getParticipants()
            .firstWhere(
              (u) => u.id != room.client.userID,
              orElse: () =>
                  room.unsafeGetUserFromMemoryOrFallback(room.client.userID!),
            )
            .id;
    final other = room.unsafeGetUserFromMemoryOrFallback(otherId);
    final name = room.getLocalizedDisplayname();
    final otherSpeaking =
        liveKitRoom
            ?.getCallTiles(room)
            .any((t) => t.user.id == otherId && t.isSpeaking) ??
        false;
    final micOn =
        local?.isMicrophoneEnabled() ?? viewModel.value.startWithAudio;

    final Widget status;
    if (viewModel.value.error != null) {
      status = Text(
        viewModel.value.error.toString(),
        textAlign: TextAlign.center,
        maxLines: 3,
        style: const TextStyle(color: Color(0xFFFFB4C0), fontSize: 14),
      );
    } else if (!connected) {
      status = _StatusText(s.callConnecting);
    } else if (viewModel.waitForOtherSide) {
      status = _StatusText(s.callDialing);
    } else {
      status = _CallTimer(startTime: viewModel.startTime!);
    }

    return Material(
      color: _bgBottom,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The other person's picture, big and blurred, as the background.
          if (other.avatarUrl != null)
            Opacity(
              opacity: 0.45,
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 40, sigmaY: 40),
                child: FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: Avatar(
                    mxContent: other.avatarUrl,
                    name: other.calcDisplayname(),
                    size: 400,
                    borderRadius: BorderRadius.zero,
                  ),
                ),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  _bgTop.withValues(alpha: other.avatarUrl == null ? 1 : 0.55),
                  _bgBottom.withValues(
                    alpha: other.avatarUrl == null ? 1 : 0.85,
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                // Top bar: minimize, and the encryption note.
                SizedBox(
                  height: 56,
                  width: double.infinity,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        left: 4,
                        child: IconButton(
                          tooltip: s.callMinimize,
                          color: Colors.white,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded),
                          iconSize: 32,
                          onPressed: () =>
                              Matrix.of(context).callPosition.value = .top,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            size: 14,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            s.callEncrypted,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 2),
                // Shrinks on short screens so the end button is never cut off.
                Flexible(
                  flex: 12,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _PulsingAvatar(
                      pulsing: !connected || viewModel.waitForOtherSide,
                      speaking: otherSpeaking,
                      child: Avatar(
                        mxContent: other.avatarUrl,
                        name: other.calcDisplayname(),
                        size: 132,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: status,
                ),
                const SizedBox(height: 24),
                const Spacer(flex: 3),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _RoundButton(
                        label: s.callMute,
                        icon: micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
                        active: !micOn,
                        onPressed: local == null
                            ? viewModel.togglePreviewMic
                            : () => local.setMicrophoneEnabled(!micOn),
                      ),
                      if (PlatformInfos.isMobile)
                        _RoundButton(
                          label: s.callSpeaker,
                          icon: viewModel.speakerOn
                              ? Icons.volume_up_rounded
                              : Icons.volume_down_rounded,
                          active: viewModel.speakerOn,
                          onPressed: viewModel.toggleSpeaker,
                        ),
                      _RoundButton(
                        label: s.callVideo,
                        icon: Icons.videocam_rounded,
                        active: false,
                        onPressed: local == null
                            ? null
                            : () => local.setCameraEnabled(true),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 36),
                _RoundButton(
                  label: s.callEnd,
                  icon: Icons.call_end_rounded,
                  size: 76,
                  background: const Color(0xFFFF3B4E),
                  foreground: Colors.white,
                  onPressed: () => viewModel.close(context),
                ),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusText extends StatelessWidget {
  final String text;
  const _StatusText(this.text);

  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(color: Colors.white70, fontSize: 16));
}

class _CallTimer extends StatefulWidget {
  final DateTime startTime;
  const _CallTimer({required this.startTime});

  @override
  State<_CallTimer> createState() => _CallTimerState();
}

class _CallTimerState extends State<_CallTimer> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = DateTime.now().difference(widget.startTime);
    String two(int n) => n.toString().padLeft(2, '0');
    final text = d.inHours > 0
        ? '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}'
        : '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
    return Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// Soft rings around the picture while dialing, and a glow while the other
/// person is talking.
class _PulsingAvatar extends StatefulWidget {
  final bool pulsing;
  final bool speaking;
  final Widget child;
  const _PulsingAvatar({
    required this.pulsing,
    required this.speaking,
    required this.child,
  });

  @override
  State<_PulsingAvatar> createState() => _PulsingAvatarState();
}

class _PulsingAvatarState extends State<_PulsingAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_PulsingAvatar old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.pulsing) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 220,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            children: [
              if (widget.pulsing)
                for (final shift in const [0.0, 0.5])
                  _ring(((_c.value + shift) % 1.0)),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.speaking
                        ? const Color(0xFF8CF5C2)
                        : Colors.white24,
                    width: 3,
                  ),
                ),
                child: child,
              ),
            ],
          );
        },
        child: widget.child,
      ),
    );
  }

  Widget _ring(double t) => Opacity(
    opacity: (1 - t) * 0.5,
    child: Container(
      width: 140 + 80 * t,
      height: 140 + 80 * t,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
    ),
  );
}

class _RoundButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final double size;
  final Color? background;
  final Color? foreground;
  final VoidCallback? onPressed;

  const _RoundButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.active = false,
    this.size = 64,
    this.background,
    this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    final bg =
        background ??
        (active ? Colors.white : Colors.white.withValues(alpha: 0.16));
    final fg = foreground ?? (active ? const Color(0xFF1B1238) : Colors.white);
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: bg,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: SizedBox.square(
                dimension: size,
                child: Icon(icon, color: fg, size: size * 0.44),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
