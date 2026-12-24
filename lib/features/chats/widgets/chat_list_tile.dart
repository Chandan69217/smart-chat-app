import 'package:flutter/material.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../models/chat_thread.dart';

/// Candy-styled rounded chat card with Pin, Mute, Group, Blocked, and Unread badges.
class ChatListTile extends StatelessWidget {
  const ChatListTile({
    super.key,
    required this.thread,
    required this.onTap,
    this.onLongPress,
    this.isBlocked = false,
  });

  final ChatThread thread;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isBlocked;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hasUnread = thread.unreadCount > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Material(
        color: palette.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: hasUnread
                    ? palette.primary.withValues(alpha: 0.35)
                    : palette.primaryFixed,
                width: 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.primaryShadow.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                if (hasUnread)
                  Container(
                    width: 4,
                    height: 44,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      color: palette.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                AppAvatar(
                  assetPath: thread.avatarPath,
                  initials: thread.initials,
                  size: AppDimensions.avatarLg,
                  status: isBlocked ? null : thread.status,
                  borderColor: palette.primary.withValues(alpha: 0.16),
                  borderWidth: 2,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          if (thread.isGroup) ...[
                            Icon(
                              Icons.groups_rounded,
                              size: 16,
                              color: palette.secondary,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              thread.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.textTheme.labelMedium?.copyWith(
                                color: palette.onSurface,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            thread.timeLabel,
                            style: context.textTheme.labelSmall?.copyWith(
                              color: hasUnread
                                  ? palette.primary
                                  : palette.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: RichText(
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              text: TextSpan(
                                style: context.textTheme.bodyMedium?.copyWith(
                                  color: isBlocked
                                      ? palette.error
                                      : palette.onSurfaceVariant,
                                  fontSize: 14,
                                  fontStyle: isBlocked
                                      ? FontStyle.italic
                                      : FontStyle.normal,
                                ),
                                children: [
                                  if (isBlocked)
                                    const TextSpan(text: 'Blocked contact')
                                  else ...[
                                    if (thread.senderPrefix != null)
                                      TextSpan(
                                        text: '${thread.senderPrefix} ',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: palette.primary,
                                        ),
                                      ),
                                    TextSpan(text: thread.lastMessage),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          if (thread.isPinned) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.push_pin_rounded,
                              size: 15,
                              color: palette.onSurfaceVariant
                                  .withValues(alpha: 0.7),
                            ),
                          ],
                          if (thread.isMuted) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.volume_off_rounded,
                              size: 16,
                              color: palette.onSurfaceVariant
                                  .withValues(alpha: 0.7),
                            ),
                          ],
                          if (hasUnread) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                gradient: palette.primaryGradient,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: palette.primaryShadow,
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                thread.unreadCount.toString(),
                                style: TextStyle(
                                  color: palette.onPrimary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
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
