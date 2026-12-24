import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../services/call_manager.dart';

/// Full-screen WhatsApp-style **Incoming Audio/Video Call** screen with pulsing
/// avatar rings, **Decline**, **Accept (Pick Up)**, and quick **Message** reply.
class IncomingCallScreen extends ConsumerStatefulWidget {
  const IncomingCallScreen({super.key});

  @override
  ConsumerState<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends ConsumerState<IncomingCallScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final call = ref.watch(callManagerProvider);

    ref.listen<CallState>(callManagerProvider, (prev, next) {
      if (_closing || !mounted) return;
      if (next.phase == CallPhase.ended || next.phase == CallPhase.idle) {
        _closing = true;
        if (context.canPop()) context.pop();
      }
    });

    final name = call.peerName.isNotEmpty ? call.peerName : 'Candy User';

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                palette.isDark
                    ? const Color(0xFF21102E)
                    : palette.primary.withValues(alpha: 0.94),
                palette.isDark
                    ? const Color(0xFF0E1424)
                    : palette.secondary.withValues(alpha: 0.96),
              ],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        call.isVideo
                            ? Icons.videocam_rounded
                            : Icons.call_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        call.isVideo
                            ? 'Incoming Candy Video Call'
                            : 'Incoming Candy Voice Call',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, child) {
                    final scale = 1.0 + (_pulse.value * 0.14);
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.scale(
                          scale: scale,
                          child: Container(
                            width: 176,
                            height: 176,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(
                                alpha: 0.12 - (_pulse.value * 0.06),
                              ),
                            ),
                          ),
                        ),
                        child!,
                      ],
                    );
                  },
                  child: AppAvatar(
                    assetPath: call.peerAvatar,
                    initials: name[0],
                    size: 132,
                    borderColor: Colors.white,
                    borderWidth: 3.5,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  call.displayStatus,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.86),
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(flex: 2),
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 0, 32, 42),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _RoundAction(
                        icon: Icons.call_end_rounded,
                        label: 'Decline',
                        color: const Color(0xFFE53E3E),
                        onTap: () {
                          ref
                              .read(callManagerProvider.notifier)
                              .rejectIncomingCall();
                        },
                      ),
                      _RoundAction(
                        icon: Icons.chat_bubble_rounded,
                        label: 'Message',
                        color: Colors.white.withValues(alpha: 0.22),
                        onTap: () {
                          final peer = call.peerUserId ?? call.peerId;
                          ref
                              .read(callManagerProvider.notifier)
                              .rejectIncomingCall();
                          if (peer != null && context.mounted) {
                            context.push('/chats/$peer');
                          }
                        },
                      ),
                      _RoundAction(
                        icon: call.isVideo
                            ? Icons.videocam_rounded
                            : Icons.call_rounded,
                        label: 'Accept',
                        color: const Color(0xFF22C55E),
                        onTap: () {
                          _closing = true;
                          context.pop();
                          ref
                              .read(callManagerProvider.notifier)
                              .acceptIncomingCall();
                        },
                      ),
                    ],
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

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 30),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
