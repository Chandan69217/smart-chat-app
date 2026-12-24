import 'package:flutter/material.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../shared/models/user_profile.dart';

/// Profile hero header with avatar glow, bio, and Message/Call/Video quick actions
/// matching Stitch "My Profile" screen.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.profile,
    required this.onMessage,
    required this.onCall,
    required this.onVideo,
  });

  final UserProfile profile;
  final VoidCallback onMessage;
  final VoidCallback onCall;
  final VoidCallback onVideo;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.marginMain,
        24,
        AppDimensions.marginMain,
        20,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.surfaceContainerLowest, palette.background],
        ),
      ),
      child: Column(
        children: [
          AppAvatar(
            assetPath: profile.avatarPath,
            size: AppDimensions.avatarXl,
            status: profile.status,
            borderColor: palette.surfaceContainerLowest,
            borderWidth: 4,
            showGlow: true,
          ),
          const SizedBox(height: 16),
          Text(
            profile.name,
            textAlign: TextAlign.center,
            style: context.textTheme.headlineLarge?.copyWith(
              color: palette.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 290),
            child: Text(
              profile.bio,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium?.copyWith(
                color: palette.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _QuickAction(
                icon: Icons.chat_bubble_rounded,
                label: 'MESSAGE',
                backgroundColor: palette.primary,
                iconColor: palette.onPrimary,
                labelColor: palette.primary,
                onTap: onMessage,
              ),
              const SizedBox(width: 22),
              _QuickAction(
                icon: Icons.call_rounded,
                label: 'CALL',
                backgroundColor: palette.secondary,
                iconColor: palette.onSecondary,
                labelColor: palette.secondary,
                onTap: onCall,
              ),
              const SizedBox(width: 22),
              _QuickAction(
                icon: Icons.videocam_rounded,
                label: 'VIDEO',
                backgroundColor: palette.surfaceContainerHighest,
                iconColor: palette.onSurfaceVariant,
                labelColor: palette.onSurfaceVariant,
                border: Border.all(
                  color: palette.outlineVariant.withValues(alpha: 0.4),
                ),
                onTap: onVideo,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.iconColor,
    required this.labelColor,
    required this.onTap,
    this.border,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color iconColor;
  final Color labelColor;
  final VoidCallback onTap;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: backgroundColor,
              shape: BoxShape.circle,
              border: border,
              boxShadow: [
                BoxShadow(
                  color: border != null
                      ? Colors.black.withValues(alpha: 0.04)
                      : backgroundColor.withValues(alpha: 0.28),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: context.textTheme.labelSmall?.copyWith(
              color: labelColor,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}
