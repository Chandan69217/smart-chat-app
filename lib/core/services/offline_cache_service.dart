import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Durable local JSON cache stored in the app's documents directory so chats,
/// messages, contacts, calls, statuses, channels, and settings open instantly
/// even when the device is offline.
///
/// Writes are performed atomically (`.tmp` + rename) to prevent corruption on
/// unexpected app termination.
class OfflineCacheService {
  Directory? _overrideDir;

  OfflineCacheService({Directory? cacheDir}) : _overrideDir = cacheDir;

  Future<Directory?> _dir() async {
    if (_overrideDir != null) {
      if (!await _overrideDir!.exists()) {
        await _overrideDir!.create(recursive: true);
      }
      return _overrideDir;
    }
    if (kIsWeb) return null;
    try {
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}/candy_offline_cache');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _overrideDir = dir;
      return dir;
    } catch (_) {
      return null;
    }
  }

  String _safeName(String key) =>
      key.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');

  Future<void> writeJson(String key, Object value) async {
    try {
      final dir = await _dir();
      if (dir == null) return;
      final name = _safeName(key);
      final target = File('${dir.path}/$name.json');
      final tmp = File('${dir.path}/$name.json.tmp');
      await tmp.writeAsString(jsonEncode(value), flush: true);
      if (await target.exists()) await target.delete();
      await tmp.rename(target.path);
    } catch (_) {
      // Never crash app flows if local disk write fails.
    }
  }

  Future<Map<String, dynamic>?> readMap(String key) async {
    try {
      final dir = await _dir();
      if (dir == null) return null;
      final file = File('${dir.path}/${_safeName(key)}.json');
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<List<dynamic>?> readList(String key) async {
    try {
      final dir = await _dir();
      if (dir == null) return null;
      final file = File('${dir.path}/${_safeName(key)}.json');
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      return decoded is List<dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> remove(String key) async {
    try {
      final dir = await _dir();
      if (dir == null) return;
      final file = File('${dir.path}/${_safeName(key)}.json');
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> clearAll() async {
    try {
      final dir = await _dir();
      if (dir == null) return;
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
      if (_overrideDir != null && !await _overrideDir!.exists()) {
        await _overrideDir!.create(recursive: true);
      }
    } catch (_) {}
  }
}

final offlineCacheProvider = Provider<OfflineCacheService>(
  (_) => OfflineCacheService(),
);
