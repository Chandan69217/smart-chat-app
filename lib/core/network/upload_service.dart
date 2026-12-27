import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'api_client.dart';

enum UploadPurpose {
  chatMedia('CHAT_MEDIA'),
  voice('VOICE'),
  document('DOCUMENT'),
  avatar('AVATAR'),
  groupIcon('GROUP_ICON'),
  status('STATUS');

  const UploadPurpose(this.apiValue);
  final String apiValue;
}

class UploadedMediaAsset {
  const UploadedMediaAsset({
    required this.id,
    required this.purpose,
    required this.mimeType,
    required this.sizeBytes,
    required this.originalName,
    required this.url,
    this.thumbnailUrl,
  });

  final String id;
  final String purpose;
  final String mimeType;
  final int sizeBytes;
  final String originalName;
  final String url;
  final String? thumbnailUrl;

  factory UploadedMediaAsset.fromJson(Map<String, dynamic> map) {
    return UploadedMediaAsset(
      id: map['id'] as String,
      purpose: map['purpose'] as String? ?? 'CHAT_MEDIA',
      mimeType: map['mimeType'] as String? ?? 'application/octet-stream',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      originalName: map['originalName'] as String? ?? 'file',
      url: map['url'] as String,
      thumbnailUrl: map['thumbnailUrl'] as String?,
    );
  }
}

class UploadCancelledException implements Exception {
  const UploadCancelledException();
  @override
  String toString() => 'Upload cancelled';
}

class UploadCancelToken {
  bool _cancelled = false;
  HttpClientRequest? _activeRequest;

  bool get isCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
    _activeRequest?.abort();
  }

  void _attach(HttpClientRequest req) {
    _activeRequest = req;
    if (_cancelled) req.abort();
  }
}

/// Authenticated multipart uploader & cached downloader for `/api/uploads/**`.
/// Uses pure `dart:io` `HttpClient` so zero extra native packages are needed.
class UploadService {
  UploadService(this._readToken);

  final String? Function() _readToken;
  final HttpClient _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20);
  final Map<String, Future<File?>> _inFlightDownloads = {};

  bool isProtectedUploadUrl(String url) =>
      (url.startsWith('http://') || url.startsWith('https://')) &&
      url.contains('/api/uploads/');

  String _guessMimeType(String filePath) {
    final ext = filePath.split('.').last.toLowerCase();
    return switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'mp4' => 'video/mp4',
      'mov' => 'video/quicktime',
      'webm' => 'video/webm',
      'm4a' => 'audio/mp4',
      'aac' => 'audio/aac',
      'mp3' => 'audio/mpeg',
      'ogg' => 'audio/ogg',
      'wav' => 'audio/wav',
      'pdf' => 'application/pdf',
      'txt' => 'text/plain',
      'csv' => 'text/csv',
      'zip' => 'application/zip',
      'doc' => 'application/msword',
      'docx' =>
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls' => 'application/vnd.ms-excel',
      'xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt' => 'application/vnd.ms-powerpoint',
      'pptx' =>
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      _ => 'application/octet-stream',
    };
  }

  String _safeFileName(String filePath) {
    final normalized = filePath.replaceAll('\\', '/');
    return normalized.split('/').last.replaceAll('"', '');
  }

  /// Uploads a local file to `POST /api/uploads` with progress and retry.
  Future<UploadedMediaAsset> uploadFile({
    required String filePath,
    required UploadPurpose purpose,
    String? mimeType,
    void Function(double progress)? onProgress,
    UploadCancelToken? cancelToken,
    int maxRetries = 2,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const ApiException(400, 'Selected file does not exist on device');
    }

    final token = _readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException(401, 'Please sign in before uploading media');
    }

    Object? lastError;
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      if (cancelToken?.isCancelled ?? false) {
        throw const UploadCancelledException();
      }
      try {
        return await _uploadOnce(
          file: file,
          token: token,
          purpose: purpose,
          mimeType: mimeType ?? _guessMimeType(filePath),
          onProgress: onProgress,
          cancelToken: cancelToken,
        );
      } on UploadCancelledException {
        rethrow;
      } on ApiException catch (e) {
        // Never retry deterministic 4xx client errors.
        if (e.statusCode >= 400 && e.statusCode < 500) rethrow;
        lastError = e;
      } catch (e) {
        lastError = e;
      }
      if (attempt < maxRetries) {
        await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
      }
    }
    throw lastError is Exception
        ? lastError
        : ApiException(500, 'Upload failed: $lastError');
  }

  Future<UploadedMediaAsset> _uploadOnce({
    required File file,
    required String token,
    required UploadPurpose purpose,
    required String mimeType,
    void Function(double progress)? onProgress,
    UploadCancelToken? cancelToken,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/uploads');
    final boundary =
        '----candy-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(99999)}';
    final fileName = _safeFileName(file.path);

    final prefix = utf8.encode(
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="purpose"\r\n\r\n'
      '${purpose.apiValue}\r\n'
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="file"; filename="$fileName"\r\n'
      'Content-Type: $mimeType\r\n\r\n',
    );
    final suffix = utf8.encode('\r\n--$boundary--\r\n');
    final fileLen = await file.length();
    final totalLen = prefix.length + fileLen + suffix.length;

    final request = await _http.postUrl(uri);
    cancelToken?._attach(request);
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    request.headers.set(
      HttpHeaders.contentTypeHeader,
      'multipart/form-data; boundary=$boundary',
    );
    request.contentLength = totalLen;

    var sent = 0;
    request.add(prefix);
    sent += prefix.length;
    onProgress?.call(totalLen == 0 ? 0 : sent / totalLen);

    await for (final chunk in file.openRead()) {
      if (cancelToken?.isCancelled ?? false) {
        request.abort();
        throw const UploadCancelledException();
      }
      request.add(chunk);
      sent += chunk.length;
      onProgress?.call((sent / totalLen).clamp(0.0, 0.99));
    }

    request.add(suffix);
    final response = await request.close();
    final raw = await utf8.decoder.bind(response).join();
    final decoded = raw.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(raw) as Map<String, dynamic>;

    if (response.statusCode >= 400) {
      throw ApiException(
        response.statusCode,
        decoded['message'] as String? ?? 'Upload failed',
        code: decoded['error'] as String?,
      );
    }

    onProgress?.call(1.0);
    final assetMap = decoded['asset'] as Map<String, dynamic>?;
    if (assetMap == null) {
      throw const ApiException(500, 'Server did not return uploaded asset');
    }
    return UploadedMediaAsset.fromJson(assetMap);
  }

  /// Downloads an authenticated `/api/uploads/:id` file into the app cache
  /// directory and reuses it across rebuilds and voice-note playback.
  Future<File?> downloadToCache(String url, {bool thumbnail = false}) {
    if (kIsWeb) return Future.value(null);
    final key = thumbnail ? '$url#thumb' : url;
    return _inFlightDownloads.putIfAbsent(key, () async {
      try {
        return await _downloadUncached(url, thumbnail: thumbnail);
      } finally {
        unawaited(
          Future<void>.delayed(
            const Duration(milliseconds: 50),
            () => _inFlightDownloads.remove(key),
          ),
        );
      }
    });
  }

  Future<File?> _downloadUncached(String url, {bool thumbnail = false}) async {
    final token = _readToken();
    if (token == null || token.isEmpty) return null;

    final dir = await getTemporaryDirectory();
    final cacheDir = Directory('${dir.path}/candy_media_cache');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    final safeHash = base64Url.encode(utf8.encode(url)).replaceAll('=', '');
    final ext = thumbnail ? '.webp' : '';
    final target = File('${cacheDir.path}/$safeHash$ext');
    if (await target.exists() && await target.length() > 0) {
      return target;
    }

    final req = await _http.getUrl(Uri.parse(url));
    req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final res = await req.close();
    if (res.statusCode != 200) return null;

    final tmp = File('${target.path}.part');
    final sink = tmp.openWrite();
    await res.pipe(sink);
    await sink.close();
    if (await target.exists()) await target.delete();
    await tmp.rename(target.path);
    return target;
  }

  /// Clears cached media files and returns freed megabytes.
  Future<double> clearCache() async {
    if (kIsWeb) return 0;
    try {
      final dir = await getTemporaryDirectory();
      final cacheDir = Directory('${dir.path}/candy_media_cache');
      if (!await cacheDir.exists()) return 0;
      var bytes = 0;
      await for (final entity in cacheDir.list(recursive: true)) {
        if (entity is File) bytes += await entity.length();
      }
      await cacheDir.delete(recursive: true);
      return bytes / (1024 * 1024);
    } catch (_) {
      return 0;
    }
  }
}

final uploadServiceProvider = Provider<UploadService>(
  (ref) => UploadService(() => ref.read(authTokenProvider)),
);
