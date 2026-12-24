import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Native OS notification wrapper powered by `flutter_local_notifications`.
/// Registers separate Android notification channels just like WhatsApp:
/// - **Messages** (`candy_messages`) — heads-up banners for direct messages
/// - **Group Messages** (`candy_group_messages`) — group chat alerts
/// - **Incoming Calls** (`candy_calls`) — max-priority ring & call category
/// - **Missed Calls** (`candy_missed_calls`) — high-priority missed call alerts
/// - **General & Updates** (`candy_general`) — status replies & app alerts
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String messagesChannelId = 'candy_messages';
  static const String groupMessagesChannelId = 'candy_group_messages';
  static const String callsChannelId = 'candy_calls';
  static const String missedCallsChannelId = 'candy_missed_calls';
  static const String generalChannelId = 'candy_general';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  void Function(String? route)? onTapRoute;
  void Function(String actionId, String? payload)? onAction;

  Future<void> init({
    void Function(String? route)? onSelectRoute,
    void Function(String actionId, String? payload)? onSelectAction,
  }) async {
    if (onSelectRoute != null) onTapRoute = onSelectRoute;
    if (onSelectAction != null) onAction = onSelectAction;
    if (_initialized || kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      return;
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      const InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
      ),
      onDidReceiveNotificationResponse: (details) {
        if (details.actionId != null && details.actionId!.isNotEmpty) {
          onAction?.call(details.actionId!, details.payload);
        } else {
          onTapRoute?.call(details.payload);
        }
      },
    );

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          messagesChannelId,
          'Messages',
          description: 'Incoming direct chat messages',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          groupMessagesChannelId,
          'Group Messages',
          description: 'Incoming group chat messages',
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          callsChannelId,
          'Incoming Calls',
          description: 'Incoming voice and video calls',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          missedCallsChannelId,
          'Missed Calls',
          description: 'Alerts when you miss a voice or video call',
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          generalChannelId,
          'General & Updates',
          description: 'Status replies, invites, and app notifications',
          importance: Importance.defaultImportance,
          showBadge: true,
        ),
      );
    }

    _initialized = true;
  }

  Future<void> cancel(int id) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    if (!_initialized) await init();
    await _plugin.cancel(id);
  }

  Future<void> show({
    required int id,
    required String title,
    required String body,
    String channelId = messagesChannelId,
    String? payload,
    bool playSound = true,
    bool vibrate = true,
    bool isOngoingCall = false,
  }) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    if (!_initialized) await init();

    final channelName = switch (channelId) {
      groupMessagesChannelId => 'Group Messages',
      callsChannelId => 'Incoming Calls',
      missedCallsChannelId => 'Missed Calls',
      generalChannelId => 'General & Updates',
      _ => 'Messages',
    };

    final importance = switch (channelId) {
      callsChannelId || messagesChannelId => Importance.max,
      groupMessagesChannelId || missedCallsChannelId => Importance.high,
      _ => Importance.defaultImportance,
    };

    final priority = switch (channelId) {
      callsChannelId || messagesChannelId => Priority.max,
      groupMessagesChannelId || missedCallsChannelId => Priority.high,
      _ => Priority.defaultPriority,
    };

    final category = switch (channelId) {
      callsChannelId => AndroidNotificationCategory.call,
      missedCallsChannelId => AndroidNotificationCategory.missedCall,
      messagesChannelId ||
      groupMessagesChannelId =>
        AndroidNotificationCategory.message,
      _ => AndroidNotificationCategory.status,
    };

    final actions = isOngoingCall
        ? const [
            AndroidNotificationAction(
              'return_call',
              'Return',
              showsUserInterface: true,
            ),
            AndroidNotificationAction(
              'end_call',
              'End Call',
              cancelNotification: true,
            ),
          ]
        : switch (channelId) {
            messagesChannelId || groupMessagesChannelId => const [
                AndroidNotificationAction(
                  'open_chat',
                  'Open',
                  showsUserInterface: true,
                ),
                AndroidNotificationAction(
                  'mark_read',
                  'Mark Read',
                  cancelNotification: true,
                ),
              ],
            missedCallsChannelId => const [
                AndroidNotificationAction(
                  'open_calls',
                  'Call Back',
                  showsUserInterface: true,
                ),
              ],
            _ => const <AndroidNotificationAction>[],
          };

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: importance,
        priority: priority,
        playSound: playSound,
        enableVibration: vibrate,
        category: category,
        ongoing: isOngoingCall,
        autoCancel: !isOngoingCall,
        onlyAlertOnce: isOngoingCall,
        styleInformation: BigTextStyleInformation(
          body,
          contentTitle: title,
          summaryText: channelName,
        ),
        actions: actions,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: playSound,
        interruptionLevel: channelId == callsChannelId
            ? InterruptionLevel.timeSensitive
            : InterruptionLevel.active,
      ),
    );

    await _plugin.show(id, title, body, details, payload: payload);
  }
}
