import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypted key-value storage wrapper backed by Android Keystore / iOS Keychain.
/// Used for sensitive secrets such as the access token copy and local chat lock
/// state instead of plaintext SharedPreferences.
class SecureStorageService {
  SecureStorageService()
      : _storage = const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        );

  final FlutterSecureStorage _storage;

  static const _kAccessTokenKey = 'candy_secure_access_token';
  static const _kHasPinKey = 'candy_has_chat_lock_pin';

  Future<String?> readAccessToken() => _storage.read(key: _kAccessTokenKey);

  Future<void> writeAccessToken(String? token) {
    if (token == null || token.isEmpty) {
      return _storage.delete(key: _kAccessTokenKey);
    }
    return _storage.write(key: _kAccessTokenKey, value: token);
  }

  Future<bool> readHasChatLockPin() async {
    return (await _storage.read(key: _kHasPinKey)) == 'true';
  }

  Future<void> writeHasChatLockPin(bool hasPin) {
    return _storage.write(key: _kHasPinKey, value: hasPin ? 'true' : 'false');
  }
}

final secureStorageProvider = Provider<SecureStorageService>(
  (_) => SecureStorageService(),
);
