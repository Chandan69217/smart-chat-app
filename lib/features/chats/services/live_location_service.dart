import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/utils/app_formatters.dart';
import '../models/chat_message.dart';
import '../providers/chats_provider.dart';

class ActiveLiveLocation {
  const ActiveLiveLocation({
    required this.threadId,
    required this.messageId,
    required this.expiresAt,
  });

  final String threadId;
  final String messageId;
  final DateTime expiresAt;
}

/// Manages active WhatsApp-style **Live Location** sharing sessions backed by
/// real GPS updates from `Geolocator.getPositionStream`.
class LiveLocationService {
  LiveLocationService(this._ref);

  final Ref _ref;
  final Map<String, StreamSubscription<Position>> _subs = {};
  final Map<String, Timer> _timers = {};

  void start({
    required String threadId,
    required String messageId,
    required Duration duration,
    required String label,
  }) {
    stop(messageId);
    final expiresAt = DateTime.now().add(duration);
    final expiresLabel = formatTimeOfDay(expiresAt);

    final sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen(
      (pos) {
        if (DateTime.now().isAfter(expiresAt)) {
          stop(messageId);
          return;
        }
        final coords =
            'LIVE · ${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
        _ref.read(chatsProvider.notifier).updateLocationMessage(
              threadId,
              messageId,
              SharedLocationInfo(
                placeName: label,
                address: 'Live until $expiresLabel · Updated ${formatTimeOfDay(DateTime.now())}',
                coordinates: coords,
              ),
            );
      },
      onError: (_) => stop(messageId),
    );

    _subs[messageId] = sub;
    _timers[messageId] = Timer(duration, () {
      _ref.read(chatsProvider.notifier).updateLocationMessage(
            threadId,
            messageId,
            SharedLocationInfo(
              placeName: label,
              address: 'Live location ended at $expiresLabel',
              coordinates: 'ENDED',
            ),
          );
      stop(messageId);
    });
  }

  void stop(String messageId, {String? threadId, String? placeName}) {
    _subs.remove(messageId)?.cancel();
    _timers.remove(messageId)?.cancel();
    if (threadId != null) {
      _ref.read(chatsProvider.notifier).updateLocationMessage(
            threadId,
            messageId,
            SharedLocationInfo(
              placeName: placeName ?? 'Live Location',
              address: 'Live location stopped at ${formatTimeOfDay(DateTime.now())}',
              coordinates: 'STOPPED',
            ),
          );
    }
  }

  void disposeAll() {
    for (final s in _subs.values) {
      s.cancel();
    }
    for (final t in _timers.values) {
      t.cancel();
    }
    _subs.clear();
    _timers.clear();
  }
}

final liveLocationServiceProvider = Provider<LiveLocationService>((ref) {
  final service = LiveLocationService(ref);
  ref.onDispose(service.disposeAll);
  return service;
});
