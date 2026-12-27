import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/app_storage.dart';
import '../services/secure_storage_service.dart';

/// Environment-aware API base URL.
/// Override at build/run time with:
/// `flutter run --dart-define=API_BASE_URL=http://YOUR_IP:4000/api`
class ApiConfig {
  static const String _definedUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_definedUrl.isNotEmpty) return _definedUrl;
    if (!kIsWeb && Platform.isAndroid) {
      // return 'https://skillfonder.com/api';

      return 'http://10.0.2.2:4000/api';
    }
    // return 'https://skillfonder.com/api';

    return 'http://localhost:4000/api';
  }
}

class ApiException implements Exception {
  const ApiException(this.statusCode, this.message, {this.code});

  final int statusCode;
  final String message;
  final String? code;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Holds the active JWT access token persisted in SharedPreferences
/// so the user stays logged in across app restarts.
class AuthTokenNotifier extends Notifier<String?> {
  @override
  String? build() => ref.read(appStorageProvider).authToken;

  void setToken(String? token) {
    state = token;
    ref.read(appStorageProvider).setAuthToken(token);
    ref.read(secureStorageProvider).writeAccessToken(token).catchError((_) {});
  }
}

final authTokenProvider = NotifierProvider<AuthTokenNotifier, String?>(
  AuthTokenNotifier.new,
);

/// Pure Dart HTTP client (zero extra native dependencies) talking directly
/// to the Express + Prisma MySQL backend.
class ApiClient {
  ApiClient(this._readToken);

  final String? Function() _readToken;
  final HttpClient _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    final base = Uri.parse('${ApiConfig.baseUrl}$normalized');
    return query == null ? base : base.replace(queryParameters: query);
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
  }) => _send('POST', path, body: body);

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
  }) => _send('PATCH', path, body: body);

  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, String>? query,
  }) => _send('DELETE', path, query: query);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    final request = await _http.openUrl(method, _uri(path, query));
    request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');

    final token = _readToken();
    if (token != null && token.isNotEmpty) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }

    if (body != null) {
      final bytes = utf8.encode(jsonEncode(body));
      request.add(bytes);
    }

    final response = await request.close();
    final raw = await utf8.decoder.bind(response).join();
    final decoded = raw.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(raw) as Map<String, dynamic>;

    if (response.statusCode >= 400) {
      throw ApiException(
        response.statusCode,
        decoded['message'] as String? ?? 'Request failed',
        code: decoded['error'] as String?,
      );
    }

    return decoded;
  }
}

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(() => ref.read(authTokenProvider)),
);
