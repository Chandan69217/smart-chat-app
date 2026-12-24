import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/app_formatters.dart';
import '../models/call_record.dart';

/// Live call history backed by `/api/calls/**` (zero static seed data).
class CallsNotifier extends Notifier<List<CallRecord>> {
  @override
  List<CallRecord> build() => const [];

  void clearLocal() => state = const [];

  Future<void> refresh() async {
    if (ref.read(authTokenProvider) == null) return;
    final json = await ref.read(apiClientProvider).get('/calls');
    final raw = (json['calls'] as List<dynamic>? ?? []);
    state = raw.map((e) {
      final m = e as Map<String, dynamic>;
      final createdRaw = m['createdAt'] as String?;
      final dt = createdRaw == null
          ? DateTime.now()
          : (DateTime.tryParse(createdRaw)?.toLocal() ?? DateTime.now());
      return CallRecord(
        id: m['id'] as String,
        contactId: (m['calleeId'] ?? m['callerId'] ?? '') as String,
        contactName: m['contactName'] as String? ?? 'Contact',
        avatarPath: m['avatarUrl'] as String? ?? '',
        timeLabel: formatTimeOfDay(dt),
        isVideo: m['isVideo'] as bool? ?? false,
        direction: switch (m['direction'] as String?) {
          'INCOMING' => CallDirection.incoming,
          'MISSED' => CallDirection.missed,
          _ => CallDirection.outgoing,
        },
        durationLabel: m['durationLabel'] as String?,
      );
    }).toList();
  }

  void logCall({
    required String contactId,
    required String contactName,
    required String avatarPath,
    required bool isVideo,
    CallDirection direction = CallDirection.outgoing,
    String? durationLabel,
  }) {
    final record = CallRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      contactId: contactId,
      contactName: contactName,
      avatarPath: avatarPath,
      timeLabel: 'Today, ${formatTimeOfDay(DateTime.now())}',
      isVideo: isVideo,
      direction: direction,
      durationLabel: durationLabel,
    );
    state = [record, ...state];

    if (ref.read(authTokenProvider) != null) {
      final dirStr = switch (direction) {
        CallDirection.incoming => 'INCOMING',
        CallDirection.missed => 'MISSED',
        CallDirection.outgoing => 'OUTGOING',
      };
      ref.read(apiClientProvider).post('/calls', body: {
        'contactName': contactName,
        if (avatarPath.isNotEmpty) 'avatarUrl': avatarPath,
        'isVideo': isVideo,
        'direction': dirStr,
        if (durationLabel != null) 'durationLabel': durationLabel,
      }).catchError((_) => <String, dynamic>{});
    }
  }

  void clearHistory() {
    state = const [];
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
