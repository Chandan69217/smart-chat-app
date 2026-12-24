import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/notification_service.dart';
import '../../calls/utils/call_log_codec.dart';
import '../../settings/providers/settings_provider.dart';
import '../models/app_notification.dart';

/// Tracks which chat thread is currently open on screen so we don't pop a
/// noisy banner notification for the exact chat the user is actively reading.
class ActiveChatThreadNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setActive(String? threadId) => state = threadId;
}

final activeChatThreadProvider =
    NotifierProvider<ActiveChatThreadNotifier, String?>(
  ActiveChatThreadNotifier.new,
);

/// Holds notifications synced with `/api/notifications/**` and triggers real
/// local OS notifications for live Socket.IO events respecting user preferences.
class NotificationsNotifier extends Notifier<List<AppNotification>> {
  @override
  List<AppNotification> build() => const [];

  void clearLocal() => state = const [];

  Future<void> refresh() async {
    if (ref.read(authTokenProvider) == null) return;
    final res = await ref.read(apiClientProvider).get('/notifications');
    final raw = res['notifications'] as List<dynamic>? ?? [];
    state = raw
        .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> handleIncomingSocket(Map<String, dynamic> payload) async {
    final notif = AppNotification.fromJson(payload);
    state = [notif, ...state.where((n) => n.id != notif.id)];

    final settings = ref.read(appSettingsProvider);
    final allow = switch (notif.type) {
      'MESSAGE' => settings.messageNotifications,
      'GROUP_MESSAGE' => settings.groupNotifications,
      'CALL_INCOMING' || 'CALL_MISSED' => settings.callRingtone,
      _ => true,
    };
    if (!allow) return;

    // Suppress message banner if user is already reading that exact chat.
    final data = payload['data'];
    final threadId = data is Map ? data['threadId'] as String? : null;
    if ((notif.type == 'MESSAGE' || notif.type == 'GROUP_MESSAGE') &&
        threadId != null &&
        threadId == ref.read(activeChatThreadProvider)) {
      return;
    }

    final channelId = switch (notif.type) {
      'CALL_INCOMING' => NotificationService.callsChannelId,
      'CALL_MISSED' => NotificationService.missedCallsChannelId,
      'MESSAGE' => NotificationService.messagesChannelId,
      'GROUP_MESSAGE' => NotificationService.groupMessagesChannelId,
      _ => NotificationService.generalChannelId,
    };

    final decodedCall = CallLogCodec.tryDecode(notif.body);
    final cleanBody = decodedCall?.previewSnippet ?? notif.body;
    final visibleBody =
        settings.showPreviews ? cleanBody : 'New notification';

    await NotificationService.instance.show(
      id: notif.id.hashCode & 0x7fffffff,
      title: notif.title,
      body: visibleBody,
      channelId: channelId,
      payload: notif.route,
      playSound: payload['playSound'] as bool? ?? settings.conversationTones,
      vibrate: payload['vibrate'] as bool? ?? settings.vibrate,
    );
  }

  Future<void> markRead(String id) async {
    state = [
      for (final n in state)
        if (n.id == id) n.copyWith(isRead: true) else n,
    ];
    if (ref.read(authTokenProvider) == null) return;
    try {
      await ref.read(apiClientProvider).patch('/notifications/$id/read');
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    state = [for (final n in state) n.copyWith(isRead: true)];
    if (ref.read(authTokenProvider) == null) return;
    try {
      await ref.read(apiClientProvider).post('/notifications/read-all');
    } catch (_) {}
  }

  Future<void> remove(String id) async {
    state = state.where((n) => n.id != id).toList();
    if (ref.read(authTokenProvider) == null) return;
    try {
      await ref.read(apiClientProvider).delete('/notifications/$id');
    } catch (_) {}
  }

  /// Fires a test notification through the backend (when signed in) and always
  /// displays an immediate local OS notification so the user can verify sound,
  /// vibration, and previews immediately.
  Future<void> sendTestNotification() async {
    final settings = ref.read(appSettingsProvider);
    final body = settings.showPreviews
        ? 'Real-time Candy notifications are active!'
        : 'New notification';

    if (ref.read(authTokenProvider) != null) {
      try {
        await ref.read(apiClientProvider).post(
          '/notifications/test',
          body: {
            'title': 'Candy Messenger',
            'body': 'Real-time Candy notifications are active!',
          },
        );
        return;
      } catch (_) {
        // Fall back to direct local OS notification when backend is offline.
      }
    }

    final local = AppNotification(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      type: 'SYSTEM',
      title: 'Candy Messenger',
      body: body,
      route: '/notifications',
      createdAt: DateTime.now(),
    );
    state = [local, ...state];
    await NotificationService.instance.show(
      id: local.id.hashCode & 0x7fffffff,
      title: local.title,
      body: body,
      channelId: NotificationService.generalChannelId,
      payload: '/notifications',
      playSound: settings.conversationTones,
      vibrate: settings.vibrate,
    );
  }
}

final notificationsProvider =
    NotifierProvider<NotificationsNotifier, List<AppNotification>>(
  NotificationsNotifier.new,
);

final unreadNotificationsCountProvider = Provider<int>(
  (ref) => ref.watch(notificationsProvider).where((n) => !n.isRead).length,
);
