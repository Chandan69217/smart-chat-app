import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_chat/core/services/offline_cache_service.dart';

void main() {
  late Directory tempDir;
  late OfflineCacheService cache;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('candy_cache_test_');
    cache = OfflineCacheService(cacheDir: tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('writes and reads map atomically', () async {
    await cache.writeJson('settings', {'theme': 'dark', 'fontSize': 1.1});
    final read = await cache.readMap('settings');
    expect(read, {'theme': 'dark', 'fontSize': 1.1});
  });

  test('writes and reads list atomically', () async {
    await cache.writeJson('chats_threads', [
      {'id': 't1', 'name': 'Rahul'},
      {'id': 't2', 'name': 'Design Squad'},
    ]);
    final read = await cache.readList('chats_threads');
    expect(read?.length, 2);
    expect((read?.first as Map)['name'], 'Rahul');
  });

  test('removes individual entry and clears entire cache', () async {
    await cache.writeJson('calls', [
      {'id': 'c1'},
    ]);
    await cache.writeJson('contacts', [
      {'id': 'u1'},
    ]);
    await cache.remove('calls');
    expect(await cache.readList('calls'), isNull);
    expect(await cache.readList('contacts'), isNotNull);

    await cache.clearAll();
    expect(await cache.readList('contacts'), isNull);
  });
}
