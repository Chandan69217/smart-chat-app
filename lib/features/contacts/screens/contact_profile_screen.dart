import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../chats/providers/chats_provider.dart';
import '../../settings/widgets/shared_media_grid.dart';
import '../models/contact.dart';
import '../providers/contacts_provider.dart';

/// Full Contact Profile screen with Audio/Video call, Message, Shared Media,
/// Block / Unblock toggle, and Report Contact confirmation.
class ContactProfileScreen extends ConsumerWidget {
  const ContactProfileScreen({super.key, required this.contactId});

  final String contactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final contacts = ref.watch(contactsProvider);
    final threads = ref.watch(chatsProvider);

    // 1. Direct match by Contact ID or registered User ID.
    Contact? contact;
    for (final c in contacts) {
      if (c.id == contactId ||
          (c.targetUserId != null && c.targetUserId == contactId)) {
        contact = c;
        break;
      }
    }

    // 2. Match when opened from a ChatThread (contactId may be thread.id).
    final matchedThread = threads.where((t) => t.id == contactId).toList();
    if (contact == null && matchedThread.isNotEmpty) {
      final t = matchedThread.first;
      for (final c in contacts) {
        final byPeerId =
            t.peerUserId != null && c.targetUserId == t.peerUserId;
        final byPhone = t.peerPhone != null &&
            t.peerPhone!.isNotEmpty &&
            _last10(c.phone) == _last10(t.peerPhone!);
        final byName = c.name.toLowerCase() == t.name.toLowerCase();
        if (byPeerId || byPhone || byName) {
          contact = c;
          break;
        }
      }
      // If this chat peer isn't saved in contacts yet, display their thread info
      // instead of falling back to an unrelated contact.
      contact ??= Contact(
        id: t.peerUserId ?? t.id,
        name: t.name,
        avatarPath: t.avatarPath ?? '',
        targetUserId: t.peerUserId,
        isRegistered: true,
        status: t.status ?? PresenceStatus.offline,
        lastSeen: t.lastSeenLabel,
        phone: t.peerPhone ?? '',
        about: 'Hey there! I am using Candy Messenger.',
      );
    }

    if (contact == null) {
      return Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(title: const Text('Contact Info')),
        body: const Center(child: Text('Contact not found')),
      );
    }
    final resolvedContact = contact;
    final isBlocked =
        ref.watch(blockedContactsProvider).contains(resolvedContact.id);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Contact Info'),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: palette.primary),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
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
                  assetPath: resolvedContact.avatarPath.isEmpty
                      ? AppAssets.alexanderThorne
                      : resolvedContact.avatarPath,
                  initials: resolvedContact.name[0],
                  size: 100,
                  status: isBlocked ? null : resolvedContact.status,
                  borderColor: palette.surfaceContainerLowest,
                  borderWidth: 4,
                  showGlow: true,
                ),
                const SizedBox(height: 16),
                Text(
                  resolvedContact.name,
                  style: context.textTheme.headlineLarge?.copyWith(
                    color: palette.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  resolvedContact.phone,
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: palette.onSurfaceVariant,
                  ),
                ),
                if (!isBlocked && resolvedContact.lastSeen.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    resolvedContact.lastSeen,
                    style: context.textTheme.labelSmall?.copyWith(
                      color: resolvedContact.status == PresenceStatus.online
                          ? palette.online
                          : palette.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  isBlocked ? 'Blocked' : resolvedContact.about,
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: isBlocked ? palette.error : palette.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _ActionCircle(
                      icon: Icons.chat_bubble_rounded,
                      label: 'Message',
                      color: palette.primary,
                      onTap: () {
                        final t = ref
                            .read(chatsProvider.notifier)
                            .ensureThreadForContact(
                              id: resolvedContact.id,
                              name: resolvedContact.name,
                              avatarPath: resolvedContact.avatarPath,
                              status: resolvedContact.status,
                            );
                        context.push('/chats/${t.id}');
                      },
                    ),
                    const SizedBox(width: 24),
                    _ActionCircle(
                      icon: Icons.call_rounded,
                      label: 'Audio',
                      color: palette.secondary,
                      onTap: () =>
                          context.push('/call/${resolvedContact.id}?video=false'),
                    ),
                    const SizedBox(width: 24),
                    _ActionCircle(
                      icon: Icons.videocam_rounded,
                      label: 'Video',
                      color: palette.tertiary,
                      onTap: () =>
                          context.push('/call/${resolvedContact.id}?video=true'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final matchingThreads = ref
                  .watch(chatsProvider)
                  .where(
                    (t) =>
                        !t.isGroup &&
                        (t.id == contactId ||
                            t.id == resolvedContact.id ||
                            (resolvedContact.targetUserId != null &&
                                t.peerUserId == resolvedContact.targetUserId) ||
                            t.name.toLowerCase() ==
                                resolvedContact.name.toLowerCase()),
                  )
                  .toList();
              final threadId =
                  matchingThreads.isNotEmpty ? matchingThreads.first.id : null;
              return SharedMediaGrid(
                threadId: threadId,
                onViewAll: () => context.push(
                  threadId != null
                      ? '/shared-content/$threadId'
                      : '/shared-content',
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                Material(
                  color: isBlocked
                      ? palette.primaryFixed
                      : palette.errorContainer.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      ref
                          .read(blockedContactsProvider.notifier)
                          .toggleBlock(resolvedContact.id);
                      showAppSnackBar(
                        context,
                        isBlocked
                            ? '${resolvedContact.name} unblocked'
                            : '${resolvedContact.name} blocked',
                        isError: !isBlocked,
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isBlocked
                                ? Icons.check_circle_outline_rounded
                                : Icons.block_rounded,
                            color: isBlocked ? palette.primary : palette.error,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isBlocked
                                ? 'Unblock ${resolvedContact.firstName}'
                                : 'Block ${resolvedContact.firstName}',
                            style: TextStyle(
                              color:
                                  isBlocked ? palette.primary : palette.error,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text('Report ${resolvedContact.name}?'),
                        content: const Text(
                          'The last 5 messages will be reviewed locally and the contact can be blocked.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () {
                              ref
                                  .read(blockedContactsProvider.notifier)
                                  .toggleBlock(resolvedContact.id);
                              Navigator.pop(ctx);
                              showAppSnackBar(
                                context,
                                'Reported ${resolvedContact.name}',
                                isError: true,
                              );
                            },
                            child: Text(
                              'Report & Block',
                              style: TextStyle(color: palette.error),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: Icon(Icons.thumb_down_outlined, color: palette.error),
                  label: Text(
                    'Report ${resolvedContact.firstName}',
                    style: TextStyle(
                      color: palette.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _last10(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 10 ? digits.substring(digits.length - 10) : digits;
  }
}

class _ActionCircle extends StatelessWidget {
  const _ActionCircle({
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
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.28),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: context.textTheme.labelSmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
