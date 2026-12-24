import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../notifications/providers/notifications_provider.dart';
import '../providers/settings_provider.dart';

class NotificationsSettingsScreen extends ConsumerWidget {
  const NotificationsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final s = ref.watch(appSettingsProvider);
    final update = ref.read(appSettingsProvider.notifier).update;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Notifications')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
              color: palette.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: palette.primaryFixed),
            ),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  title: const Text('Conversation tones'),
                  subtitle: const Text(
                    'Play sounds for incoming & outgoing messages',
                  ),
                  value: s.conversationTones,
                  activeTrackColor: palette.primary,
                  onChanged: (v) =>
                      update((st) => st.copyWith(conversationTones: v)),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  title: const Text('Message notifications'),
                  value: s.messageNotifications,
                  activeTrackColor: palette.primary,
                  onChanged: (v) =>
                      update((st) => st.copyWith(messageNotifications: v)),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  title: const Text('Group notifications'),
                  value: s.groupNotifications,
                  activeTrackColor: palette.primary,
                  onChanged: (v) =>
                      update((st) => st.copyWith(groupNotifications: v)),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  title: const Text('Call ringtone'),
                  value: s.callRingtone,
                  activeTrackColor: palette.primary,
                  onChanged: (v) =>
                      update((st) => st.copyWith(callRingtone: v)),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  title: const Text('Vibrate'),
                  value: s.vibrate,
                  activeTrackColor: palette.primary,
                  onChanged: (v) => update((st) => st.copyWith(vibrate: v)),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  title: const Text('Show previews'),
                  subtitle: const Text('Display message text in notifications'),
                  value: s.showPreviews,
                  activeTrackColor: palette.primary,
                  onChanged: (v) =>
                      update((st) => st.copyWith(showPreviews: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppButton(
            label: 'Send Test Notification',
            trailingIcon: Icons.notifications_active_rounded,
            onPressed: () async {
              await PermissionService.requestNotifications(context);
              await ref
                  .read(notificationsProvider.notifier)
                  .sendTestNotification();
              if (context.mounted) {
                showAppSnackBar(context, 'Test notification sent');
              }
            },
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () => context.push('/notifications'),
            icon: Icon(Icons.inbox_rounded, color: palette.primary),
            label: Text(
              'Open Notification Center',
              style: TextStyle(
                color: palette.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
