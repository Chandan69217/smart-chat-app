import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/socket_service.dart';
import '../../../core/network/upload_service.dart';
import '../../../core/services/app_storage.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../shared/models/user_profile.dart';
import '../../calls/providers/calls_provider.dart';
import '../../chats/providers/chats_provider.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../../notifications/providers/notifications_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../../status/providers/channels_provider.dart';
import '../../status/providers/status_provider.dart';

/// Holds the authenticated user's profile persisted locally & backed by `/api/auth/**`.
class CurrentUserNotifier extends Notifier<UserProfile> {
  @override
  UserProfile build() {
    final saved = ref.read(appStorageProvider).userJson;
    if (saved != null) {
      return _fromMap(saved);
    }
    return const UserProfile(
      name: '',
      bio: '',
      phone: '',
      avatarPath: '',
      status: PresenceStatus.online,
    );
  }

  UserProfile _fromMap(Map<String, dynamic> user) => UserProfile(
        id: user['id'] as String?,
        name: user['name'] as String? ?? 'Candy User',
        bio: user['bio'] as String? ?? '',
        phone: user['phone'] as String? ?? '',
        avatarPath: user['avatarUrl'] as String? ?? '',
        status: _parseStatus(user['status'] as String?),
      );

  void setFromServer(Map<String, dynamic> user) {
    state = _fromMap(user);
    ref.read(appStorageProvider).setUserJson(user);
  }

  void updatePhone(String phone) {
    state = state.copyWith(phone: phone);
  }

  /// Updates the user's profile both locally and on the server, then refreshes
  /// dependent providers so every screen reflects the changes immediately.
  Future<void> updateProfile({
    String? name,
    String? bio,
    String? phone,
    String? avatarPath,
  }) async {
    final nextName =
        (name != null && name.trim().isNotEmpty) ? name.trim() : null;
    final nextBio = bio?.trim();
    String? avatarUrlToSave =
        (avatarPath != null && avatarPath.trim().isNotEmpty)
            ? avatarPath.trim()
            : null;

    if (ref.read(authTokenProvider) != null &&
        avatarUrlToSave != null &&
        !avatarUrlToSave.startsWith('http://') &&
        !avatarUrlToSave.startsWith('https://') &&
        !avatarUrlToSave.startsWith('assets/') &&
        File(avatarUrlToSave).existsSync()) {
      final uploaded = await ref.read(uploadServiceProvider).uploadFile(
            filePath: avatarUrlToSave,
            purpose: UploadPurpose.avatar,
          );
      avatarUrlToSave = uploaded.url;
    }

    final nextAvatar = avatarUrlToSave;

    state = state.copyWith(
      name: nextName,
      bio: nextBio,
      avatarPath: nextAvatar,
    );

    final updatedJson = <String, dynamic>{
      if (state.id != null) 'id': state.id,
      'name': state.name,
      'bio': state.bio,
      'phone': state.phone,
      'avatarUrl': state.avatarPath,
      'status': state.status.name.toUpperCase(),
    };
    await ref.read(appStorageProvider).setUserJson(updatedJson);

    if (ref.read(authTokenProvider) == null) return;
    final res = await ref.read(apiClientProvider).patch('/auth/me', body: {
      'name': ?nextName,
      'bio': ?nextBio,
      'avatarUrl': ?nextAvatar,
    });
    if (res['user'] is Map<String, dynamic>) {
      setFromServer(res['user'] as Map<String, dynamic>);
    }

    // Refresh dependent lists so updated name/bio/avatar propagate everywhere.
    await Future.wait([
      ref.read(contactsProvider.notifier).refresh().catchError((_) {}),
      ref.read(chatsProvider.notifier).refresh().catchError((_) {}),
      ref.read(statusProvider.notifier).refresh().catchError((_) {}),
      ref.read(callsProvider.notifier).refresh().catchError((_) {}),
    ]);
  }

  PresenceStatus _parseStatus(String? raw) => switch (raw) {
        'ONLINE' => PresenceStatus.online,
        'AWAY' => PresenceStatus.away,
        'BUSY' => PresenceStatus.busy,
        _ => PresenceStatus.offline,
      };
}

final currentUserProvider = NotifierProvider<CurrentUserNotifier, UserProfile>(
  CurrentUserNotifier.new,
);

/// Service handling OTP request (dummy SMS), OTP verify, persistent session
/// hydration, online/offline presence updates, and sign-out.
class AuthApiService {
  AuthApiService(this._ref);
  final Ref _ref;

  Future<String?> requestOtp(String phone) async {
    final normalized = phone.replaceAll(RegExp(r'[^\d+]'), '');
    final res = await _ref.read(apiClientProvider).post(
      '/auth/request-otp',
      body: {'phone': normalized},
    );
    _ref.read(currentUserProvider.notifier).updatePhone(normalized);
    return res['devOtp'] as String?;
  }

  Future<bool> verifyOtp(String phone, String code) async {
    final normalized = phone.replaceAll(RegExp(r'[^\d+]'), '');
    final res = await _ref.read(apiClientProvider).post(
      '/auth/verify-otp',
      body: {'phone': normalized, 'code': code.trim()},
    );

    final token = res['token'] as String;
    _ref.read(authTokenProvider.notifier).setToken(token);
    if (res['user'] is Map<String, dynamic>) {
      _ref.read(currentUserProvider.notifier).setFromServer(
            res['user'] as Map<String, dynamic>,
          );
    }
    _ref.read(socketServiceProvider).connect();
    await hydrateFromServer();
    return res['isNewUser'] as bool? ?? false;
  }

  Future<void> refreshMe() async {
    if (_ref.read(authTokenProvider) == null) return;
    final res = await _ref.read(apiClientProvider).get('/auth/me');
    if (res['user'] is Map<String, dynamic>) {
      _ref.read(currentUserProvider.notifier).setFromServer(
            res['user'] as Map<String, dynamic>,
          );
    }
  }

  /// Loads cached chats (and messages), contacts, calls, statuses, channels,
  /// and settings from local disk immediately so the app works offline.
  Future<void> hydrateFromCache() async {
    await Future.wait([
      _ref.read(chatsProvider.notifier).loadFromCache(),
      _ref.read(contactsProvider.notifier).loadFromCache(),
      _ref.read(callsProvider.notifier).loadFromCache(),
      _ref.read(statusProvider.notifier).loadFromCache(),
      _ref.read(channelsProvider.notifier).loadFromCache(),
      _ref.read(appSettingsProvider.notifier).loadFromCache(),
    ]);
  }

  Future<void> hydrateFromServer() async {
    if (_ref.read(authTokenProvider) == null) return;
    try {
      await Future.wait([
        refreshMe(),
        _ref.read(contactsProvider.notifier).refresh(),
        _ref.read(chatsProvider.notifier).refresh(),
        _ref.read(callsProvider.notifier).refresh(),
        _ref.read(statusProvider.notifier).refresh(),
        _ref.read(channelsProvider.notifier).refresh(),
        _ref.read(appSettingsProvider.notifier).refresh(),
        _ref.read(notificationsProvider.notifier).refresh(),
      ]);
    } catch (_) {
      // Keeps app responsive when backend is temporarily unreachable.
    }
  }

  Future<void> updatePresence(String status) async {
    if (_ref.read(authTokenProvider) == null) return;
    try {
      await _ref.read(apiClientProvider).post(
        '/auth/presence',
        body: {'status': status},
      );
    } catch (_) {
      // Non-blocking lifecycle update.
    }
  }

  void signOut() {
    updatePresence('OFFLINE');
    _ref.read(socketServiceProvider).disconnect();
    // Note: intentionally does NOT reset onboardingCompleted so onboarding never repeats!
    _ref.read(authTokenProvider.notifier).setToken(null);
    _ref.read(appStorageProvider).setUserJson(null);
    _ref.read(offlineCacheProvider).clearAll();
    _ref.read(chatsProvider.notifier).clearLocal();
    _ref.read(contactsProvider.notifier).clearLocal();
    _ref.read(callsProvider.notifier).clearLocal();
    _ref.read(statusProvider.notifier).clearLocal();
    _ref.read(channelsProvider.notifier).clearLocal();
    _ref.read(notificationsProvider.notifier).clearLocal();
  }
}

final authApiProvider = Provider<AuthApiService>(AuthApiService.new);

class CountryCodeNotifier extends Notifier<String> {
  @override
  String build() => '+91';

  void setCode(String code) => state = code;
}

final countryCodeProvider = NotifierProvider<CountryCodeNotifier, String>(
  CountryCodeNotifier.new,
);
