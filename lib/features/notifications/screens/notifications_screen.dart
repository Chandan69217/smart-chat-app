import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../models/app_notification.dart';
import '../providers/notifications_provider.dart';

/// Real-time notification center displaying persisted & live Socket.IO alerts.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(notificationsProvider.notifier).refresh(),
    );
  }

  IconData _iconForType(String type) => switch (type) {
        'MESSAGE' => Icons.chat_bubble_rounded,
        'GROUP_MESSAGE' => Icons.groups_rounded,
        'CALL_MISSED' => Icons.call_missed_rounded,
        'CALL_INCOMING' => Icons.call_rounded,
        'STATUS_REPLY' => Icons.auto_stories_rounded,
        _ => Icons.notifications_rounded,
      };

  String _timeLabel(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final items = ref.watch(notificationsProvider);
    final hasUnread = items.any((n) => !n.isRead);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: () =>
                  ref.read(notificationsProvider.notifier).markAllRead(),
              child: Text(
                'Mark all read',
                style: TextStyle(
                  color: palette.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: palette.primaryFixed,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.notifications_none_rounded,
                        size: 34,
                        color: palette.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'All caught up!',
                      style: context.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Incoming messages, missed calls, and updates will appear here.',
                      textAlign: TextAlign.center,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: () =>
                  ref.read(notificationsProvider.notifier).refresh(),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: items.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  indent: 72,
                  color: palette.outlineVariant.withValues(alpha: 0.35),
                ),
                itemBuilder: (context, index) {
                  final n = items[index];
                  return _NotificationTile(
                    notification: n,
                    icon: _iconForType(n.type),
                    timeLabel: _timeLabel(n.createdAt),
                    onTap: () {
                      ref.read(notificationsProvider.notifier).markRead(n.id);
                      if (n.route != null &&
                          n.route!.isNotEmpty &&
                          n.route != '/notifications') {
                        context.push(n.route!);
                      }
                    },
                    onDismissed: () =>
                        ref.read(notificationsProvider.notifier).remove(n.id),
                  );
                },
              ),
            ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.icon,
    required this.timeLabel,
    required this.onTap,
    required this.onDismissed,
  });

  final AppNotification notification;
  final IconData icon;
  final String timeLabel;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isMissed = notification.type == 'CALL_MISSED';

    return Dismissible(
      key: ValueKey(notification.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismissed(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: palette.errorContainer,
        child: Icon(Icons.delete_outline_rounded, color: palette.error),
      ),
      child: Material(
        color: notification.isRead
            ? Colors.transparent
            : palette.primaryFixed.withValues(alpha: 0.25),
        child: ListTile(
          onTap: onTap,
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isMissed
                  ? palette.errorContainer
                  : palette.primaryFixed.withValues(alpha: 0.8),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: isMissed ? palette.error : palette.primary,
              size: 22,
            ),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  notification.title,
                  style: context.textTheme.bodyMedium?.copyWith(
                    fontWeight:
                        notification.isRead ? FontWeight.w600 : FontWeight.w800,
                  ),
                ),
              ),
              Text(
                timeLabel,
                style: context.textTheme.labelSmall?.copyWith(
                  color: palette.onSurfaceVariant,
                ),
              ),
            ],
          ),
          subtitle: Text(
            notification.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.bodySmall?.copyWith(
              color: palette.onSurfaceVariant,
            ),
          ),
          trailing: notification.isRead
              ? null
              : Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: palette.primary,
                    shape: BoxShape.circle,
                  ),
                ),
        ),
      ),
    );
  }
}
