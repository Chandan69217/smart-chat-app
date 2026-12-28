import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/offline_cache_service.dart';
import '../../../core/utils/app_formatters.dart';
import '../../authentication/providers/auth_provider.dart';
import '../models/call_record.dart';

/// Offline-first call history backed by `/api/calls/**` + `OfflineCacheService`.
class CallsNotifier extends Notifier<List<CallRecord>> {
  @override
  List<CallRecord> build() => const [];

  void clearLocal() => state = const [];

  String? get _myUserId => ref.read(currentUserProvider).id;

  String _formatCallTime(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(day).inDays;
    final clock = formatTimeOfDay(dt);
    if (diff <= 0) return 'Today, $clock';
    if (diff == 1) return 'Yesterday, $clock';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final m = months[(dt.month - 1).clamp(0, 11)];
    if (dt.year == now.year) return '${dt.day} $m, $clock';
    return '${dt.day} $m ${dt.year}';
  }

  List<CallRecord> _parseRaw(List<dynamic> raw) {
    final myId = _myUserId;
    return raw.map((e) {
      final m = e as Map<String, dynamic>;
      final createdRaw = m['createdAt'] as String?;
      final dt = createdRaw == null
          ? DateTime.now()
          : (DateTime.tryParse(createdRaw)?.toLocal() ?? DateTime.now());
      final callerId = m['callerId'] as String?;
      final calleeId = m['calleeId'] as String?;
      final isCallee = myId != null && calleeId == myId && callerId != myId;
      final peerId = isCallee
          ? (callerId ?? '')
          : ((calleeId != null && calleeId.isNotEmpty)
              ? calleeId
              : (callerId ?? ''));

      final rawDir = m['direction'] as String?;
      final direction = switch (rawDir) {
        'MISSED' => CallDirection.missed,
        'INCOMING' => CallDirection.incoming,
        _ => isCallee ? CallDirection.incoming : CallDirection.outgoing,
      };

      return CallRecord(
        id: m['id'] as String,
        contactId: peerId,
        contactName: m['contactName'] as String? ?? 'Contact',
        avatarPath: m['avatarUrl'] as String? ?? '',
        timeLabel: _formatCallTime(dt),
        isVideo: m['isVideo'] as bool? ?? false,
        direction: direction,
        durationLabel: m['durationLabel'] as String?,
        timestamp: dt,
      );
    }).toList();
  }

  Map<String, dynamic> _toRawMap(CallRecord r) => {
        'id': r.id,
        'callerId': r.direction == CallDirection.incoming
            ? r.contactId
            : (_myUserId ?? ''),
        'calleeId': r.direction == CallDirection.incoming
            ? (_myUserId ?? '')
            : r.contactId,
        'contactName': r.contactName,
        'avatarUrl': r.avatarPath,
        'isVideo': r.isVideo,
        'direction': switch (r.direction) {
          CallDirection.incoming => 'INCOMING',
          CallDirection.missed => 'MISSED',
          CallDirection.outgoing => 'OUTGOING',
        },
        'durationLabel': r.durationLabel,
        'createdAt': (r.timestamp ?? DateTime.now()).toUtc().toIso8601String(),
      };

  Future<void> _persistState() async {
    await ref
        .read(offlineCacheProvider)
        .writeJson('calls', state.map(_toRawMap).toList());
  }

  Future<void> loadFromCache() async {
    final raw = await ref.read(offlineCacheProvider).readList('calls');
    if (raw != null && raw.isNotEmpty && state.isEmpty) {
      state = _parseRaw(raw);
    }
  }

  Future<void> refresh() async {
    if (ref.read(authTokenProvider) == null) return;
    final json = await ref.read(apiClientProvider).get('/calls');
    final raw = (json['calls'] as List<dynamic>? ?? []);
    await ref.read(offlineCacheProvider).writeJson('calls', raw);
    state = _parseRaw(raw);
  }

  void logCall({
    required String contactId,
    required String contactName,
    required String avatarPath,
    required bool isVideo,
    CallDirection direction = CallDirection.outgoing,
    String? durationLabel,
  }) {
    final now = DateTime.now();
    final record = CallRecord(
      id: now.microsecondsSinceEpoch.toString(),
      contactId: contactId,
      contactName: contactName,
      avatarPath: avatarPath,
      timeLabel: _formatCallTime(now),
      isVideo: isVideo,
      direction: direction,
      durationLabel: durationLabel,
      timestamp: now,
    );
    state = [record, ...state];
    _persistState();

    if (ref.read(authTokenProvider) != null) {
      final dirStr = switch (direction) {
        CallDirection.incoming => 'INCOMING',
        CallDirection.missed => 'MISSED',
        CallDirection.outgoing => 'OUTGOING',
      };
      ref.read(apiClientProvider).post('/calls', body: {
        if (contactId.isNotEmpty) 'calleeId': contactId,
        'contactName': contactName,
        if (avatarPath.isNotEmpty) 'avatarUrl': avatarPath,
        'isVideo': isVideo,
        'direction': dirStr,
        'durationLabel': ?durationLabel,
      }).catchError((_) => <String, dynamic>{});
    }
  }

  void deleteCall(String id) {
    state = state.where((c) => c.id != id).toList();
    _persistState();
    if (ref.read(authTokenProvider) != null) {
      ref
          .read(apiClientProvider)
          .delete('/calls/$id')
          .catchError((_) => <String, dynamic>{});
    }
  }

  void clearHistory() {
    state = const [];
    ref.read(offlineCacheProvider).remove('calls');
    if (ref.read(authTokenProvider) != null) {
      ref
          .read(apiClientProvider)
          .delete('/calls')
          .catchError((_) => <String, dynamic>{});
    }
  }
}

final callsProvider = NotifierProvider<CallsNotifier, List<CallRecord>>(
  CallsNotifier.new,
);
