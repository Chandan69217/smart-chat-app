import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

enum PrivacyVisibility {
  everyone('Everyone'),
  contacts('My Contacts'),
  nobody('Nobody');

  const PrivacyVisibility(this.label);
  final String label;
}

class LinkedDevice {
  const LinkedDevice({
    required this.id,
    required this.name,
    required this.platform,
    required this.lastActive,
  });

  final String id;
  final String name;
  final String platform;
  final String lastActive;
}

class AppSettingsState {
  const AppSettingsState({
    this.lastSeen = PrivacyVisibility.everyone,
    this.profilePhoto = PrivacyVisibility.everyone,
    this.about = PrivacyVisibility.contacts,
    this.readReceipts = true,
    this.disappearingMessages = 'Off',
    this.enterIsSend = false,
    this.fontSizeScale = 1.0,
    this.wallpaperIndex = 0,
    this.chatLockPin = '1234',
    this.conversationTones = true,
    this.messageNotifications = true,
    this.groupNotifications = true,
    this.callRingtone = true,
    this.vibrate = true,
    this.showPreviews = true,
    this.twoStepVerification = false,
    this.appLock = false,
    this.autoDownloadWifi = true,
    this.autoDownloadCellular = false,
    this.cacheSizeMb = 0.0,
    this.linkedDevices = const [],
  });

  final PrivacyVisibility lastSeen;
  final PrivacyVisibility profilePhoto;
  final PrivacyVisibility about;
  final bool readReceipts;
  final String disappearingMessages;
  final bool enterIsSend;
  final double fontSizeScale;
  final int wallpaperIndex;
  final String chatLockPin;
  final bool conversationTones;
  final bool messageNotifications;
  final bool groupNotifications;
  final bool callRingtone;
  final bool vibrate;
  final bool showPreviews;
  final bool twoStepVerification;
  final bool appLock;
  final bool autoDownloadWifi;
  final bool autoDownloadCellular;
  final double cacheSizeMb;
  final List<LinkedDevice> linkedDevices;

  AppSettingsState copyWith({
    PrivacyVisibility? lastSeen,
    PrivacyVisibility? profilePhoto,
    PrivacyVisibility? about,
    bool? readReceipts,
    String? disappearingMessages,
    bool? enterIsSend,
    double? fontSizeScale,
    int? wallpaperIndex,
    String? chatLockPin,
    bool? conversationTones,
    bool? messageNotifications,
    bool? groupNotifications,
    bool? callRingtone,
    bool? vibrate,
    bool? showPreviews,
    bool? twoStepVerification,
    bool? appLock,
    bool? autoDownloadWifi,
    bool? autoDownloadCellular,
    double? cacheSizeMb,
    List<LinkedDevice>? linkedDevices,
  }) {
    return AppSettingsState(
      lastSeen: lastSeen ?? this.lastSeen,
      profilePhoto: profilePhoto ?? this.profilePhoto,
      about: about ?? this.about,
      readReceipts: readReceipts ?? this.readReceipts,
      disappearingMessages: disappearingMessages ?? this.disappearingMessages,
      enterIsSend: enterIsSend ?? this.enterIsSend,
      fontSizeScale: fontSizeScale ?? this.fontSizeScale,
      wallpaperIndex: wallpaperIndex ?? this.wallpaperIndex,
      chatLockPin: chatLockPin ?? this.chatLockPin,
      conversationTones: conversationTones ?? this.conversationTones,
      messageNotifications: messageNotifications ?? this.messageNotifications,
      groupNotifications: groupNotifications ?? this.groupNotifications,
      callRingtone: callRingtone ?? this.callRingtone,
      vibrate: vibrate ?? this.vibrate,
      showPreviews: showPreviews ?? this.showPreviews,
      twoStepVerification: twoStepVerification ?? this.twoStepVerification,
      appLock: appLock ?? this.appLock,
      autoDownloadWifi: autoDownloadWifi ?? this.autoDownloadWifi,
      autoDownloadCellular: autoDownloadCellular ?? this.autoDownloadCellular,
      cacheSizeMb: cacheSizeMb ?? this.cacheSizeMb,
      linkedDevices: linkedDevices ?? this.linkedDevices,
    );
  }
}

/// Live settings synced with `/api/settings/**`.
class AppSettingsNotifier extends Notifier<AppSettingsState> {
  @override
  AppSettingsState build() => const AppSettingsState();

  Future<void> refresh() async {
    if (ref.read(authTokenProvider) == null) return;
    final json = await ref.read(apiClientProvider).get('/settings');
    final s = json['settings'] as Map<String, dynamic>?;
    if (s == null) return;
    final devicesRaw = (s['linkedDevices'] as List<dynamic>? ?? []);
    state = AppSettingsState(
      lastSeen: _parseVis(s['lastSeenVisibility'] as String?),
      profilePhoto: _parseVis(s['profilePhotoVisibility'] as String?),
      about: _parseVis(s['aboutVisibility'] as String?),
      readReceipts: s['readReceipts'] as bool? ?? true,
      disappearingMessages: s['disappearingDefault'] as String? ?? 'Off',
      enterIsSend: s['enterIsSend'] as bool? ?? false,
      fontSizeScale: (s['fontSizeScale'] as num?)?.toDouble() ?? 1.0,
      wallpaperIndex: (s['wallpaperIndex'] as num?)?.toInt() ?? 0,
      chatLockPin: s['chatLockPin'] as String? ?? '1234',
      conversationTones: s['conversationTones'] as bool? ?? true,
      messageNotifications: s['messageNotifications'] as bool? ?? true,
      groupNotifications: s['groupNotifications'] as bool? ?? true,
      callRingtone: s['callRingtone'] as bool? ?? true,
      vibrate: s['vibrate'] as bool? ?? true,
      showPreviews: s['showPreviews'] as bool? ?? true,
      twoStepVerification: s['twoStepVerification'] as bool? ?? false,
      appLock: s['appLock'] as bool? ?? false,
      autoDownloadWifi: s['autoDownloadWifi'] as bool? ?? true,
      autoDownloadCellular: s['autoDownloadCellular'] as bool? ?? false,
      cacheSizeMb: (s['cacheSizeMb'] as num?)?.toDouble() ?? 0.0,
      linkedDevices: devicesRaw.map((e) {
        final d = e as Map<String, dynamic>;
        return LinkedDevice(
          id: d['id'] as String,
          name: d['name'] as String? ?? 'Device',
          platform: d['platform'] as String? ?? 'Web',
          lastActive: d['lastActiveAt'] as String? ?? 'Active now',
        );
      }).toList(),
    );
  }

  void update(AppSettingsState Function(AppSettingsState s) transform) {
    final next = transform(state);
    state = next;
    if (ref.read(authTokenProvider) != null) {
      ref.read(apiClientProvider).patch('/settings', body: {
        'lastSeenVisibility': _encodeVis(next.lastSeen),
        'profilePhotoVisibility': _encodeVis(next.profilePhoto),
        'aboutVisibility': _encodeVis(next.about),
        'readReceipts': next.readReceipts,
        'disappearingDefault': next.disappearingMessages,
        'enterIsSend': next.enterIsSend,
        'fontSizeScale': next.fontSizeScale,
        'wallpaperIndex': next.wallpaperIndex,
        'chatLockPin': next.chatLockPin,
        'conversationTones': next.conversationTones,
        'messageNotifications': next.messageNotifications,
        'groupNotifications': next.groupNotifications,
        'callRingtone': next.callRingtone,
        'vibrate': next.vibrate,
        'showPreviews': next.showPreviews,
        'twoStepVerification': next.twoStepVerification,
        'appLock': next.appLock,
        'autoDownloadWifi': next.autoDownloadWifi,
        'autoDownloadCellular': next.autoDownloadCellular,
      }).catchError((_) => <String, dynamic>{});
    }
  }

  void clearCache() => state = state.copyWith(cacheSizeMb: 0.0);

  void linkDevice(String name, String platform) {
    final temp = LinkedDevice(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      platform: platform,
      lastActive: 'Active now',
    );
    state = state.copyWith(linkedDevices: [temp, ...state.linkedDevices]);
    if (ref.read(authTokenProvider) != null) {
      ref.read(apiClientProvider).post('/settings/devices', body: {
        'name': name,
        'platform': platform,
      }).then((_) => refresh()).catchError((_) {});
    }
  }

  void removeDevice(String id) {
    state = state.copyWith(
      linkedDevices: state.linkedDevices.where((d) => d.id != id).toList(),
    );
    if (ref.read(authTokenProvider) != null) {
      ref
          .read(apiClientProvider)
          .delete('/settings/devices/$id')
          .catchError((_) => <String, dynamic>{});
    }
  }

  PrivacyVisibility _parseVis(String? raw) => switch (raw) {
        'CONTACTS' => PrivacyVisibility.contacts,
        'NOBODY' => PrivacyVisibility.nobody,
        _ => PrivacyVisibility.everyone,
      };

  String _encodeVis(PrivacyVisibility v) => switch (v) {
        PrivacyVisibility.everyone => 'EVERYONE',
        PrivacyVisibility.contacts => 'CONTACTS',
        PrivacyVisibility.nobody => 'NOBODY',
      };
}

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettingsState>(
  AppSettingsNotifier.new,
);
