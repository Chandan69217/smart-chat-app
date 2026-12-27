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
      return 'https://smart-chat-app-8q73.onrender.com/api';
    }
    return 'https://smart-chat-app-8q73.onrender.com/api';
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
    ..connectionTimeout = const Duration(seconds: 30);

  static const Duration _requestTimeout = Duration(seconds: 45);

  Uri _uri(String path, [Map<String, String>? query]) {
    final baseClean = ApiConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final normalized = path.startsWith('/') ? path : '/$path';
    final base = Uri.parse('$baseClean$normalized');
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
    final request = await _http
        .openUrl(method, _uri(path, query))
        .timeout(_requestTimeout);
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

    final response = await request.close().timeout(_requestTimeout);
    final raw = await utf8.decoder.bind(response).join().timeout(_requestTimeout);
    Map<String, dynamic> decoded;
    if (raw.isEmpty) {
      decoded = <String, dynamic>{};
    } else {
      try {
        final parsed = jsonDecode(raw);
        decoded = parsed is Map<String, dynamic>
            ? parsed
            : <String, dynamic>{};
      } on FormatException {
        throw ApiException(
          response.statusCode,
          'Unexpected response from server (${response.statusCode}).',
        );
      }
    }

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
