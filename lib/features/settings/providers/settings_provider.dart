import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/disappearing_timers.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/upload_service.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/services/secure_storage_service.dart';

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
    this.hasChatLockPin = false,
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
  final bool hasChatLockPin;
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
    bool? hasChatLockPin,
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
      hasChatLockPin: hasChatLockPin ?? this.hasChatLockPin,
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

  Future<void> loadFromCache() async {
    final s = await ref.read(offlineCacheProvider).readMap('settings');
    if (s != null) _applyServerMap(s);
  }

  Future<void> refresh() async {
    if (ref.read(authTokenProvider) == null) return;
    final json = await ref.read(apiClientProvider).get('/settings');
    final s = json['settings'] as Map<String, dynamic>?;
    if (s == null) return;
    ref.read(offlineCacheProvider).writeJson('settings', s);
    _applyServerMap(s);
  }

  void _applyServerMap(Map<String, dynamic> s) {
    final devicesRaw = (s['linkedDevices'] as List<dynamic>? ?? []);
    final hasPin = s['hasChatLockPin'] as bool? ?? false;
    ref.read(secureStorageProvider).writeHasChatLockPin(hasPin).catchError((_) {});
    state = AppSettingsState(
      lastSeen: _parseVis(s['lastSeenVisibility'] as String?),
      profilePhoto: _parseVis(s['profilePhotoVisibility'] as String?),
      about: _parseVis(s['aboutVisibility'] as String?),
      readReceipts: s['readReceipts'] as bool? ?? true,
      disappearingMessages: kDisappearingTimerValues.contains(
        s['disappearingDefault'] as String?,
      )
          ? (s['disappearingDefault'] as String)
          : 'Off',
      enterIsSend: s['enterIsSend'] as bool? ?? false,
      fontSizeScale: (s['fontSizeScale'] as num?)?.toDouble() ?? 1.0,
      wallpaperIndex: (s['wallpaperIndex'] as num?)?.toInt() ?? 0,
      hasChatLockPin: hasPin,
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

  Future<void> setChatLockPin(String pin) async {
    await ref.read(apiClientProvider).post(
      '/settings/chat-lock-pin',
      body: {'pin': pin},
    );
    await ref.read(secureStorageProvider).writeHasChatLockPin(true);
    state = state.copyWith(hasChatLockPin: true);
  }

  Future<bool> verifyChatLockPin(String pin) async {
    try {
      final res = await ref.read(apiClientProvider).post(
        '/settings/chat-lock-pin/verify',
        body: {'pin': pin},
      );
      return res['valid'] as bool? ?? false;
    } on ApiException {
      return false;
    }
  }

  Future<double> clearCache() async {
    final freedMb = await ref.read(uploadServiceProvider).clearCache();
    state = state.copyWith(cacheSizeMb: 0.0);
    return freedMb;
  }

  /// Device linking is intentionally disabled until Phase 5 QR/key verification.
  Future<void> linkDevice(String name, String platform) {
    throw const ApiException(
      501,
      'QR device linking is coming in a future security update.',
      code: 'NOT_IMPLEMENTED',
    );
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
