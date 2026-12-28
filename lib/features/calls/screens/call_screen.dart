import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../chats/providers/chats_provider.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../services/call_manager.dart';

/// Full-screen real **WebRTC Audio & Video Call** screen styled in Candy:
/// - Real ringing / connecting / live timer states
/// - Live remote & draggable local PiP `RTCVideoView` camera streams
/// - Mute / Unmute mic
/// - Speakerphone / Earpiece toggle
/// - Video On / Off (live camera switch)
/// - Flip Front / Back camera
/// - End / Cut call (notifies peer + logs call history)
class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({
    super.key,
    required this.contactId,
    this.isVideo = false,
  });

  final String contactId;
  final bool isVideo;

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen>
    with SingleTickerProviderStateMixin {
  Offset _pipOffset = const Offset(18, 76);
  bool _popped = false;
  late final AnimationController _rippleController;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final manager = ref.read(callManagerProvider.notifier);
      final current = ref.read(callManagerProvider);
      if (current.isActive) {
        manager.setMinimized(false);
        return;
      }

      final ok = await PermissionService.requestCallPermissions(
        context,
        isVideo: widget.isVideo,
      );
      if (!mounted) return;

      final contacts = ref.read(contactsProvider);
      final threads = ref.read(chatsProvider);
      final cMatch = contacts.where((c) => c.id == widget.contactId);
      final tMatch = threads.where((t) => t.id == widget.contactId);
      final name = cMatch.isNotEmpty
          ? cMatch.first.name
          : (tMatch.isNotEmpty ? tMatch.first.name : 'Candy Contact');
      final avatar = cMatch.isNotEmpty
          ? cMatch.first.avatarPath
          : (tMatch.isNotEmpty ? (tMatch.first.avatarPath ?? '') : AppAssets.sarahChen);

      await manager.startCall(
        targetId: widget.contactId,
        name: name,
        avatarPath: avatar,
        isVideo: widget.isVideo && ok,
      );
    });
  }

  @override
  void dispose() {
    _rippleController.dispose();
    super.dispose();
  }

  void _minimizeCall() {
    final call = ref.read(callManagerProvider);
    if (call.isActive) {
      ref.read(callManagerProvider.notifier).setMinimized(true);
    }
    if (context.canPop()) context.pop();
  }

  void _hangUp() {
    ref.read(callManagerProvider.notifier).endCall();
  }

  void _showAudioRouteSheet(CallState call) {
    final manager = ref.read(callManagerProvider.notifier);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1C1624),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            const Text(
              'Audio Output',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            for (final route in CallAudioRoute.values)
              ListTile(
                leading: Icon(
                  switch (route) {
                    CallAudioRoute.earpiece => Icons.phone_in_talk_rounded,
                    CallAudioRoute.speaker => Icons.volume_up_rounded,
                    CallAudioRoute.bluetooth => Icons.bluetooth_audio_rounded,
                    CallAudioRoute.wired => Icons.headset_rounded,
                  },
                  color: Colors.white,
                ),
                title: Text(
                  route.label,
                  style: const TextStyle(color: Colors.white),
                ),
                trailing: call.audioRoute == route
                    ? const Icon(Icons.check_circle_rounded,
                        color: Color(0xFF22C55E))
                    : null,
                onTap: () {
                  manager.setAudioRoute(route);
                  Navigator.pop(ctx);
                },
              ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final call = ref.watch(callManagerProvider);
    final manager = ref.read(callManagerProvider.notifier);

    ref.listen<CallState>(callManagerProvider, (prev, next) {
      if (_popped || !mounted) return;
      if (prev != null &&
          prev.phase == CallPhase.ended &&
          next.phase == CallPhase.idle) {
        _popped = true;
        if (context.canPop()) context.pop();
      }
    });

    final name = call.peerName.isNotEmpty ? call.peerName : 'Candy Contact';
    final avatarPath = call.peerAvatar;
    final showRemoteVideo = call.remoteStreamReady && call.remoteVideoEnabled;
    final hasLocalVideo = call.localStreamReady && call.videoEnabled;
    // Just like WhatsApp: show caller's live camera FULL SCREEN until the
    // recipient answers and starts sending remote video, then move to PiP.
    final showLocalFullScreen = !showRemoteVideo && hasLocalVideo;
    final showLocalPip = showRemoteVideo && hasLocalVideo;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _minimizeCall();
      },
      child: Scaffold(
        body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              palette.isDark
                  ? const Color(0xFF1F1029)
                  : palette.primary.withValues(alpha: 0.92),
              palette.isDark
                  ? const Color(0xFF121829)
                  : palette.secondary.withValues(alpha: 0.95),
            ],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // Full-screen video: remote stream once connected, OR caller's own
              // live camera while waiting for the recipient to pick up.
              if (showRemoteVideo)
                Positioned.fill(
                  child: RTCVideoView(
                    manager.remoteRenderer,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                )
              else if (showLocalFullScreen)
                Positioned.fill(
                  child: RTCVideoView(
                    manager.localRenderer,
                    mirror: call.frontCamera,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                ),

              // Subtle dark scrim so controls & text stay readable over video
              if (showRemoteVideo || showLocalFullScreen)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.48),
                          Colors.black.withValues(alpha: 0.12),
                          Colors.black.withValues(alpha: 0.62),
                        ],
                      ),
                    ),
                  ),
                ),

              // Draggable local self-view PiP camera stream
              if (showLocalPip)
                Positioned(
                  right: _pipOffset.dx,
                  top: _pipOffset.dy,
                  child: GestureDetector(
                    onPanUpdate: (d) {
                      setState(() {
                        final size = MediaQuery.sizeOf(context);
                        _pipOffset = Offset(
                          (_pipOffset.dx - d.delta.dx).clamp(8, size.width - 116),
                          (_pipOffset.dy + d.delta.dy).clamp(56, size.height - 280),
                        );
                      });
                    },
                    child: Container(
                      width: 102,
                      height: 148,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.8),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 14,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: RTCVideoView(
                          manager.localRenderer,
                          mirror: call.frontCamera,
                          objectFit:
                              RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                        ),
                      ),
                    ),
                  ),
                ),

              // Foreground controls & caller identity
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Minimize call',
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                          onPressed: _minimizeCall,
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.lock_rounded,
                                color: Colors.white,
                                size: 13,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Encrypted in transit',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Audio output (${call.audioRoute.label})',
                          icon: Icon(
                            switch (call.audioRoute) {
                              CallAudioRoute.bluetooth =>
                                Icons.bluetooth_audio_rounded,
                              CallAudioRoute.wired => Icons.headset_rounded,
                              CallAudioRoute.speaker => Icons.volume_up_rounded,
                              CallAudioRoute.earpiece =>
                                Icons.phone_in_talk_rounded,
                            },
                            color: Colors.white,
                            size: 22,
                          ),
                          onPressed: () => _showAudioRouteSheet(call),
                        ),
                      ],
                    ),
                  ),
                  if (call.remoteMuted && call.phase == CallPhase.connected)
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.mic_off_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$name is muted',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (showLocalFullScreen) ...[
                    const SizedBox(height: 20),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        shadows: [
                          Shadow(color: Colors.black54, blurRadius: 10),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (call.muted) ...[
                          const Icon(
                            Icons.mic_off_rounded,
                            color: Colors.white70,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          call.displayStatus.isNotEmpty
                              ? call.displayStatus
                              : 'Calling...',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            shadows: const [
                              Shadow(color: Colors.black54, blurRadius: 8),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                  ] else ...[
                    const Spacer(),
                    if (!showRemoteVideo)
                      _AvatarCallPulse(
                        controller: _rippleController,
                        phase: call.phase,
                        avatarPath: avatarPath,
                        initials: name[0],
                      ),
                    const SizedBox(height: 22),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (call.muted) ...[
                          const Icon(
                            Icons.mic_off_rounded,
                            color: Colors.white70,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          call.displayStatus.isNotEmpty
                              ? call.displayStatus
                              : 'Calling...',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(flex: 2),
                  ],
                  // Complete WhatsApp-style call control dock
                  Container(
                    margin: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.42),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _CallButton(
                          icon: call.speaker
                              ? Icons.volume_up_rounded
                              : Icons.volume_down_rounded,
                          tooltip: call.speaker ? 'Earpiece' : 'Speaker',
                          active: call.speaker,
                          onTap: () => manager.toggleSpeaker(),
                        ),
                        _CallButton(
                          icon: call.videoEnabled
                              ? Icons.videocam_rounded
                              : Icons.videocam_off_rounded,
                          tooltip:
                              call.videoEnabled ? 'Camera off' : 'Camera on',
                          active: call.videoEnabled,
                          onTap: () => manager.toggleVideo(),
                        ),
                        _CallButton(
                          icon: call.muted
                              ? Icons.mic_off_rounded
                              : Icons.mic_rounded,
                          tooltip: call.muted ? 'Unmute' : 'Mute',
                          active: call.muted,
                          onTap: () => manager.toggleMute(),
                        ),
                        if (call.phase == CallPhase.connected)
                          _CallButton(
                            icon: call.isOnHold
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            tooltip: call.isOnHold ? 'Resume' : 'Hold',
                            active: call.isOnHold,
                            onTap: () => manager.toggleHold(),
                          ),
                        if (call.videoEnabled)
                          _CallButton(
                            icon: Icons.cameraswitch_rounded,
                            tooltip: 'Flip camera',
                            active: !call.frontCamera,
                            onTap: () => manager.flipCamera(),
                          ),
                        InkWell(
                          onTap: _hangUp,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE53E3E),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.call_end_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _CallButton extends StatelessWidget {
  const _CallButton({
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: active
                ? Colors.white
                : Colors.white.withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: active ? const Color(0xFF1A0D1C) : Colors.white,
            size: 22,
          ),
        ),
      ),
    );
  }
}

/// WhatsApp-style animated ripple around the callee avatar:
/// - **Calling...**: calm single subtle ring
/// - **Ringing...**: bright expanding double ripple showing the phone is ringing
/// - **Connecting...**: steady glowing indicator ring
class _AvatarCallPulse extends StatelessWidget {
  const _AvatarCallPulse({
    required this.controller,
    required this.phase,
    required this.avatarPath,
    required this.initials,
  });

  final AnimationController controller;
  final CallPhase phase;
  final String avatarPath;
  final String initials;

  @override
  Widget build(BuildContext context) {
    final isRinging = phase == CallPhase.outgoingRinging;
    final isCalling = phase == CallPhase.outgoingCalling;
    final isConnecting = phase == CallPhase.connecting;

    return SizedBox(
      width: 210,
      height: 210,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (isRinging || isCalling)
            AnimatedBuilder(
              animation: controller,
              builder: (_, _) {
                final t = controller.value;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 132 + (t * (isRinging ? 76 : 42)),
                      height: 132 + (t * (isRinging ? 76 : 42)),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(
                            alpha: (1 - t) * (isRinging ? 0.55 : 0.28),
                          ),
                          width: isRinging ? 2.6 : 1.5,
                        ),
                      ),
                    ),
                    if (isRinging)
                      Builder(
                        builder: (_) {
                          final t2 = (t + 0.5) % 1.0;
                          return Container(
                            width: 132 + (t2 * 76),
                            height: 132 + (t2 * 76),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(
                                alpha: (1 - t2) * 0.14,
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                );
              },
            ),
          if (isConnecting)
            const SizedBox(
              width: 148,
              height: 148,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation(Colors.white70),
              ),
            ),
          AppAvatar(
            assetPath: avatarPath,
            initials: initials,
            size: 124,
            borderColor: Colors.white,
            borderWidth: 3,
          ),
        ],
      ),
    );
  }
}
