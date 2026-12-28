import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../models/status_update.dart';

/// Live 24h status updates backed by `/api/status/**` (zero static seed data).
class StatusNotifier extends Notifier<List<ContactStatusGroup>> {
  @override
  List<ContactStatusGroup> build() => const [];

  void clearLocal() => state = const [];

  Future<void> loadFromCache() async {
    final raw = await ref.read(offlineCacheProvider).readList('statuses');
    if (raw != null && raw.isNotEmpty && state.isEmpty) {
      _applyRaw(raw);
    }
  }

  Future<void> refresh() async {
    if (ref.read(authTokenProvider) == null) return;
    final json = await ref.read(apiClientProvider).get('/status');
    final raw = (json['statuses'] as List<dynamic>? ?? []);
    ref.read(offlineCacheProvider).writeJson('statuses', raw);
    _applyRaw(raw);
  }

  void _applyRaw(List<dynamic> raw) {
    state = raw.map((e) {
      final g = e as Map<String, dynamic>;
      final itemsRaw = (g['items'] as List<dynamic>? ?? []);
      return ContactStatusGroup(
        contactId: g['contactId'] as String,
        name: g['name'] as String? ?? 'User',
        avatarPath: g['avatarUrl'] as String? ?? '',
        isMine: g['isMine'] as bool? ?? false,
        items: itemsRaw.map((i) {
          final m = i as Map<String, dynamic>;
          final dt = DateTime.tryParse(m['createdAt'] as String? ?? '')?.toLocal() ??
              DateTime.now();
          final bgStart = _hexColor(m['bgStartHex'] as String?);
          final bgEnd = _hexColor(m['bgEndHex'] as String?);
          return StatusItem(
            id: m['id'] as String,
            timeLabel: formatTimeOfDay(dt),
            text: m['text'] as String?,
            caption: m['caption'] as String?,
            imageAsset: m['imageUrl'] as String?,
            backgroundColors:
                (bgStart != null && bgEnd != null) ? [bgStart, bgEnd] : null,
            likes: (m['likes'] as num?)?.toInt() ?? 0,
            isViewed: m['isViewed'] as bool? ?? false,
          );
        }).toList(),
      );
    }).toList();
  }

  Future<void> addMyStatus({
    required String myName,
    required String myAvatar,
    String? text,
    String? caption,
    String? imageAsset,
    List<Color>? backgroundColors,
  }) async {
    if (ref.read(authTokenProvider) != null) {
      await ref.read(apiClientProvider).post('/status', body: {
        if (text != null && text.isNotEmpty) 'text': text,
        if (caption != null && caption.isNotEmpty) 'caption': caption,
        if (imageAsset != null && imageAsset.isNotEmpty) 'imageUrl': imageAsset,
        if (backgroundColors != null && backgroundColors.length >= 2) ...{
          'bgStartHex': _toHex(backgroundColors[0]),
          'bgEndHex': _toHex(backgroundColors[1]),
        },
      });
      await refresh();
      return;
    }

    final newItem = StatusItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      timeLabel: formatTimeOfDay(DateTime.now()),
      text: text,
      caption: caption,
      imageAsset: imageAsset,
      backgroundColors: backgroundColors,
    );
    state = [
      ContactStatusGroup(
        contactId: 'me',
        name: myName,
        avatarPath: myAvatar,
        items: [newItem],
        isMine: true,
      ),
      ...state,
    ];
  }

  void markViewed(String contactId, String itemId) {
    state = [
      for (final group in state)
        if (group.contactId == contactId)
          group.copyWith(
            items: [
              for (final item in group.items)
                if (item.id == itemId) item.copyWith(isViewed: true) else item,
            ],
          )
        else
          group,
    ];
    if (ref.read(authTokenProvider) != null) {
      ref
          .read(apiClientProvider)
          .post('/status/$itemId/view')
          .catchError((_) => <String, dynamic>{});
    }
  }

  void likeStatus(String contactId, String itemId) {
    state = [
      for (final group in state)
        if (group.contactId == contactId)
          group.copyWith(
            items: [
              for (final item in group.items)
                if (item.id == itemId)
                  item.copyWith(likes: item.likes + 1)
                else
                  item,
            ],
          )
        else
          group,
    ];
    if (ref.read(authTokenProvider) != null) {
      ref
          .read(apiClientProvider)
          .post('/status/$itemId/like')
          .catchError((_) => <String, dynamic>{});
    }
  }

  void deleteMyStatus(String itemId) {
    state = state
        .map((g) => !g.isMine
            ? g
            : g.copyWith(items: g.items.where((i) => i.id != itemId).toList()))
        .where((g) => !g.isMine || g.items.isNotEmpty)
        .toList();
    if (ref.read(authTokenProvider) != null) {
      ref
          .read(apiClientProvider)
          .delete('/status/$itemId')
          .catchError((_) => <String, dynamic>{});
    }
  }

  Color? _hexColor(String? hex) {
    if (hex == null || hex.length != 7) return null;
    final val = int.tryParse(hex.substring(1), radix: 16);
    return val == null ? null : Color(0xFF000000 | val);
  }

  String _toHex(Color color) {
    final rgb = color.toARGB32() & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}

final statusProvider =
    NotifierProvider<StatusNotifier, List<ContactStatusGroup>>(
  StatusNotifier.new,
);
